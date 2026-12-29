// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {ITruceToken} from "./interfaces/ITruceToken.sol";

/// @title ConvictionStaking
/// @notice Stake TRUCE to earn redistributed early-dump penalties.
///         Conviction weight grows linearly from 1.0x at entry to 2.0x after 90 days.
///         Weight is snapshotted on each user action; `refresh` lets anyone update a position.
contract ConvictionStaking is ReentrancyGuard {
    uint256 public constant MULTIPLIER_BASE = 1e18;
    uint256 public constant MULTIPLIER_MAX_BONUS = 1e18;
    uint256 public constant MULTIPLIER_HORIZON = 90 days;
    uint256 public constant ACC_PRECISION = 1e18;

    ITruceToken public immutable token;
    address public immutable deployer;
    address public rewardNotifier;

    uint256 public totalStaked;
    uint256 public totalWeight;
    uint256 public accRewardPerWeight;
    uint256 public undistributedRewards;
    uint256 public totalRewardsNotified;

    struct Position {
        uint256 amount;
        uint256 acquisitionTime;
        uint256 stakedAt;
        uint256 weight;
        uint256 rewardDebt;
        uint256 accrued;
    }

    mapping(address => Position) public positions;

    error ZeroAmount();
    error InsufficientStake();
    error NotNotifier();
    error NotDeployer();
    error NotifierAlreadyBound();
    error ZeroAddress();
    error TransferFailed();

    event Staked(address indexed account, uint256 amount, uint256 weight);
    event Unstaked(address indexed account, uint256 amount);
    event Claimed(address indexed account, uint256 amount);
    event Refreshed(address indexed account, uint256 weight);
    event RewardNotified(uint256 amount, uint256 accRewardPerWeight);
    event NotifierBound(address indexed notifier);

    constructor(address token_) {
        if (token_ == address(0)) revert ZeroAddress();
        token = ITruceToken(token_);
        deployer = msg.sender;
    }

    function bindNotifier(address notifier) external {
        if (msg.sender != deployer) revert NotDeployer();
        if (rewardNotifier != address(0)) revert NotifierAlreadyBound();
        if (notifier == address(0)) revert ZeroAddress();
        rewardNotifier = notifier;
        emit NotifierBound(notifier);
    }

    function convictionMultiplier(address account) public view returns (uint256) {
        Position memory p = positions[account];
        if (p.amount == 0) return MULTIPLIER_BASE;
        return _multiplier(p.stakedAt);
    }

    function pendingRewards(address account) external view returns (uint256) {
        Position memory p = positions[account];
        uint256 weight = p.amount == 0 ? 0 : (p.amount * _multiplier(p.stakedAt)) / MULTIPLIER_BASE;
        uint256 accumulated = (weight * accRewardPerWeight) / ACC_PRECISION;
        uint256 pending = accumulated > p.rewardDebt ? accumulated - p.rewardDebt : 0;
        return p.accrued + pending;
    }

    function stake(uint256 amount) external nonReentrant {
        if (amount == 0) revert ZeroAmount();
        _harvest(msg.sender);

        uint256 acquired = token.weightedAcquisitionTime(msg.sender);
        if (acquired == 0) acquired = block.timestamp;

        Position storage p = positions[msg.sender];
        if (p.amount == 0) {
            p.stakedAt = block.timestamp;
            p.acquisitionTime = acquired;
        } else {
            // New stake capital resets the conviction clock for the combined position,
            // weighted by size, so topping up cannot inherit a fully matured multiplier for free.
            p.stakedAt = (p.amount * p.stakedAt + amount * block.timestamp) / (p.amount + amount);
            p.acquisitionTime =
                (p.amount * p.acquisitionTime + amount * acquired) / (p.amount + amount);
        }

        p.amount += amount;
        totalStaked += amount;

        _pull(msg.sender, amount);
        _syncWeight(msg.sender);

        emit Staked(msg.sender, amount, p.weight);
    }

    function unstake(uint256 amount) external nonReentrant {
        Position storage p = positions[msg.sender];
        if (amount == 0) revert ZeroAmount();
        if (amount > p.amount) revert InsufficientStake();

        _harvest(msg.sender);

        p.amount -= amount;
        totalStaked -= amount;

        uint256 acquisition = p.acquisitionTime;
        if (p.amount == 0) {
            p.stakedAt = 0;
            p.acquisitionTime = 0;
        }

        _syncWeight(msg.sender);
        token.protocolTransfer(msg.sender, amount, acquisition);

        emit Unstaked(msg.sender, amount);
    }

    function claim() external nonReentrant {
        _harvest(msg.sender);
        uint256 amount = positions[msg.sender].accrued;
        if (amount == 0) revert ZeroAmount();
        positions[msg.sender].accrued = 0;
        _push(msg.sender, amount);
        emit Claimed(msg.sender, amount);
    }

    function refresh(address account) external {
        _harvest(account);
        _syncWeight(account);
        emit Refreshed(account, positions[account].weight);
    }

    /// @notice Called by AntiPvPController after penalty tokens are transferred in.
    function notifyReward(uint256 amount) external {
        if (msg.sender != rewardNotifier) revert NotNotifier();
        if (amount == 0) return;

        totalRewardsNotified += amount;

        if (totalWeight == 0) {
            undistributedRewards += amount;
            emit RewardNotified(amount, accRewardPerWeight);
            return;
        }

        uint256 distributable = amount + undistributedRewards;
        undistributedRewards = 0;
        accRewardPerWeight += (distributable * ACC_PRECISION) / totalWeight;
        emit RewardNotified(distributable, accRewardPerWeight);
    }

    function _multiplier(uint256 stakedAt) internal view returns (uint256) {
        if (stakedAt == 0 || block.timestamp <= stakedAt) return MULTIPLIER_BASE;
        uint256 elapsed = block.timestamp - stakedAt;
        if (elapsed >= MULTIPLIER_HORIZON) return MULTIPLIER_BASE + MULTIPLIER_MAX_BONUS;
        return MULTIPLIER_BASE + (elapsed * MULTIPLIER_MAX_BONUS) / MULTIPLIER_HORIZON;
    }

    function _harvest(address account) internal {
        Position storage p = positions[account];
        if (p.weight == 0) return;
        uint256 accumulated = (p.weight * accRewardPerWeight) / ACC_PRECISION;
        if (accumulated > p.rewardDebt) {
            p.accrued += accumulated - p.rewardDebt;
        }
        p.rewardDebt = accumulated;
    }

    function _syncWeight(address account) internal {
        Position storage p = positions[account];
        uint256 newWeight =
            p.amount == 0 ? 0 : (p.amount * _multiplier(p.stakedAt)) / MULTIPLIER_BASE;
        totalWeight = totalWeight - p.weight + newWeight;
        p.weight = newWeight;
        p.rewardDebt = (newWeight * accRewardPerWeight) / ACC_PRECISION;
    }

    function _pull(address from, uint256 amount) internal {
        bool ok = IERC20(address(token)).transferFrom(from, address(this), amount);
        if (!ok) revert TransferFailed();
    }

    function _push(address to, uint256 amount) internal {
        // Rewards are newly received penalty tokens; acquisition time is the claim moment.
        bool ok = IERC20(address(token)).transfer(to, amount);
        if (!ok) revert TransferFailed();
    }
}
