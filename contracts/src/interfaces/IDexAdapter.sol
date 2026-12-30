// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title IDexAdapter
/// @notice Small DEX adapter used by LaunchLpLocker to seed a volatile pool and lock LP.
interface IDexAdapter {
    event PoolSeeded(
        address indexed token,
        address indexed pool,
        address indexed lpToken,
        uint256 tokenUsed,
        uint256 ethUsed,
        uint256 lpAmount
    );

    /// @notice Create the token/WETH volatile pool if needed and add liquidity.
    /// @dev Pulls `tokenAmount` from `msg.sender` and uses `msg.value` as ETH.
    ///      LP tokens are minted to `lpRecipient`.
    function seedLiquidity(address token, uint256 tokenAmount, address lpRecipient)
        external
        payable
        returns (address pool, address lpToken, uint256 lpAmount, uint256 tokenUsed, uint256 ethUsed);

    function poolFor(address token) external view returns (address pool);

    function router() external view returns (address);

    function factory() external view returns (address);

    function weth() external view returns (address);
}
