// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "./base/BaseVault.sol";

/**
 * @title KoinArcadeVault
 * @dev Minimal custody vault for arcade balances. Deposits/withdrawals are
 * recorded off-chain while custody remains on-chain.
 */
contract KoinArcadeVault is BaseVault {
    using SafeERC20 for IERC20;

    mapping(address => uint8) public tokenDecimals;

    event Deposited(
        address indexed user,
        address indexed token,
        uint256 amount
    );
    event Withdrawn(address indexed to, address indexed token, uint256 amount);
    event WithdrawnBatch(
        address indexed token,
        uint256 totalAmount,
        uint256 count
    );
    event TokenSupported(address indexed token, uint8 decimals);
    event TokenRemoved(address indexed token);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @dev Initializer for the KoinArcadeVault proxy.
     * @param initialOwner The address of the vault owner.
     */
    function initialize(address initialOwner) external initializer {
        __BaseVault_init(initialOwner);
    }

    /**
     * @dev Adds a supported token with its decimals.
     */
    function addSupportedToken(address token) external override onlyOwner {
        _addSupportedToken(token);
        uint8 decimals = IERC20Metadata(token).decimals();
        tokenDecimals[token] = decimals;
        emit TokenSupported(token, decimals);
    }

    /**
     * @dev Removes a supported token and clears its decimals.
     */
    function removeSupportedToken(address token) external override onlyOwner {
        _removeSupportedToken(token);
        delete tokenDecimals[token];
        emit TokenRemoved(token);
    }

    /**
     * @dev Deposit supported tokens into the arcade vault.
     */
    function deposit(
        address token,
        uint256 amount
    ) external whenNotPaused nonReentrant onlySupportedToken(token) {
        require(amount > 0, "Amount must be greater than 0");

        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        emit Deposited(msg.sender, token, amount);
    }

    /**
     * @dev Admin withdraws tokens from the vault to a destination address.
     */
    function adminWithdraw(
        address token,
        address to,
        uint256 amount
    ) external onlyOwner nonReentrant onlySupportedToken(token) {
        require(to != address(0), "Invalid recipient address");
        require(amount > 0, "Amount must be greater than 0");
        require(
            IERC20(token).balanceOf(address(this)) >= amount,
            "Insufficient vault balance"
        );

        IERC20(token).safeTransfer(to, amount);
        emit Withdrawn(to, token, amount);
    }

    /**
     * @dev Admin withdraws tokens in batch to multiple recipients.
     */
    function adminWithdrawBatch(
        address token,
        address[] calldata recipients,
        uint256[] calldata amounts
    ) external onlyOwner nonReentrant onlySupportedToken(token) {
        require(
            recipients.length == amounts.length,
            "Mismatched batch lengths"
        );
        require(recipients.length > 0, "Empty batch");

        uint256 total;
        for (uint256 i = 0; i < amounts.length; i++) {
            total += amounts[i];
        }
        require(
            IERC20(token).balanceOf(address(this)) >= total,
            "Insufficient vault balance"
        );
        total = 0;
        for (uint256 i = 0; i < recipients.length; i++) {
            address recipient = recipients[i];
            uint256 amount = amounts[i];
            require(recipient != address(0), "Invalid recipient address");
            require(amount > 0, "Amount must be greater than 0");
            IERC20(token).safeTransfer(recipient, amount);
            emit Withdrawn(recipient, token, amount);
            total += amount;
        }

        emit WithdrawnBatch(token, total, recipients.length);
    }
}
