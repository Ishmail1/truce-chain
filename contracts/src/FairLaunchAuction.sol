// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {ProtocolTreasury} from "./ProtocolTreasury.sol";
import {AISentinelRegistry} from "./AISentinelRegistry.sol";
import {ILaunchLpLocker} from "./interfaces/ILaunchLpLocker.sol";

/// @title FairLaunchAuction
/// @notice Batch-clearing launchpad. Every depositor clears at one uniform price.
///         A flat protocol fee is taken from settled proceeds and sent to the treasury.
///         The fee is immutable and hard-capped at 200 bps.
contract FairLaunchAuction is ReentrancyGuard {
    uint256 public constant BPS = 10_000;
    uint256 public constant DEFAULT_PROTOCOL_FEE_BPS = 150;
    uint256 public constant MAX_PROTOCOL_FEE_BPS = 200;
    uint256 public constant LP_SHARE_OF_NET_BPS = 7_000;
    uint256 public constant CREATOR_PROCEEDS_VEST = 180 days;
    uint256 public constant CREATOR_TOKEN_CLIFF = 30 days;
    uint256 public constant CREATOR_TOKEN_VEST = 180 days;

    IERC20 public immutable saleToken;
    ProtocolTreasury public immutable treasury;
    address public immutable creator;
    address public immutable lpLocker;

    uint256 public immutable protocolFeeBps;
    uint256 public immutable saleAmount;
    uint256 public immutable lpTokenAmount;
    uint256 public immutable creatorTokenAmount;
    uint256 public immutable depositStart;
    uint256 public immutable depositEnd;

    bool public funded;
    bool public settled;
    bool public cancelled;

    uint256 public totalRaised;
    uint256 public protocolFeePaid;
    uint256 public lpQuoteLocked;
    uint256 public creatorProceeds;
    uint256 public creatorProceedsReleased;
    uint256 public creatorTokensReleased;
    uint256 public settledAt;

    mapping(address => uint256) public deposits;
    mapping(address => bool) public claimed;

    AISentinelRegistry public sentinel;
    address public immutable deployer;

    error ZeroAddress();
    error ZeroAmount();
    error FeeAboveCap();
    error NotCreator();
    error AlreadyFunded();
    error NotFunded();
    error DepositClosed();
    error DepositNotEnded();
    error AlreadySettled();
    error NotSettled();
    error AlreadyClaimed();
    error NothingToClaim();
    error TransferFailed();
    error CannotCancel();
    error NothingToRelease();
    error CliffActive();
    error SentinelAlreadyBound();

    event Funded(uint256 saleAmount, uint256 lpTokenAmount, uint256 creatorTokenAmount);
    event Deposited(address indexed account, uint256 amount, uint256 totalRaised);
    event Settled(
        uint256 totalRaised,
        uint256 protocolFee,
        uint256 lpQuote,
        uint256 creatorProceeds,
        uint256 clearingPriceWad
    );
    event Claimed(address indexed account, uint256 tokensOut, uint256 deposit);
    event Cancelled();
    event CreatorProceedsReleased(uint256 amount);
    event CreatorTokensReleased(uint256 amount);

    constructor(
        address saleToken_,
        address treasury_,
        address creator_,
        address lpLocker_,
        uint256 protocolFeeBps_,
        uint256 saleAmount_,
        uint256 lpTokenAmount_,
        uint256 creatorTokenAmount_,
        uint256 depositStart_,
        uint256 depositEnd_
    ) {
        if (
            saleToken_ == address(0) || treasury_ == address(0) || creator_ == address(0)
                || lpLocker_ == address(0)
        ) revert ZeroAddress();
        if (protocolFeeBps_ > MAX_PROTOCOL_FEE_BPS) revert FeeAboveCap();
        if (saleAmount_ == 0 || lpTokenAmount_ == 0 || creatorTokenAmount_ == 0) revert ZeroAmount();
        if (depositEnd_ <= depositStart_) revert ZeroAmount();

        saleToken = IERC20(saleToken_);
        treasury = ProtocolTreasury(payable(treasury_));
        creator = creator_;
        lpLocker = lpLocker_;
        protocolFeeBps = protocolFeeBps_;
        saleAmount = saleAmount_;
        lpTokenAmount = lpTokenAmount_;
        creatorTokenAmount = creatorTokenAmount_;
        depositStart = depositStart_;
        depositEnd = depositEnd_;
        deployer = msg.sender;
    }

    /// @notice Creator deposits sale, LP, and mandatory vesting inventory.
    function fund() external nonReentrant {
        if (msg.sender != creator) revert NotCreator();
        if (funded) revert AlreadyFunded();
        funded = true;
        uint256 total = saleAmount + lpTokenAmount + creatorTokenAmount;
        bool pulled = saleToken.transferFrom(creator, address(this), total);
        if (!pulled) revert TransferFailed();
        emit Funded(saleAmount, lpTokenAmount, creatorTokenAmount);
    }

    /// @notice Bind the sentinel once, before deposits. The sentinel can only cap flagged clusters.
    function bindSentinel(address sentinel_) external {
        if (msg.sender != creator && msg.sender != deployer) revert NotCreator();
        if (sentinel_ == address(0)) revert ZeroAddress();
        if (address(sentinel) != address(0)) revert SentinelAlreadyBound();
        sentinel = AISentinelRegistry(sentinel_);
    }

    function deposit() external payable nonReentrant {
        if (!funded || cancelled) revert NotFunded();
        if (block.timestamp < depositStart || block.timestamp >= depositEnd) revert DepositClosed();
        if (msg.value == 0) revert ZeroAmount();
        if (address(sentinel) != address(0)) {
            sentinel.enforceClusterDeposit(msg.sender, msg.value);
        }

        deposits[msg.sender] += msg.value;
        totalRaised += msg.value;
        emit Deposited(msg.sender, msg.value, totalRaised);
    }

    /// @notice Uniform clearing. Fee is taken from raised proceeds, never from PvP penalties.
    function settle() external nonReentrant {
        if (!funded || cancelled) revert NotFunded();
        if (settled) revert AlreadySettled();
        if (block.timestamp < depositEnd) revert DepositNotEnded();
        if (totalRaised == 0) revert ZeroAmount();

        settled = true;
        settledAt = block.timestamp;

        uint256 fee = (totalRaised * protocolFeeBps) / BPS;
        uint256 net = totalRaised - fee;
        uint256 lpQuote = (net * LP_SHARE_OF_NET_BPS) / BPS;
        uint256 creatorNet = net - lpQuote;

        protocolFeePaid = fee;
        lpQuoteLocked = lpQuote;
        creatorProceeds = creatorNet;

        if (fee > 0) {
            (bool feeOk,) = address(treasury).call{value: fee}("");
            if (!feeOk) revert TransferFailed();
        }

        _push(lpLocker, lpTokenAmount);
        if (lpQuote > 0) {
            (bool lpOk,) = lpLocker.call{value: lpQuote}("");
            if (!lpOk) revert TransferFailed();
        }

        (address pool, uint256 lpAmount, uint256 unlockAt) = ILaunchLpLocker(lpLocker).graduate(address(saleToken));
        if (pool == address(0) || lpAmount == 0 || unlockAt == 0) revert TransferFailed();

        emit Settled(totalRaised, fee, lpQuote, creatorNet, clearingPriceWad());
    }

    function claim() external nonReentrant {
        if (!settled) revert NotSettled();
        if (claimed[msg.sender]) revert AlreadyClaimed();
        uint256 deposited = deposits[msg.sender];
        if (deposited == 0) revert NothingToClaim();

        claimed[msg.sender] = true;
        uint256 tokensOut = (deposited * saleAmount) / totalRaised;
        _pushToken(msg.sender, tokensOut);
        emit Claimed(msg.sender, tokensOut, deposited);
    }

    function claimRefund() external nonReentrant {
        if (!cancelled) revert CannotCancel();
        uint256 deposited = deposits[msg.sender];
        if (deposited == 0) revert NothingToClaim();
        deposits[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: deposited}("");
        if (!ok) revert TransferFailed();
    }

    /// @notice If nobody deposited, the creator may reclaim inventory after the window.
    function cancelUnfilled() external nonReentrant {
        if (msg.sender != creator) revert NotCreator();
        if (!funded || settled || cancelled) revert CannotCancel();
        if (block.timestamp < depositEnd) revert DepositNotEnded();
        if (totalRaised != 0) revert CannotCancel();
        cancelled = true;
        _pushToken(creator, saleAmount + lpTokenAmount + creatorTokenAmount);
        emit Cancelled();
    }

    function releaseCreatorProceeds() external nonReentrant {
        if (!settled) revert NotSettled();
        uint256 vested = vestedCreatorProceeds();
        if (vested <= creatorProceedsReleased) revert NothingToRelease();
        uint256 amount = vested - creatorProceedsReleased;
        creatorProceedsReleased = vested;
        (bool ok,) = creator.call{value: amount}("");
        if (!ok) revert TransferFailed();
        emit CreatorProceedsReleased(amount);
    }

    function releaseCreatorTokens() external nonReentrant {
        if (!settled) revert NotSettled();
        if (block.timestamp < settledAt + CREATOR_TOKEN_CLIFF) revert CliffActive();
        uint256 vested = vestedCreatorTokens();
        if (vested <= creatorTokensReleased) revert NothingToRelease();
        uint256 amount = vested - creatorTokensReleased;
        creatorTokensReleased = vested;
        _pushToken(creator, amount);
        emit CreatorTokensReleased(amount);
    }

    function vestedCreatorProceeds() public view returns (uint256) {
        if (!settled) return 0;
        uint256 elapsed = block.timestamp - settledAt;
        if (elapsed >= CREATOR_PROCEEDS_VEST) return creatorProceeds;
        return (creatorProceeds * elapsed) / CREATOR_PROCEEDS_VEST;
    }

    function vestedCreatorTokens() public view returns (uint256) {
        if (!settled) return 0;
        uint256 cliff = settledAt + CREATOR_TOKEN_CLIFF;
        if (block.timestamp < cliff) return 0;
        uint256 elapsed = block.timestamp - cliff;
        if (elapsed >= CREATOR_TOKEN_VEST) return creatorTokenAmount;
        return (creatorTokenAmount * elapsed) / CREATOR_TOKEN_VEST;
    }

    /// @notice Quote units per 1e18 sale tokens.
    function clearingPriceWad() public view returns (uint256) {
        if (totalRaised == 0 || saleAmount == 0) return 0;
        return (totalRaised * 1e18) / saleAmount;
    }

    function previewClaim(address account) external view returns (uint256) {
        if (!settled || totalRaised == 0) return 0;
        return (deposits[account] * saleAmount) / totalRaised;
    }

    function _pushToken(address to, uint256 amount) private {
        bool ok = saleToken.transfer(to, amount);
        if (!ok) revert TransferFailed();
    }

    function _push(address to, uint256 amount) private {
        bool ok = saleToken.transfer(to, amount);
        if (!ok) revert TransferFailed();
    }

    receive() external payable {
        revert DepositClosed();
    }
}

