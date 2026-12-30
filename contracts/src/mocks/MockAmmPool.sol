// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @notice Minimal pool stand-in. Buys send TRUCE to the trader; sells pull TRUCE in.
contract MockAmmPool {
    IERC20 public immutable token;

    constructor(address token_) {
        token = IERC20(token_);
    }

    function buy(address to, uint256 amount) external {
        require(token.transfer(to, amount), "buy");
    }

    function sell(address from, uint256 amount) external {
        require(from == msg.sender, "seller");
        require(token.transferFrom(from, address(this), amount), "sell");
    }
}
