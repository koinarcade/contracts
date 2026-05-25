// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title BaseVault
 * @dev Abstract contract for shared vault logic including token management,
 * pausing, and emergency withdrawals. Uses UUPS upgradeability.
 */
abstract contract BaseVault is
    Initializable,
    OwnableUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    using SafeERC20 for IERC20;

    error InvalidTokenAddress();
    error UnsupportedToken(address token);
    error TokenAlreadySupported(address token);
    error ZeroAmount();

    mapping(address => bool) public isSupportedToken;
    address[] public supportedTokensList;

    event SupportedTokenAdded(address indexed token);
    event SupportedTokenRemoved(address indexed token);
    event EmergencyWithdrawal(
        address indexed token,
        address indexed to,
        uint256 amount
    );

    /**
     * @dev Internal initializer to be called by child contracts.
     * @param initialOwner The address of the initial owner of the vault.
     */
    function __BaseVault_init(address initialOwner) internal onlyInitializing {
        __Ownable_init(initialOwner);
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();
        __Pausable_init();
    }

    /**
     * @dev Modifier to ensure the token is whitelisted.
     */
    modifier onlySupportedToken(address token) {
        if (!isSupportedToken[token]) revert UnsupportedToken(token);
        _;
    }

    /**
     * @dev Adds a token to the whitelist.
     * @param token Address of the token to whitelist.
     */
    function addSupportedToken(address token) external virtual onlyOwner {
        _addSupportedToken(token);
        emit SupportedTokenAdded(token);
    }

    /**
     * @dev Removes a token from the whitelist.
     * @param token Address of the token to remove.
     */
    function removeSupportedToken(address token) external virtual onlyOwner {
        _removeSupportedToken(token);
        emit SupportedTokenRemoved(token);
    }

    function _addSupportedToken(address token) internal {
        if (token == address(0)) revert InvalidTokenAddress();
        if (isSupportedToken[token]) revert TokenAlreadySupported(token);

        isSupportedToken[token] = true;
        supportedTokensList.push(token);
    }

    function _removeSupportedToken(address token) internal {
        if (!isSupportedToken[token]) revert UnsupportedToken(token);

        isSupportedToken[token] = false;

        // Remove from supportedTokensList using the swap-and-pop pattern
        for (uint256 i = 0; i < supportedTokensList.length; i++) {
            if (supportedTokensList[i] == token) {
                supportedTokensList[i] = supportedTokensList[
                    supportedTokensList.length - 1
                ];
                supportedTokensList.pop();
                break;
            }
        }
    }

    /**
     * @dev Returns the list of all whitelisted tokens.
     */
    function getSupportedTokens() external view returns (address[] memory) {
        return supportedTokensList;
    }

    /**
     * @dev Allows the owner to withdraw funds in case of emergency.
     * @param token Address of the token to withdraw.
     * @param amount Amount to withdraw.
     */
    function emergencyWithdraw(
        address token,
        uint256 amount
    ) external onlyOwner nonReentrant {
        if (token == address(0)) revert InvalidTokenAddress();
        if (amount == 0) revert ZeroAmount();

        IERC20(token).safeTransfer(msg.sender, amount);
        emit EmergencyWithdrawal(token, msg.sender, amount);
    }

    /**
     * @dev Pauses the vault.
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @dev Unpauses the vault.
     */
    function unpause() external onlyOwner {
        _unpause();
    }

    /**
     * @dev Authorization function for UUPS upgrades.
     */
    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyOwner {}
}
