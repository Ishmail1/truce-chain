// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title AISentinelRegistry
/// @notice Records cryptographic attestations from the launch auditor, the sybil sentinel,
///         and the bounded fee guard. The registry cannot move user funds. Every action is
///         limited by immutable hard caps.
contract AISentinelRegistry {
    uint256 public constant MAX_RISK_SCORE = 100;
    uint256 public constant MAX_LAUNCH_RISK = 40;
    uint256 public constant CLUSTER_DEPOSIT_CAP = 2 ether;
    uint256 public constant MIN_LAUNCH_WINDOW = 30 minutes;
    uint256 public constant MAX_LAUNCH_WINDOW = 2 hours;
    uint256 public constant MAX_PVP_FEE_BPS = 2_500;
    uint256 public constant CLUSTER_FEE_BOOST_BPS = 1_000;

    address public immutable attestor;

    struct AuditRecord {
        bytes32 bytecodeHash;
        bytes32 auditHash;
        uint8 riskScore;
        bool honeypot;
        bool hiddenMint;
        bool rugHook;
        uint64 recordedAt;
        bool recorded;
    }

    mapping(address => AuditRecord) public audits;
    mapping(address => bytes32) public clusterOf;
    mapping(bytes32 => bool) public clusterFlagged;
    mapping(bytes32 => bytes32) public clusterEvidence;
    mapping(bytes32 => uint256) public clusterDeposited;

    uint256 public launchWindow = 1 hours;
    address public auctionFactory;
    mapping(address => bool) public registeredAuction;

    error NotAttestor();
    error ZeroAddress();
    error AlreadyAudited();
    error RiskOutOfRange();
    error LaunchBlocked();
    error ClusterCap();
    error WindowOutOfRange();
    error EmptyCluster();
    error NotFactory();
    error FactoryAlreadyBound();
    error NotAuction();

    event AuditRecorded(
        address indexed token,
        bytes32 bytecodeHash,
        bytes32 auditHash,
        uint8 riskScore,
        bool honeypot,
        bool hiddenMint,
        bool rugHook
    );
    event ClusterFlagged(bytes32 indexed clusterId, bytes32 evidenceHash, uint256 memberCount);
    event ClusterDepositNoted(bytes32 indexed clusterId, address indexed wallet, uint256 amount);
    event LaunchWindowProposed(uint256 previousWindow, uint256 newWindow);

    constructor(address attestor_) {
        if (attestor_ == address(0)) revert ZeroAddress();
        attestor = attestor_;
    }

    function bindFactory(address factory) external {
        if (msg.sender != attestor) revert NotAttestor();
        if (factory == address(0)) revert ZeroAddress();
        if (auctionFactory != address(0)) revert FactoryAlreadyBound();
        auctionFactory = factory;
    }

    function registerAuction(address auction) external {
        if (msg.sender != auctionFactory) revert NotFactory();
        if (auction == address(0)) revert ZeroAddress();
        registeredAuction[auction] = true;
    }

    /// @notice Store an immutable pre-launch audit. One record per token.
    function recordAudit(
        address token,
        bytes32 bytecodeHash,
        bytes32 auditHash,
        uint8 riskScore,
        bool honeypot,
        bool hiddenMint,
        bool rugHook
    ) external {
        if (msg.sender != attestor) revert NotAttestor();
        if (token == address(0)) revert ZeroAddress();
        if (audits[token].recorded) revert AlreadyAudited();
        if (riskScore > MAX_RISK_SCORE) revert RiskOutOfRange();
        if (bytecodeHash == bytes32(0) || auditHash == bytes32(0)) revert ZeroAddress();

        audits[token] = AuditRecord({
            bytecodeHash: bytecodeHash,
            auditHash: auditHash,
            riskScore: riskScore,
            honeypot: honeypot,
            hiddenMint: hiddenMint,
            rugHook: rugHook,
            recordedAt: uint64(block.timestamp),
            recorded: true
        });

        emit AuditRecorded(token, bytecodeHash, auditHash, riskScore, honeypot, hiddenMint, rugHook);
    }

    function launchAllowed(address token) public view returns (bool) {
        AuditRecord storage audit = audits[token];
        if (!audit.recorded) return false;
        if (audit.riskScore > MAX_LAUNCH_RISK) return false;
        if (audit.honeypot || audit.hiddenMint || audit.rugHook) return false;
        return true;
    }

    function requireLaunchAllowed(address token) external view {
        if (!launchAllowed(token)) revert LaunchBlocked();
    }

    /// @notice Flag a coordinated wallet-splitting cluster. Membership is append-only.
    function flagCluster(bytes32 clusterId, address[] calldata members, bytes32 evidenceHash) external {
        if (msg.sender != attestor) revert NotAttestor();
        if (clusterId == bytes32(0) || evidenceHash == bytes32(0)) revert ZeroAddress();
        if (members.length == 0) revert EmptyCluster();

        clusterFlagged[clusterId] = true;
        clusterEvidence[clusterId] = evidenceHash;
        for (uint256 i = 0; i < members.length; i++) {
            if (members[i] == address(0)) revert ZeroAddress();
            clusterOf[members[i]] = clusterId;
        }
        emit ClusterFlagged(clusterId, evidenceHash, members.length);
    }

    function isFlagged(address wallet) public view returns (bool) {
        bytes32 clusterId = clusterOf[wallet];
        return clusterId != bytes32(0) && clusterFlagged[clusterId];
    }

    /// @notice Cap combined deposits from a flagged cluster. Called by a launch auction.
    function enforceClusterDeposit(address wallet, uint256 amount) external {
        if (!registeredAuction[msg.sender]) revert NotAuction();
        bytes32 clusterId = clusterOf[wallet];
        if (clusterId == bytes32(0) || !clusterFlagged[clusterId]) return;
        uint256 next = clusterDeposited[clusterId] + amount;
        if (next > CLUSTER_DEPOSIT_CAP) revert ClusterCap();
        clusterDeposited[clusterId] = next;
        emit ClusterDepositNoted(clusterId, wallet, amount);
    }

    /// @notice Raise a flagged wallet by one PvP tier, never above the 25% hard cap.
    function boostedFeeBps(address wallet, uint256 baseFeeBps) external view returns (uint256) {
        if (!isFlagged(wallet) || baseFeeBps == 0) return baseFeeBps;
        uint256 boosted = baseFeeBps + CLUSTER_FEE_BOOST_BPS;
        if (boosted > MAX_PVP_FEE_BPS) return MAX_PVP_FEE_BPS;
        return boosted;
    }

    /// @notice Propose a launch-window length. Rejected outside the immutable caps.
    function proposeLaunchWindow(uint256 newWindow) external {
        if (msg.sender != attestor) revert NotAttestor();
        if (newWindow < MIN_LAUNCH_WINDOW || newWindow > MAX_LAUNCH_WINDOW) revert WindowOutOfRange();
        uint256 previous = launchWindow;
        launchWindow = newWindow;
        emit LaunchWindowProposed(previous, newWindow);
    }
}
