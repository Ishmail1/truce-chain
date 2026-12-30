// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {MerkleProof} from "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";

/// @title MerkleAirdrop
/// @notice One-time token claims proved by a Merkle root.
///         After `deadline`, the owner may sweep unclaimed tokens to `communityPool`.
///         The owner has no other powers: the root, token, deadline, and community pool are immutable.
contract MerkleAirdrop {
    using SafeERC20 for IERC20;

    IERC20 public immutable token;
    bytes32 public immutable merkleRoot;
    uint256 public immutable deadline;
    address public immutable owner;
    address public immutable communityPool;

    mapping(address => bool) public claimed;
    uint256 public totalClaimed;
    bool public swept;

    error ZeroAddress();
    error ZeroAmount();
    error AlreadyClaimed();
    error InvalidProof();
    error ClaimClosed();
    error DeadlineActive();
    error NotOwner();
    error AlreadySwept();

    event Claimed(address indexed account, uint256 amount);
    event Swept(address indexed communityPool, uint256 amount);

    constructor(
        address token_,
        bytes32 merkleRoot_,
        uint256 deadline_,
        address owner_,
        address communityPool_
    ) {
        if (
            token_ == address(0) || owner_ == address(0) || communityPool_ == address(0)
                || merkleRoot_ == bytes32(0)
        ) revert ZeroAddress();
        if (deadline_ == 0) revert ZeroAmount();

        token = IERC20(token_);
        merkleRoot = merkleRoot_;
        deadline = deadline_;
        owner = owner_;
        communityPool = communityPool_;
    }

    /// @notice Leaf format matches `scripts/build-merkle.mjs`:
    ///         keccak256(bytes.concat(keccak256(abi.encode(account, amount)))).
    function leafOf(address account, uint256 amount) public pure returns (bytes32) {
        return keccak256(bytes.concat(keccak256(abi.encode(account, amount))));
    }

    function claim(uint256 amount, bytes32[] calldata proof) external {
        if (block.timestamp >= deadline) revert ClaimClosed();
        if (amount == 0) revert ZeroAmount();
        if (claimed[msg.sender]) revert AlreadyClaimed();
        if (!MerkleProof.verify(proof, merkleRoot, leafOf(msg.sender, amount))) revert InvalidProof();

        claimed[msg.sender] = true;
        totalClaimed += amount;
        token.safeTransfer(msg.sender, amount);
        emit Claimed(msg.sender, amount);
    }

    /// @notice After the deadline, send every unclaimed token to the community pool.
    function sweep() external {
        if (msg.sender != owner) revert NotOwner();
        if (block.timestamp < deadline) revert DeadlineActive();
        if (swept) revert AlreadySwept();

        swept = true;
        uint256 amount = token.balanceOf(address(this));
        if (amount > 0) token.safeTransfer(communityPool, amount);
        emit Swept(communityPool, amount);
    }
}
