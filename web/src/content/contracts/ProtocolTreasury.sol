// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title ProtocolTreasury
/// @notice Receives the transparent fair-launch protocol fee only.
///         Early-dump PvP penalties never enter this contract.
///         Withdrawals are limited to the immutable controller wallet.
contract ProtocolTreasury {
    address public immutable controller;

    uint256 public totalNativeReceived;
    mapping(address => uint256) public totalTokenReceived;

    error NotController();
    error ZeroAddress();
    error TransferFailed();
    error InsufficientBalance();

    event LaunchFeeReceived(address indexed asset, address indexed from, uint256 amount);
    event Withdrawn(address indexed asset, address indexed to, uint256 amount);

    constructor(address controller_) {
        if (controller_ == address(0)) revert ZeroAddress();
        controller = controller_;
    }

    receive() external payable {
        totalNativeReceived += msg.value;
        emit LaunchFeeReceived(address(0), msg.sender, msg.value);
    }

    /// @notice Account for an ERC-20 launch fee already transferred in.
    function accountTokenFee(address token, uint256 amount) external {
        if (token == address(0)) revert ZeroAddress();
        totalTokenReceived[token] += amount;
        emit LaunchFeeReceived(token, msg.sender, amount);
    }

    function withdrawNative(address payable to, uint256 amount) external {
        if (msg.sender != controller) revert NotController();
        if (to == address(0)) revert ZeroAddress();
        if (amount > address(this).balance) revert InsufficientBalance();
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
        emit Withdrawn(address(0), to, amount);
    }

    function withdrawToken(address token, address to, uint256 amount) external {
        if (msg.sender != controller) revert NotController();
        if (token == address(0) || to == address(0)) revert ZeroAddress();
        (bool ok, bytes memory data) =
            token.call(abi.encodeWithSignature("transfer(address,uint256)", to, amount));
        if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) revert TransferFailed();
        emit Withdrawn(token, to, amount);
    }
}
