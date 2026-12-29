// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title LaunchLpLocker
/// @notice Permanent lock for fair-launch LP inventory and quote proceeds.
///         No withdraw function exists.
contract LaunchLpLocker {
    uint256 public totalNativeLocked;
    mapping(address => uint256) public totalTokenLocked;

    event NativeLocked(address indexed from, uint256 amount);
    event TokenAccounted(address indexed token, uint256 amount);

    receive() external payable {
        totalNativeLocked += msg.value;
        emit NativeLocked(msg.sender, msg.value);
    }

    function accountToken(address token, uint256 amount) external {
        totalTokenLocked[token] += amount;
        emit TokenAccounted(token, amount);
    }

    function lockedNative() external view returns (uint256) {
        return address(this).balance;
    }
}
