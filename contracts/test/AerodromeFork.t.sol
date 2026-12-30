// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {TruceToken} from "../src/TruceToken.sol";
import {AntiPvPController} from "../src/AntiPvPController.sol";
import {FounderTimeLock} from "../src/FounderTimeLock.sol";
import {ConvictionStaking} from "../src/ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "../src/ProtocolOwnedLiquidity.sol";
import {LaunchLpLocker} from "../src/LaunchLpLocker.sol";
import {AerodromeClassicAdapter} from "../src/AerodromeClassicAdapter.sol";
import {IAerodromeFactory, IAerodromePool, IAerodromeRouter} from "../src/interfaces/IAerodrome.sol";

/// @notice Base mainnet fork against live Aerodrome classic contracts.
///         Skips when the public RPC is unreachable so unit tests still pass offline.
contract AerodromeForkTest is Test {
    address constant FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;

    bool internal forked;

    TruceToken token;
    FounderTimeLock founderLock;
    ConvictionStaking staking;
    ProtocolOwnedLiquidity pol;
    AntiPvPController controller;
    AerodromeClassicAdapter adapter;
    LaunchLpLocker locker;

    address liquidity = address(0x11);
    address sniper = address(0x51);

    receive() external payable {}

    function setUp() public {
        try vm.createSelectFork(vm.envOr("BASE_RPC_URL", string("https://mainnet.base.org"))) {
            forked = block.chainid == 8453;
        } catch {
            forked = false;
        }
        if (!forked) return;

        token = new TruceToken();
        founderLock = new FounderTimeLock(address(token), FOUNDER);
        staking = new ConvictionStaking(address(token));
        pol = new ProtocolOwnedLiquidity(address(token));
        controller = new AntiPvPController(address(token), address(staking), address(pol), address(this));
        staking.bindNotifier(address(controller));

        adapter = new AerodromeClassicAdapter(
            0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43,
            0x420DD381b31aEf6683db6B902084cB0FFECe40Da,
            0x4200000000000000000000000000000000000006
        );
        locker = new LaunchLpLocker(address(adapter));
        adapter.bindLocker(address(locker));

        token.distribute(address(0xC0), liquidity, address(founderLock), address(staking), address(0x66));
        token.bindController(address(controller));
        token.setProtocol(address(staking), true);
        token.setProtocol(address(founderLock), true);
        token.sealProtocol();

        controller.setExempt(address(0xC0), true);
        controller.setExempt(liquidity, true);
        controller.setExempt(address(0x66), true);
        controller.setExempt(address(founderLock), true);
        controller.setExempt(address(locker), true);
        controller.setExempt(address(adapter), true);
        controller.setExempt(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43, true);

        vm.prank(liquidity);
        token.transfer(address(locker), 2_000_000 ether);
        vm.deal(address(locker), 20 ether);
    }

    function test_ForkAerodromeContractsAreLive() public {
        if (!forked) {
            vm.skip(true);
            return;
        }
        assertEq(
            IAerodromeRouter(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43).defaultFactory(),
            0x420DD381b31aEf6683db6B902084cB0FFECe40Da
        );
        assertEq(
            IAerodromeRouter(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43).weth(),
            0x4200000000000000000000000000000000000006
        );
        address wethUsdc = IAerodromeFactory(0x420DD381b31aEf6683db6B902084cB0FFECe40Da).getPool(
            0x4200000000000000000000000000000000000006, 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913, false
        );
        assertTrue(wethUsdc != address(0));
    }

    function test_ForkGraduationLocksAerodromeLp() public {
        if (!forked) {
            vm.skip(true);
            return;
        }

        (address pool, uint256 lpAmount, uint256 unlockAt) = locker.graduate(address(token));
        assertTrue(pool != address(0));
        assertEq(
            IAerodromeFactory(0x420DD381b31aEf6683db6B902084cB0FFECe40Da).getPool(
                address(token), 0x4200000000000000000000000000000000000006, false
            ),
            pool
        );
        assertGt(lpAmount, 0);
        assertEq(IAerodromePool(pool).balanceOf(address(locker)), lpAmount);
        assertEq(unlockAt, block.timestamp + locker.LP_LOCK_DURATION());
        assertEq(locker.lockedLp(address(token)), lpAmount);

        vm.expectRevert(LaunchLpLocker.WithdrawDisabled.selector);
        locker.withdrawLp(address(token));
    }

    function test_ForkEarlySellThroughAerodromePaysPenalty() public {
        if (!forked) {
            vm.skip(true);
            return;
        }

        (address pool,,) = locker.graduate(address(token));
        controller.setAmm(pool, true);
        controller.setExempt(liquidity, false);
        controller.openTrading();

        IAerodromeRouter.Route[] memory buyRoute = new IAerodromeRouter.Route[](1);
        buyRoute[0] = IAerodromeRouter.Route({
            from: 0x4200000000000000000000000000000000000006,
            to: address(token),
            stable: false,
            factory: 0x420DD381b31aEf6683db6B902084cB0FFECe40Da
        });

        vm.deal(sniper, 1 ether);
        vm.prank(sniper);
        IAerodromeRouter(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43).swapExactETHForTokensSupportingFeeOnTransferTokens{
            value: 0.2 ether
        }(1, buyRoute, sniper, block.timestamp);

        uint256 bought = token.balanceOf(sniper);
        assertGt(bought, 0);

        uint256 stakingBefore = token.balanceOf(address(staking));
        uint256 polBefore = token.balanceOf(address(pol));

        IAerodromeRouter.Route[] memory sellRoute = new IAerodromeRouter.Route[](1);
        sellRoute[0] = IAerodromeRouter.Route({
            from: address(token),
            to: 0x4200000000000000000000000000000000000006,
            stable: false,
            factory: 0x420DD381b31aEf6683db6B902084cB0FFECe40Da
        });

        vm.startPrank(sniper);
        token.approve(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43, bought);
        IAerodromeRouter(0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43).swapExactTokensForETHSupportingFeeOnTransferTokens(
            bought, 0, sellRoute, sniper, block.timestamp
        );
        vm.stopPrank();

        uint256 fee = (bought * 2_500) / 10_000;
        assertEq(controller.totalPenaltiesCollected(), fee);
        assertEq(token.balanceOf(address(staking)), stakingBefore + (fee * 7_000) / 10_000);
        assertEq(token.balanceOf(address(pol)), polBefore + (fee - (fee * 7_000) / 10_000));
        assertEq(token.balanceOf(sniper), 0);
        assertEq(IERC20(pool).balanceOf(address(locker)), locker.lockedLp(address(token)));
    }

    function test_ForkAdapterAddLiquidityDoesNotChargeExitFee() public {
        if (!forked) {
            vm.skip(true);
            return;
        }

        (address pool,,) = locker.graduate(address(token));
        controller.setAmm(pool, true);
        controller.openTrading();

        vm.prank(liquidity);
        token.transfer(sniper, 10_000 ether);
        vm.deal(sniper, 2 ether);

        uint256 penaltiesBefore = controller.totalPenaltiesCollected();
        vm.startPrank(sniper);
        token.approve(address(adapter), 10_000 ether);
        adapter.addLiquidityETH{value: 0.1 ether}(address(token), 10_000 ether, 0, 0, block.timestamp);
        vm.stopPrank();

        assertEq(controller.totalPenaltiesCollected(), penaltiesBefore);
        assertGt(IERC20(pool).balanceOf(sniper), 0);
    }
}
