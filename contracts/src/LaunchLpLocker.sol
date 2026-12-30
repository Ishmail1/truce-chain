// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IDexAdapter} from "./interfaces/IDexAdapter.sol";

/// @title LaunchLpLocker
/// @notice Seeds a volatile pool at graduation and locks the LP tokens.
///         The lock lasts at least `LP_LOCK_DURATION`. No withdraw path exists,
///         including after the timer. Nobody can pull LP, quote, or sale tokens early.
contract LaunchLpLocker is ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint256 public constant LP_LOCK_DURATION = 365 days;

    IDexAdapter public immutable adapter;

    struct Graduation {
        address pool;
        address lpToken;
        uint256 lpAmount;
        uint256 tokenUsed;
        uint256 ethUsed;
        uint256 graduatedAt;
        uint256 unlockAt;
        bool graduated;
    }

    mapping(address => Graduation) public graduations;

    error ZeroAddress();
    error ZeroAmount();
    error AlreadyGraduated();
    error NotGraduated();
    error StillLocked();
    error WithdrawDisabled();

    event NativeLocked(address indexed from, uint256 amount);
    event TokenAccounted(address indexed token, uint256 amount);
    event PoolGraduated(
        address indexed token,
        address indexed pool,
        address indexed lpToken,
        uint256 lpAmount,
        uint256 tokenUsed,
        uint256 ethUsed,
        uint256 unlockAt
    );
    event LpLocked(address indexed token, address indexed lpToken, uint256 lpAmount, uint256 unlockAt);

    constructor(address adapter_) {
        if (adapter_ == address(0)) revert ZeroAddress();
        adapter = IDexAdapter(adapter_);
    }

    receive() external payable {
        emit NativeLocked(msg.sender, msg.value);
    }

    /// @notice Seed the token/WETH pool with inventory already held by this locker and lock the LP.
    function graduate(address token)
        external
        nonReentrant
        returns (address pool, uint256 lpAmount, uint256 unlockAt)
    {
        if (token == address(0)) revert ZeroAddress();
        Graduation storage g = graduations[token];
        if (g.graduated) revert AlreadyGraduated();

        uint256 tokenBal = IERC20(token).balanceOf(address(this));
        uint256 ethBal = address(this).balance;
        if (tokenBal == 0 || ethBal == 0) revert ZeroAmount();

        // Checks-effects: mark graduated before the adapter call so a reentrant
        // graduate() cannot seed the same token twice.
        unlockAt = block.timestamp + LP_LOCK_DURATION;
        g.graduated = true;
        g.graduatedAt = block.timestamp;
        g.unlockAt = unlockAt;

        IERC20(token).forceApprove(address(adapter), tokenBal);
        uint256 tokenUsed;
        uint256 ethUsed;
        address lpToken;
        (pool, lpToken, lpAmount, tokenUsed, ethUsed) =
            adapter.seedLiquidity{value: ethBal}(token, tokenBal, address(this));
        IERC20(token).forceApprove(address(adapter), 0);

        if (pool == address(0) || lpAmount == 0) revert ZeroAmount();
        if (IERC20(lpToken).balanceOf(address(this)) < lpAmount) revert ZeroAmount();

        g.pool = pool;
        g.lpToken = lpToken;
        g.lpAmount = lpAmount;
        g.tokenUsed = tokenUsed;
        g.ethUsed = ethUsed;

        emit TokenAccounted(token, tokenUsed);
        emit PoolGraduated(token, pool, lpToken, lpAmount, tokenUsed, ethUsed, unlockAt);
        emit LpLocked(token, lpToken, lpAmount, unlockAt);
    }

    function lockedNative() external view returns (uint256) {
        return address(this).balance;
    }

    function lockedLp(address token) external view returns (uint256) {
        Graduation storage g = graduations[token];
        if (!g.graduated) return 0;
        return IERC20(g.lpToken).balanceOf(address(this));
    }

    function unlockTime(address token) external view returns (uint256) {
        Graduation storage g = graduations[token];
        if (!g.graduated) revert NotGraduated();
        return g.unlockAt;
    }

    /// @notice Withdraw is permanently disabled. The timer records the minimum lock.
    function withdraw(address, uint256) external pure {
        revert WithdrawDisabled();
    }

    function withdrawLp(address) external pure {
        revert WithdrawDisabled();
    }
}
