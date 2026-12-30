// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IDexAdapter} from "./interfaces/IDexAdapter.sol";
import {IAerodromeFactory, IAerodromePool, IAerodromeRouter} from "./interfaces/IAerodrome.sol";

/// @title AerodromeClassicAdapter
/// @notice First DEX target: Aerodrome classic volatile pools on Base.
///         Uniswap v3 is not used because concentrated-liquidity accounting
///         does not support the TRUCE fee-on-transfer exit penalty.
///         Liquidity adds and removes go through this adapter so the pool
///         transfer is made by an exempt protocol address. Wallet sells that
///         call the Aerodrome router still transfer from the seller into the
///         pool and pay the decaying penalty.
contract AerodromeClassicAdapter is IDexAdapter, ReentrancyGuard {
    using SafeERC20 for IERC20;

    address public constant BASE_ROUTER = 0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43;
    address public constant BASE_FACTORY = 0x420DD381b31aEf6683db6B902084cB0FFECe40Da;
    address public constant BASE_WETH = 0x4200000000000000000000000000000000000006;

    IAerodromeRouter public immutable aeroRouter;
    IAerodromeFactory public immutable aeroFactory;
    address public immutable wethToken;

    address public locker;
    mapping(address => address) public poolOf;

    error ZeroAddress();
    error ZeroAmount();
    error LockerAlreadyBound();
    error NotLocker();
    error TransferFailed();
    error PoolMissing();
    error Expired();
    error InsufficientAmount();

    event LockerBound(address indexed locker);
    event LiquidityAdded(address indexed provider, address indexed token, address indexed pool, uint256 liquidity);
    event LiquidityRemoved(address indexed provider, address indexed token, address indexed pool, uint256 liquidity);

    constructor(address router_, address factory_, address weth_) {
        if (router_ == address(0) || factory_ == address(0) || weth_ == address(0)) revert ZeroAddress();
        aeroRouter = IAerodromeRouter(router_);
        aeroFactory = IAerodromeFactory(factory_);
        wethToken = weth_;
    }

    function bindLocker(address locker_) external {
        if (locker_ == address(0)) revert ZeroAddress();
        if (locker != address(0)) revert LockerAlreadyBound();
        locker = locker_;
        emit LockerBound(locker_);
    }

    function router() external view returns (address) {
        return address(aeroRouter);
    }

    function factory() external view returns (address) {
        return address(aeroFactory);
    }

    function weth() external view returns (address) {
        return wethToken;
    }

    function poolFor(address token) public view returns (address pool) {
        pool = poolOf[token];
        if (pool == address(0)) {
            pool = aeroFactory.getPool(token, wethToken, false);
        }
    }

    /// @inheritdoc IDexAdapter
    function seedLiquidity(address token, uint256 tokenAmount, address lpRecipient)
        external
        payable
        nonReentrant
        returns (address pool, address lpToken, uint256 lpAmount, uint256 tokenUsed, uint256 ethUsed)
    {
        if (msg.sender != locker) revert NotLocker();
        if (token == address(0) || lpRecipient == address(0)) revert ZeroAddress();
        if (tokenAmount == 0 || msg.value == 0) revert ZeroAmount();

        IERC20(token).safeTransferFrom(msg.sender, address(this), tokenAmount);
        (pool, lpAmount, tokenUsed, ethUsed) = _addLiquidity(token, tokenAmount, msg.value, lpRecipient);
        lpToken = pool;

        if (tokenUsed < tokenAmount) {
            IERC20(token).safeTransfer(msg.sender, tokenAmount - tokenUsed);
        }
        if (ethUsed < msg.value) {
            (bool ok,) = msg.sender.call{value: msg.value - ethUsed}("");
            if (!ok) revert TransferFailed();
        }

        emit PoolSeeded(token, pool, lpToken, tokenUsed, ethUsed, lpAmount);
    }

    /// @notice Add TRUCE/WETH liquidity without paying the exit fee.
    ///         Tokens move wallet -> adapter -> pool. The adapter is exempt.
    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        uint256 deadline
    ) external payable nonReentrant returns (uint256 amountToken, uint256 amountETH, uint256 liquidity) {
        if (token == address(0)) revert ZeroAddress();
        if (amountTokenDesired == 0 || msg.value == 0) revert ZeroAmount();

        if (deadline < block.timestamp) revert Expired();

        IERC20(token).safeTransferFrom(msg.sender, address(this), amountTokenDesired);
        address pool = _ensurePool(token);

        IERC20(token).forceApprove(address(aeroRouter), amountTokenDesired);
        (amountToken, amountETH, liquidity) = aeroRouter.addLiquidityETH{value: msg.value}(
            token, false, amountTokenDesired, amountTokenMin, amountETHMin, msg.sender, deadline
        );
        IERC20(token).forceApprove(address(aeroRouter), 0);

        if (amountToken < amountTokenDesired) {
            IERC20(token).safeTransfer(msg.sender, amountTokenDesired - amountToken);
        }
        if (amountETH < msg.value) {
            (bool ok,) = msg.sender.call{value: msg.value - amountETH}("");
            if (!ok) revert TransferFailed();
        }

        emit LiquidityAdded(msg.sender, token, pool, liquidity);
    }

    function _ensurePool(address token) private returns (address pool) {
        pool = aeroFactory.getPool(token, wethToken, false);
        if (pool == address(0)) {
            pool = aeroFactory.createPool(token, wethToken, false);
        }
        poolOf[token] = pool;
    }

    /// @notice Remove liquidity through the adapter. Pool burns to this contract,
    ///         then TRUCE returns to the provider. Removes are not exit-fee sells.
    function removeLiquidityETH(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        uint256 deadline
    ) external nonReentrant returns (uint256 amountETH) {
        address pool = poolFor(token);
        if (pool == address(0)) revert PoolMissing();
        if (liquidity == 0) revert ZeroAmount();

        IERC20(pool).safeTransferFrom(msg.sender, address(this), liquidity);
        IERC20(pool).forceApprove(address(aeroRouter), liquidity);

        amountETH = aeroRouter.removeLiquidityETHSupportingFeeOnTransferTokens(
            token, false, liquidity, amountTokenMin, amountETHMin, msg.sender, deadline
        );

        emit LiquidityRemoved(msg.sender, token, pool, liquidity);
    }

    function _addLiquidity(address token, uint256 tokenAmount, uint256 ethAmount, address lpRecipient)
        private
        returns (address pool, uint256 lpAmount, uint256 tokenUsed, uint256 ethUsed)
    {
        pool = aeroFactory.getPool(token, wethToken, false);
        if (pool == address(0)) {
            pool = aeroFactory.createPool(token, wethToken, false);
        }
        poolOf[token] = pool;

        IERC20(token).forceApprove(address(aeroRouter), tokenAmount);
        (tokenUsed, ethUsed, lpAmount) = aeroRouter.addLiquidityETH{value: ethAmount}(
            token, false, tokenAmount, 0, 0, lpRecipient, block.timestamp
        );
        IERC20(token).forceApprove(address(aeroRouter), 0);

        if (lpAmount == 0 || IAerodromePool(pool).balanceOf(lpRecipient) == 0) revert ZeroAmount();
    }

    receive() external payable {}
}
