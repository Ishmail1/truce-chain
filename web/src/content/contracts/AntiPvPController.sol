// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ITruceToken} from "./interfaces/ITruceToken.sol";
import {ConvictionStaking} from "./ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "./ProtocolOwnedLiquidity.sol";
import {AISentinelRegistry} from "./AISentinelRegistry.sol";

/// @title AntiPvPController
/// @notice Decaying exit fee on transfers into registered AMM pools.
///         100% of collected penalties go to ConvictionStaking and protocol-owned liquidity.
///         The protocol treasury is not a recipient and cannot be configured as one.
contract AntiPvPController {
    uint256 public constant BPS = 10_000;
    uint256 public constant FEE_UNDER_1_DAY_BPS = 2_500;
    uint256 public constant FEE_UNDER_7_DAYS_BPS = 1_500;
    uint256 public constant FEE_UNDER_30_DAYS_BPS = 500;
    uint256 public constant FEE_AFTER_30_DAYS_BPS = 0;

    uint256 public constant STAKING_SHARE_BPS = 7_000;
    uint256 public constant LIQUIDITY_SHARE_BPS = 3_000;

    uint256 public constant LAUNCH_WINDOW = 1 hours;
    uint256 public constant LAUNCH_MAX_TX = 2_500_000 ether;
    uint256 public constant LAUNCH_MAX_WALLET = 5_000_000 ether;

    ITruceToken public immutable token;
    ConvictionStaking public immutable staking;
    ProtocolOwnedLiquidity public immutable liquidityVault;
    address public immutable configurator;

    bool public tradingOpen;
    bool public configurationSealed;
    uint256 public launchTime;

    uint256 public totalPenaltiesCollected;
    uint256 public totalRoutedToStaking;
    uint256 public totalRoutedToLiquidity;

    mapping(address => bool) public isAmm;
    mapping(address => bool) public isExempt;

    AISentinelRegistry public sentinel;

    error NotConfigurator();
    error AlreadySealed();
    error AlreadyOpen();
    error NotToken();
    error ZeroAddress();
    error TradingClosed();
    error LaunchTxCap();
    error LaunchWalletCap();
    error ShareMismatch();

    event AmmSet(address indexed pool, bool allowed);
    event ExemptSet(address indexed account, bool allowed);
    event TradingOpened(uint256 launchTime);
    event Sealed();
    event PenaltyCollected(
        address indexed seller, address indexed pool, uint256 fee, uint256 holdDuration, uint256 feeBps
    );
    event PenaltyRouted(uint256 toStaking, uint256 toLiquidity);

    constructor(
        address token_,
        address staking_,
        address liquidityVault_,
        address configurator_
    ) {
        if (
            token_ == address(0) || staking_ == address(0) || liquidityVault_ == address(0)
                || configurator_ == address(0)
        ) revert ZeroAddress();
        if (STAKING_SHARE_BPS + LIQUIDITY_SHARE_BPS != BPS) revert ShareMismatch();

        token = ITruceToken(token_);
        staking = ConvictionStaking(staking_);
        liquidityVault = ProtocolOwnedLiquidity(liquidityVault_);
        configurator = configurator_;

        isExempt[token_] = true;
        isExempt[staking_] = true;
        isExempt[liquidityVault_] = true;
        isExempt[address(this)] = true;
        isExempt[configurator_] = true;
    }

    function setAmm(address pool, bool allowed) external {
        _onlyConfigurator();
        if (pool == address(0)) revert ZeroAddress();
        isAmm[pool] = allowed;
        emit AmmSet(pool, allowed);
    }

    function setExempt(address account, bool allowed) external {
        _onlyConfigurator();
        if (account == address(0)) revert ZeroAddress();
        isExempt[account] = allowed;
        emit ExemptSet(account, allowed);
    }

    /// @notice Optional sentinel. Can only raise a flagged wallet's fee up to the 25% cap.
    function setSentinel(address sentinel_) external {
        _onlyConfigurator();
        if (sentinel_ == address(0)) revert ZeroAddress();
        sentinel = AISentinelRegistry(sentinel_);
    }

    function openTrading() external {
        _onlyConfigurator();
        if (tradingOpen) revert AlreadyOpen();
        tradingOpen = true;
        launchTime = block.timestamp;
        emit TradingOpened(launchTime);
    }

    /// @notice Drop the deployer's exemption and freeze configuration forever.
    function seal() external {
        _onlyConfigurator();
        configurationSealed = true;
        isExempt[configurator] = false;
        emit ExemptSet(configurator, false);
        emit Sealed();
    }

    function feeBpsFor(address seller) public view returns (uint256) {
        uint256 held = token.holdDuration(seller);
        return feeBpsForDuration(held);
    }

    function feeBpsForDuration(uint256 held) public pure returns (uint256) {
        if (held < 1 days) return FEE_UNDER_1_DAY_BPS;
        if (held < 7 days) return FEE_UNDER_7_DAYS_BPS;
        if (held < 30 days) return FEE_UNDER_30_DAYS_BPS;
        return FEE_AFTER_30_DAYS_BPS;
    }

    function inLaunchWindow() public view returns (bool) {
        if (!tradingOpen) return false;
        uint256 window = LAUNCH_WINDOW;
        if (address(sentinel) != address(0)) {
            window = sentinel.launchWindow();
        }
        return block.timestamp < launchTime + window;
    }

    /// @notice Called by the token before balances move. Returns the exit fee in token units.
    function enforceTransfer(address from, address to, uint256 amount) external view returns (uint256 fee) {
        if (msg.sender != address(token)) revert NotToken();

        if (!tradingOpen && !isExempt[from] && !isExempt[to]) revert TradingClosed();

        if (tradingOpen && inLaunchWindow() && isAmm[from] && !isExempt[to]) {
            if (amount > LAUNCH_MAX_TX) revert LaunchTxCap();
            if (token.balanceOf(to) + amount > LAUNCH_MAX_WALLET) revert LaunchWalletCap();
        }

        if (!isAmm[to] || isExempt[from] || isExempt[to]) return 0;

        uint256 held = token.holdDuration(from);
        uint256 feeBps = feeBpsForDuration(held);
        if (address(sentinel) != address(0)) {
            feeBps = sentinel.boostedFeeBps(from, feeBps);
        }
        if (feeBps == 0) return 0;
        fee = (amount * feeBps) / BPS;
    }

    /// @notice Split a collected penalty. Staking 70%, protocol-owned liquidity 30%, treasury 0%.
    function distributeFee(uint256 fee) external {
        if (msg.sender != address(token)) revert NotToken();
        if (fee == 0) return;

        uint256 toStaking = (fee * STAKING_SHARE_BPS) / BPS;
        uint256 toLiquidity = fee - toStaking;

        totalPenaltiesCollected += fee;
        totalRoutedToStaking += toStaking;
        totalRoutedToLiquidity += toLiquidity;

        if (toStaking > 0) {
            _push(address(staking), toStaking);
            staking.notifyReward(toStaking);
        }
        if (toLiquidity > 0) {
            _push(address(liquidityVault), toLiquidity);
            liquidityVault.noteReceipt(address(this), toLiquidity);
        }

        emit PenaltyRouted(toStaking, toLiquidity);
        emit PenaltyCollected(address(0), address(0), fee, 0, 0);
    }

    function _onlyConfigurator() private view {
        if (configurationSealed) revert AlreadySealed();
        if (msg.sender != configurator) revert NotConfigurator();
    }

    function _push(address to, uint256 amount) private {
        bool ok = IERC20(address(token)).transfer(to, amount);
        if (!ok) revert ZeroAddress();
    }
}
