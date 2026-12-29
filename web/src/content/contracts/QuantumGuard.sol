// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title QuantumGuard
/// @notice Hash-based one-time signatures for a secondary signing and recovery guard.
///         Uses Winternitz-style keccak256 hash chains. A commitment is published first;
///         the public key and signature are revealed only when an action is authorized.
///         Each commitment can authorize exactly one action. This does not replace ECDSA
///         today. It gives wallets and FounderTimeLock a hash-based fallback that does not
///         depend on elliptic-curve signatures.
contract QuantumGuard {
    uint256 public constant WINTERNITZ_W = 16;
    uint256 public constant CHAIN_COUNT = 67;
    uint256 public constant CHAIN_MAX = 15;

    mapping(address => bytes32) public commitmentOf;
    mapping(address => uint256) public nonceOf;
    mapping(address => mapping(bytes32 => bool)) public spentCommitment;

    error ZeroCommitment();
    error NoCommitment();
    error BadCommitment();
    error BadSignature();
    error CommitmentSpent();

    event Committed(address indexed account, bytes32 indexed commitment, uint256 nonce);
    event Authorized(address indexed account, bytes32 indexed commitment, bytes32 actionHash, uint256 nonce);

    /// @notice Publish a hash commitment to a fresh Winternitz public key.
    function commit(bytes32 commitment) external {
        if (commitment == bytes32(0)) revert ZeroCommitment();
        commitmentOf[msg.sender] = commitment;
        emit Committed(msg.sender, commitment, nonceOf[msg.sender]);
    }

    /// @notice Verify a one-time signature and consume the current commitment.
    function authorize(
        address account,
        bytes32[CHAIN_COUNT] calldata publicKey,
        bytes32[CHAIN_COUNT] calldata signature,
        bytes32 actionHash
    ) external returns (bool) {
        bytes32 commitment = commitmentOf[account];
        if (commitment == bytes32(0)) revert NoCommitment();
        if (spentCommitment[account][commitment]) revert CommitmentSpent();
        if (hashPublicKey(publicKey) != commitment) revert BadCommitment();

        bytes32 digest = keccak256(abi.encode(account, nonceOf[account], actionHash));
        if (!verify(publicKey, signature, digest)) revert BadSignature();

        spentCommitment[account][commitment] = true;
        commitmentOf[account] = bytes32(0);
        nonceOf[account] += 1;

        emit Authorized(account, commitment, actionHash, nonceOf[account]);
        return true;
    }

    function hashPublicKey(bytes32[CHAIN_COUNT] calldata publicKey) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(publicKey));
    }

    function verify(
        bytes32[CHAIN_COUNT] calldata publicKey,
        bytes32[CHAIN_COUNT] calldata signature,
        bytes32 digest
    ) public pure returns (bool) {
        uint8[CHAIN_COUNT] memory digits = messageDigits(digest);
        for (uint256 i = 0; i < CHAIN_COUNT; i++) {
            uint256 steps = CHAIN_MAX - digits[i];
            if (hashChain(signature[i], steps) != publicKey[i]) return false;
        }
        return true;
    }

    function messageDigits(bytes32 digest) public pure returns (uint8[CHAIN_COUNT] memory digits) {
        uint256 checksum = 0;
        uint256 value = uint256(digest);
        for (uint256 i = 0; i < 64; i++) {
            uint8 digit = uint8((value >> (252 - (i * 4))) & 0x0f);
            digits[i] = digit;
            checksum += CHAIN_MAX - digit;
        }
        digits[64] = uint8((checksum >> 8) & 0x0f);
        digits[65] = uint8((checksum >> 4) & 0x0f);
        digits[66] = uint8(checksum & 0x0f);
    }

    function hashChain(bytes32 value, uint256 steps) public pure returns (bytes32) {
        for (uint256 i = 0; i < steps; i++) {
            value = keccak256(abi.encodePacked(value));
        }
        return value;
    }
}
