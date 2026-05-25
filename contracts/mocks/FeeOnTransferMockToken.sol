// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract FeeOnTransferMockToken is ERC20 {
    uint256 public immutable feeBps;
    address public immutable feeCollector;

    constructor(
        string memory name,
        string memory symbol,
        uint256 feeBps_,
        address feeCollector_
    ) ERC20(name, symbol) {
        feeBps = feeBps_;
        feeCollector = feeCollector_;
    }

    function mint(address to, uint256 amount) public {
        _mint(to, amount);
    }

    function _update(
        address from,
        address to,
        uint256 value
    ) internal override {
        if (from == address(0) || to == address(0) || feeBps == 0) {
            super._update(from, to, value);
            return;
        }

        uint256 fee = (value * feeBps) / 10_000;
        uint256 netAmount = value - fee;

        if (fee > 0) {
            super._update(from, feeCollector, fee);
        }

        super._update(from, to, netAmount);
    }
}
