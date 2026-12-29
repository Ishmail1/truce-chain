// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IAntiPvPController {
    function enforceTransfer(address from, address to, uint256 amount) external returns (uint256 fee);
    function distributeFee(uint256 fee) external;
    function tradingOpen() external view returns (bool);
}
