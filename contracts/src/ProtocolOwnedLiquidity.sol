// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @title ProtocolOwnedLiquidity
/// @notice Sink for the liquidity share of early-dump PvP penalties.
///         No owner, no withdraw, no rescue. Tokens that arrive stay protocol-owned.
contract ProtocolOwnedLiquidity {
    IERC20 public immutable token;

    event PenaltyReceived(address indexed from, uint256 amount);

    constructor(address token_) {
        token = IERC20(token_);
    }

    function noteReceipt(address from, uint256 amount) external {
        emit PenaltyReceived(from, amount);
    }

    function lockedBalance() external view returns (uint256) {
        return token.balanceOf(address(this));
    }
}
