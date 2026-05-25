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

    error InvalidRecipientAddress();
    error MismatchedBatchLengths(
        uint256 recipientsLength,
        uint256 amountsLength
    );
    error EmptyBatch();
    error InsufficientVaultBalance(uint256 requested, uint256 available);
    error ZeroReceivedAmount(address token, uint256 requestedAmount);

    mapping(address => uint8) public tokenDecimals;
    mapping(address => uint256) private supportedTokenIndexPlusOne;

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
        if (token == address(0)) revert InvalidTokenAddress();
        if (isSupportedToken[token]) revert TokenAlreadySupported(token);

        isSupportedToken[token] = true;
        supportedTokensList.push(token);
        supportedTokenIndexPlusOne[token] = supportedTokensList.length;

        uint8 decimals = IERC20Metadata(token).decimals();
        tokenDecimals[token] = decimals;
        emit TokenSupported(token, decimals);
    }

    /**
     * @dev Removes a supported token and clears its decimals.
     */
    function removeSupportedToken(address token) external override onlyOwner {
        if (!isSupportedToken[token]) revert UnsupportedToken(token);

        uint256 tokenIndexPlusOne = supportedTokenIndexPlusOne[token];
        uint256 lastIndex = supportedTokensList.length - 1;
        uint256 tokenIndex = tokenIndexPlusOne - 1;

        if (tokenIndex != lastIndex) {
            address lastToken = supportedTokensList[lastIndex];
            supportedTokensList[tokenIndex] = lastToken;
            supportedTokenIndexPlusOne[lastToken] = tokenIndexPlusOne;
        }

        supportedTokensList.pop();
        isSupportedToken[token] = false;
        delete supportedTokenIndexPlusOne[token];
        delete tokenDecimals[token];
        emit TokenRemoved(token);
    }

    /**
     * @dev Deposit supported tokens into the arcade vault.
     * Emits the amount actually received by the vault to avoid accounting drift
     * when integrating additional tokens with non-standard transfer behavior.
     */
    function deposit(
        address token,
        uint256 amount
    ) external whenNotPaused nonReentrant onlySupportedToken(token) {
        if (amount == 0) revert ZeroAmount();

        uint256 balanceBefore = IERC20(token).balanceOf(address(this));
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        uint256 received = IERC20(token).balanceOf(address(this)) -
            balanceBefore;
        if (received == 0) revert ZeroReceivedAmount(token, amount);

        emit Deposited(msg.sender, token, received);
    }

    /**
     * @dev Admin withdraws tokens from the vault to a destination address.
     */
    function adminWithdraw(
        address token,
        address to,
        uint256 amount
    ) external onlyOwner nonReentrant {
        if (token == address(0)) revert InvalidTokenAddress();
        if (to == address(0)) revert InvalidRecipientAddress();
        if (amount == 0) revert ZeroAmount();

        uint256 available = IERC20(token).balanceOf(address(this));
        if (available < amount)
            revert InsufficientVaultBalance(amount, available);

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
    ) external onlyOwner nonReentrant {
        if (token == address(0)) revert InvalidTokenAddress();
        if (recipients.length != amounts.length) {
            revert MismatchedBatchLengths(recipients.length, amounts.length);
        }
        if (recipients.length == 0) revert EmptyBatch();

        IERC20 vaultToken = IERC20(token);
        uint256 remainingBalance = vaultToken.balanceOf(address(this));
        uint256 total;
        for (uint256 i = 0; i < recipients.length; i++) {
            address recipient = recipients[i];
            uint256 amount = amounts[i];
            if (recipient == address(0)) revert InvalidRecipientAddress();
            if (amount == 0) revert ZeroAmount();
            if (remainingBalance < amount) {
                revert InsufficientVaultBalance(amount, remainingBalance);
            }

            remainingBalance -= amount;
            vaultToken.safeTransfer(recipient, amount);
            emit Withdrawn(recipient, token, amount);
            total += amount;
        }

        emit WithdrawnBatch(token, total, recipients.length);
    }
}
