// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface ILaunchLpLocker {
    function graduate(address token)
        external
        returns (address pool, uint256 lpAmount, uint256 unlockAt);
}
