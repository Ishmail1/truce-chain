// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {TruceToken} from "../src/TruceToken.sol";
import {AntiPvPController} from "../src/AntiPvPController.sol";
import {FounderTimeLock} from "../src/FounderTimeLock.sol";
import {ConvictionStaking} from "../src/ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "../src/ProtocolOwnedLiquidity.sol";
import {ProtocolTreasury} from "../src/ProtocolTreasury.sol";
import {FairLaunchAuction} from "../src/FairLaunchAuction.sol";
import {LaunchLpLocker} from "../src/LaunchLpLocker.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";
import {MockDexAdapter, MockVolatilePool} from "../src/mocks/MockDexAdapter.sol";

contract LiquidityGraduationTest is Test {
    address constant FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;

    ProtocolTreasury treasury;
    MockDexAdapter adapter;
    LaunchLpLocker locker;
    MockERC20 sale;
    FairLaunchAuction auction;

    address alice = address(0xA11CE);
    address bob = address(0xB0B);

    receive() external payable {}

    function setUp() public {
        vm.warp(1_800_000_000);
        treasury = new ProtocolTreasury(FOUNDER);
        adapter = new MockDexAdapter();
        locker = new LaunchLpLocker(address(adapter));
        adapter.bindLocker(address(locker));

        sale = new MockERC20("Launch", "LNCH", 1_000_000 ether, address(this));
        auction = new FairLaunchAuction(
            address(sale),
            address(treasury),
            address(this),
            address(locker),
            150,
            500_000 ether,
            300_000 ether,
            200_000 ether,
            block.timestamp,
            block.timestamp + 1 days
        );
        sale.approve(address(auction), 1_000_000 ether);
        auction.fund();
    }

    function test_SettleSeedsPoolAndLocksLp() public {
        vm.deal(alice, 4 ether);
        vm.deal(bob, 6 ether);
        vm.prank(alice);
        auction.deposit{value: 4 ether}();
        vm.prank(bob);
        auction.deposit{value: 6 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        (address pool, address lpToken, uint256 lpAmount,,,, uint256 unlockAt, bool graduated) =
            locker.graduations(address(sale));
        assertTrue(graduated);
        assertTrue(pool != address(0));
        assertEq(adapter.poolFor(address(sale)), pool);
        assertEq(lpToken, address(MockVolatilePool(payable(pool)).lp()));
        assertGt(lpAmount, 0);
        assertEq(IERC20(lpToken).balanceOf(address(locker)), lpAmount);
        assertEq(sale.balanceOf(pool), 300_000 ether);
        assertEq(pool.balance, auction.lpQuoteLocked());
        assertEq(unlockAt, block.timestamp + locker.LP_LOCK_DURATION());
        assertEq(sale.balanceOf(address(locker)), 0);
        assertEq(address(locker).balance, 0);
    }

    function test_NobodyCanWithdrawLpEarlyOrLate() public {
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        auction.deposit{value: 10 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        vm.expectRevert(LaunchLpLocker.WithdrawDisabled.selector);
        locker.withdrawLp(address(sale));
        vm.expectRevert(LaunchLpLocker.WithdrawDisabled.selector);
        locker.withdraw(address(sale), 1);

        vm.warp(block.timestamp + locker.LP_LOCK_DURATION() + 1);
        vm.expectRevert(LaunchLpLocker.WithdrawDisabled.selector);
        locker.withdrawLp(address(sale));

        (,, uint256 lpAmount,,,,,) = locker.graduations(address(sale));
        assertEq(locker.lockedLp(address(sale)), lpAmount);
    }

    function test_GraduateIsOneShot() public {
        vm.deal(alice, 2 ether);
        vm.prank(alice);
        auction.deposit{value: 2 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        vm.expectRevert(LaunchLpLocker.AlreadyGraduated.selector);
        locker.graduate(address(sale));
    }

    function test_TruceSellIntoGraduatedStylePoolPaysDecayingPenalty() public {
        TruceToken token = new TruceToken();
        FounderTimeLock founderLock = new FounderTimeLock(address(token), FOUNDER);
        ConvictionStaking staking = new ConvictionStaking(address(token));
        ProtocolOwnedLiquidity pol = new ProtocolOwnedLiquidity(address(token));
        AntiPvPController controller =
            new AntiPvPController(address(token), address(staking), address(pol), address(this));
        staking.bindNotifier(address(controller));

        MockDexAdapter truceAdapter = new MockDexAdapter();
        LaunchLpLocker truceLocker = new LaunchLpLocker(address(truceAdapter));
        truceAdapter.bindLocker(address(truceLocker));

        address community = address(0xC0);
        address liquidity = address(0x11);
        address publicGoods = address(0x66);
        token.distribute(community, liquidity, address(founderLock), address(staking), publicGoods);
        token.bindController(address(controller));
        token.setProtocol(address(staking), true);
        token.setProtocol(address(founderLock), true);
        token.sealProtocol();

        controller.setExempt(community, true);
        controller.setExempt(liquidity, true);
        controller.setExempt(publicGoods, true);
        controller.setExempt(address(founderLock), true);
        controller.setExempt(address(truceLocker), true);
        controller.setExempt(address(truceAdapter), true);
        controller.setExempt(truceAdapter.router(), true);

        vm.startPrank(liquidity);
        token.transfer(address(truceLocker), 1_000_000 ether);
        vm.stopPrank();
        vm.deal(address(truceLocker), 10 ether);
        (address pool,,) = truceLocker.graduate(address(token));
        controller.setAmm(pool, true);
        controller.setExempt(liquidity, false);
        controller.openTrading();
        controller.seal();

        address sniper = address(0x51);
        vm.deal(sniper, 1 ether);
        vm.prank(sniper);
        MockVolatilePool(payable(pool)).buy{value: 1 ether}(sniper, 1_000 ether);

        uint256 stakingBefore = token.balanceOf(address(staking));
        uint256 polBefore = token.balanceOf(address(pol));

        vm.startPrank(sniper);
        token.approve(pool, 1_000 ether);
        MockVolatilePool(payable(pool)).sell(sniper, 1_000 ether, payable(sniper));
        vm.stopPrank();

        assertEq(controller.totalPenaltiesCollected(), 250 ether);
        assertEq(token.balanceOf(address(staking)), stakingBefore + 175 ether);
        assertEq(token.balanceOf(address(pol)), polBefore + 75 ether);
        assertEq(token.balanceOf(sniper), 0);
    }

    function test_ExemptLockerCanSeedWithoutPenalty() public {
        TruceToken token = new TruceToken();
        FounderTimeLock founderLock = new FounderTimeLock(address(token), FOUNDER);
        ConvictionStaking staking = new ConvictionStaking(address(token));
        ProtocolOwnedLiquidity pol = new ProtocolOwnedLiquidity(address(token));
        AntiPvPController controller =
            new AntiPvPController(address(token), address(staking), address(pol), address(this));
        staking.bindNotifier(address(controller));

        MockDexAdapter truceAdapter = new MockDexAdapter();
        LaunchLpLocker truceLocker = new LaunchLpLocker(address(truceAdapter));
        truceAdapter.bindLocker(address(truceLocker));

        token.distribute(address(0xC0), address(0x11), address(founderLock), address(staking), address(0x66));
        token.bindController(address(controller));
        token.sealProtocol();

        controller.setExempt(address(0x11), true);
        controller.setExempt(address(truceLocker), true);
        controller.setExempt(address(truceAdapter), true);

        vm.prank(address(0x11));
        token.transfer(address(truceLocker), 500_000 ether);
        vm.deal(address(truceLocker), 5 ether);
        controller.openTrading();

        uint256 penaltiesBefore = controller.totalPenaltiesCollected();
        truceLocker.graduate(address(token));
        assertEq(controller.totalPenaltiesCollected(), penaltiesBefore);
        assertGt(truceLocker.lockedLp(address(token)), 0);
    }
}
