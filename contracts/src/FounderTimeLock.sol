// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ITruceToken} from "./interfaces/ITruceToken.sol";
import {QuantumGuard} from "./QuantumGuard.sol";

/// @title FounderTimeLock
/// @notice Immutable vesting vault locked to one beneficiary wallet.
///         150,000,000 TRUCE. 180-day cliff, then 730-day linear vesting.
///         No early withdraw and no admin override. The beneficiary is fixed at construction.
contract FounderTimeLock {
    uint256 public constant ALLOCATION = 150_000_000 ether;
    uint256 public constant CLIFF_DURATION = 180 days;
    uint256 public constant VESTING_DURATION = 730 days;

    IERC20 public immutable token;
    address public immutable BENEFICIARY;
    uint256 public immutable start;
    uint256 public immutable acquisitionTime;

    uint256 public released;
    QuantumGuard public quantumGuard;
    uint256 public quantumNonce;

    error ZeroAddress();
    error NothingToRelease();
    error TransferFailed();
    error NotBeneficiary();
    error GuardAlreadyBound();
    error GuardNotBound();

    event Released(address indexed beneficiary, uint256 amount);
    event QuantumGuardBound(address indexed guard);

    constructor(address token_, address beneficiary_) {
        if (token_ == address(0) || beneficiary_ == address(0)) revert ZeroAddress();
        token = IERC20(token_);
        BENEFICIARY = beneficiary_;
        start = block.timestamp;
        acquisitionTime = block.timestamp;
    }

    function beneficiary() external view returns (address) {
        return BENEFICIARY;
    }

    function cliffEnd() public view returns (uint256) {
        return start + CLIFF_DURATION;
    }

    function vestingEnd() public view returns (uint256) {
        return start + CLIFF_DURATION + VESTING_DURATION;
    }

    function timeUntilCliff() external view returns (uint256) {
        uint256 end = cliffEnd();
        if (block.timestamp >= end) return 0;
        return end - block.timestamp;
    }

    function vestedAmount() public view returns (uint256) {
        if (block.timestamp < cliffEnd()) return 0;
        if (block.timestamp >= vestingEnd()) return ALLOCATION;

        uint256 elapsed = block.timestamp - cliffEnd();
        return (ALLOCATION * elapsed) / VESTING_DURATION;
    }

    function releasable() public view returns (uint256) {
        uint256 vested = vestedAmount();
        if (vested <= released) return 0;
        uint256 due = vested - released;
        uint256 available = token.balanceOf(address(this));
        return due > available ? available : due;
    }

    /// @notice Bind a hash-based QuantumGuard as a secondary release path. Beneficiary only, once.
    ///         Binding cannot change the beneficiary, shorten the cliff, or move tokens early.
    function bindQuantumGuard(address guard) external {
        if (msg.sender != BENEFICIARY) revert NotBeneficiary();
        if (guard == address(0)) revert ZeroAddress();
        if (address(quantumGuard) != address(0)) revert GuardAlreadyBound();
        quantumGuard = QuantumGuard(guard);
        emit QuantumGuardBound(guard);
    }

    /// @notice Release vested tokens with a one-time QuantumGuard proof. Funds still go only to BENEFICIARY.
    function releaseWithQuantumGuard(
        bytes32[67] calldata publicKey,
        bytes32[67] calldata signature
    ) external {
        if (address(quantumGuard) == address(0)) revert GuardNotBound();
        uint256 nonce = quantumNonce;
        quantumNonce = nonce + 1;
        bytes32 actionHash = keccak256(abi.encode(address(this), BENEFICIARY, nonce, bytes32("release")));
        bool authorized = quantumGuard.authorize(BENEFICIARY, publicKey, signature, actionHash);
        if (!authorized) revert GuardNotBound();
        _release();
    }

    /// @notice Release vested tokens to the founder wallet. Callable by anyone; funds only go to BENEFICIARY.
    function release() external {
        _release();
    }

    function _release() internal {
        uint256 amount = releasable();
        if (amount == 0) revert NothingToRelease();
        released += amount;

        try ITruceToken(address(token)).protocolTransfer(BENEFICIARY, amount, acquisitionTime) {
            // Vault is a protocol sender, so the founder's hold clock reflects the vest start.
        } catch {
            bool ok = token.transfer(BENEFICIARY, amount);
            if (!ok) revert TransferFailed();
        }

        emit Released(BENEFICIARY, amount);
    }
}