/// @title FairLaunchFactory
/// @notice Deploys auctions at the default 150 bps fee. The factory cannot set a fee above the cap.
contract FairLaunchFactory is ReentrancyGuard {
    uint256 public constant DEFAULT_PROTOCOL_FEE_BPS = 150;
    uint256 public constant MAX_PROTOCOL_FEE_BPS = 200;

    ProtocolTreasury public immutable treasury;
    address public immutable lpLocker;
    AISentinelRegistry public immutable sentinel;

    address[] public auctions;

    error FeeAboveCap();
    error ZeroAddress();

    event AuctionCreated(address indexed auction, address indexed creator, address saleToken, uint256 feeBps);

    /// @param sentinel_ Optional. Pass address(0) to launch without the auditor gate.
    constructor(address treasury_, address lpLocker_, address sentinel_) {
        if (treasury_ == address(0) || lpLocker_ == address(0)) revert ZeroAddress();
        if (DEFAULT_PROTOCOL_FEE_BPS > MAX_PROTOCOL_FEE_BPS) revert FeeAboveCap();
        treasury = ProtocolTreasury(payable(treasury_));
        lpLocker = lpLocker_;
        sentinel = AISentinelRegistry(sentinel_);
    }

    function auctionCount() external view returns (uint256) {
        return auctions.length;
    }

    function createAuction(
        address saleToken,
        uint256 saleAmount,
        uint256 lpTokenAmount,
        uint256 creatorTokenAmount,
        uint256 depositStart,
        uint256 depositEnd
    ) external nonReentrant returns (address auction) {
        if (address(sentinel) != address(0)) {
            sentinel.requireLaunchAllowed(saleToken);
        }
        auction = address(
            new FairLaunchAuction(
                saleToken,
                address(treasury),
                msg.sender,
                lpLocker,
                DEFAULT_PROTOCOL_FEE_BPS,
                saleAmount,
                lpTokenAmount,
                creatorTokenAmount,
                depositStart,
                depositEnd
            )
        );
        if (address(sentinel) != address(0)) {
            FairLaunchAuction(payable(auction)).bindSentinel(address(sentinel));
            sentinel.registerAuction(auction);
        }
        auctions.push(auction);
        emit AuctionCreated(auction, msg.sender, saleToken, DEFAULT_PROTOCOL_FEE_BPS);
    }
}
