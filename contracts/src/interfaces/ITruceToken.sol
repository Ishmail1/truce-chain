// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface ITruceToken {
    function holdDuration(address account) external view returns (uint256);
    function weightedAcquisitionTime(address account) external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function protocolTransfer(address to, uint256 amount, uint256 acquisitionTime) external;
    function isProtocol(address account) external view returns (bool);
}
