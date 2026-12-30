// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {TruceToken} from "../src/TruceToken.sol";
import {AntiPvPController} from "../src/AntiPvPController.sol";
import {FounderTimeLock} from "../src/FounderTimeLock.sol";
import {ConvictionStaking} from "../src/ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "../src/ProtocolOwnedLiquidity.sol";
import {ProtocolTreasury} from "../src/ProtocolTreasury.sol";
import {FairLaunchAuction, FairLaunchFactory} from "../src/FairLaunchAuction.sol";
import {LaunchLpLocker} from "../src/LaunchLpLocker.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";
import {MockAmmPool} from "../src/mocks/MockAmmPool.sol";
import {MockDexAdapter, MockVolatilePool} from "../src/mocks/MockDexAdapter.sol";

contract TruceProtocolTest is Test {
    address constant FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;

    TruceToken token;
    FounderTimeLock founderLock;
    ConvictionStaking staking;
    ProtocolOwnedLiquidity pol;
    ProtocolTreasury treasury;
    AntiPvPController controller;
    LaunchLpLocker lpLocker;
    MockDexAdapter dexAdapter;
    FairLaunchFactory factory;
    MockAmmPool pool;

    address community = address(0xC0);
    address liquidity = address(0x11);
    address publicGoods = address(0x66);
    address alice = address(0xA11CE);
    address bob = address(0xB0B);
    address sniper = address(0x51);

    receive() external payable {}

    function setUp() public {
        vm.warp(1_800_000_000);

        token = new TruceToken();
        founderLock = new FounderTimeLock(address(token), FOUNDER);
        staking = new ConvictionStaking(address(token));
        pol = new ProtocolOwnedLiquidity(address(token));
        treasury = new ProtocolTreasury(FOUNDER);
        controller = new AntiPvPController(address(token), address(staking), address(pol), address(this));
        staking.bindNotifier(address(controller));
        dexAdapter = new MockDexAdapter();
        lpLocker = new LaunchLpLocker(address(dexAdapter));
        dexAdapter.bindLocker(address(lpLocker));
        factory = new FairLaunchFactory(address(treasury), address(lpLocker), address(0));
        pool = new MockAmmPool(address(token));

        token.distribute(community, liquidity, address(founderLock), address(staking), publicGoods);
        token.bindController(address(controller));
        token.setProtocol(address(staking), true);
        token.setProtocol(address(founderLock), true);
        token.sealProtocol();

        controller.setExempt(community, true);
        controller.setExempt(liquidity, true);
        controller.setExempt(publicGoods, true);
        controller.setExempt(address(founderLock), true);
        controller.setAmm(address(pool), true);

        vm.prank(liquidity);
        token.transfer(address(pool), 20_000_000 ether);

        controller.setExempt(liquidity, false);
        controller.openTrading();
        controller.seal();
    }

    function _buy(address who, uint256 amount) internal {
        pool.buy(who, amount);
    }

    function _sell(address who, uint256 amount) internal {
        vm.startPrank(who);
        token.approve(address(pool), amount);
        pool.sell(who, amount);
        vm.stopPrank();
    }

    // ---------------------------------------------------------------- token

    function test_TokenMetadataAndFixedSupply() public view {
        assertEq(token.name(), "Truce");
        assertEq(token.symbol(), "TRUCE");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), 1_000_000_000 ether);
        assertEq(token.MAX_SUPPLY(), 1_000_000_000 ether);
        assertEq(token.balanceOf(address(this)), 0);
        assertTrue(token.distributed());
        assertTrue(token.protocolSealed());
    }

    function test_GenesisAllocations() public view {
        assertEq(token.balanceOf(community), 450_000_000 ether);
        assertEq(token.balanceOf(liquidity), 180_000_000 ether);
        assertEq(token.balanceOf(address(pool)), 20_000_000 ether);
        assertEq(token.balanceOf(address(founderLock)), 150_000_000 ether);
        assertEq(token.balanceOf(address(staking)), 100_000_000 ether);
        assertEq(token.balanceOf(publicGoods), 100_000_000 ether);
    }

    function test_NoMintSelector() public {
        (bool ok,) = address(token).call(abi.encodeWithSignature("mint(address,uint256)", alice, 1 ether));
        assertFalse(ok);
        (bool okOwner,) = address(token).call(abi.encodeWithSignature("owner()"));
        assertFalse(okOwner);
    }

    function test_DistributeIsOneShot() public {
        vm.expectRevert(TruceToken.AlreadyDistributed.selector);
        token.distribute(community, liquidity, address(founderLock), address(staking), publicGoods);
    }

    function test_WeightedAcquisitionTimestamp() public {
        vm.warp(block.timestamp + 2 hours);
        _buy(alice, 100 ether);
        uint256 first = token.weightedAcquisitionTime(alice);
        assertEq(first, block.timestamp);

        vm.warp(block.timestamp + 2 hours);
        _buy(alice, 100 ether);
        uint256 weighted = token.weightedAcquisitionTime(alice);
        assertEq(weighted, (first + block.timestamp) / 2);
        assertEq(token.holdDuration(alice), block.timestamp - weighted);
    }

    function test_SenderTimestampUnchangedOnPartialSend() public {
        _buy(alice, 1_000 ether);
        uint256 acquired = token.weightedAcquisitionTime(alice);
        vm.warp(block.timestamp + 3 hours);
        vm.prank(alice);
        token.transfer(bob, 400 ether);
        assertEq(token.weightedAcquisitionTime(alice), acquired);
        assertEq(token.balanceOf(alice), 600 ether);
    }

    // ---------------------------------------------------------------- anti pvp

    function test_FeeTiers() public view {
        assertEq(controller.feeBpsForDuration(0), 2_500);
        assertEq(controller.feeBpsForDuration(1 days - 1), 2_500);
        assertEq(controller.feeBpsForDuration(1 days), 1_500);
        assertEq(controller.feeBpsForDuration(7 days - 1), 1_500);
        assertEq(controller.feeBpsForDuration(7 days), 500);
        assertEq(controller.feeBpsForDuration(30 days - 1), 500);
        assertEq(controller.feeBpsForDuration(30 days), 0);
    }

    function test_EarlyDumpPays25PercentAndRoutesAwayFromTreasury() public {
        _buy(sniper, 1_000 ether);
        vm.warp(block.timestamp + 12 hours);

        uint256 treasuryTokensBefore = token.balanceOf(address(treasury));
        uint256 treasuryNativeBefore = address(treasury).balance;
        uint256 stakingBefore = token.balanceOf(address(staking));
        uint256 polBefore = token.balanceOf(address(pol));

        _sell(sniper, 1_000 ether);

        uint256 fee = 250 ether;
        assertEq(token.balanceOf(sniper), 0);
        assertEq(token.balanceOf(address(pool)), 20_000_000 ether - 1_000 ether + 750 ether);
        assertEq(token.balanceOf(address(staking)), stakingBefore + 175 ether);
        assertEq(token.balanceOf(address(pol)), polBefore + 75 ether);
        assertEq(token.balanceOf(address(treasury)), treasuryTokensBefore);
        assertEq(address(treasury).balance, treasuryNativeBefore);
        assertEq(controller.totalPenaltiesCollected(), fee);
        assertEq(controller.totalRoutedToStaking(), 175 ether);
        assertEq(controller.totalRoutedToLiquidity(), 75 ether);
        assertEq(controller.STAKING_SHARE_BPS() + controller.LIQUIDITY_SHARE_BPS(), 10_000);
    }

    function test_FeeDecaysWithHoldTime() public {
        _buy(alice, 1_000 ether);
        vm.warp(block.timestamp + 2 days);
        _sell(alice, 1_000 ether);
        // 15% of 1000 = 150; pool receives 850
        assertEq(token.balanceOf(address(pool)), 20_000_000 ether - 1_000 ether + 850 ether);

        _buy(bob, 1_000 ether);
        vm.warp(block.timestamp + 8 days);
        uint256 poolBefore = token.balanceOf(address(pool));
        _sell(bob, 1_000 ether);
        assertEq(token.balanceOf(address(pool)), poolBefore + 950 ether);
    }

    function test_ThirtyDayHolderPaysZero() public {
        _buy(alice, 1_000 ether);
        vm.warp(block.timestamp + 30 days);
        uint256 stakingBefore = token.balanceOf(address(staking));
        uint256 polBefore = token.balanceOf(address(pol));
        _sell(alice, 1_000 ether);
        assertEq(token.balanceOf(address(pool)), 20_000_000 ether);
        assertEq(token.balanceOf(address(staking)), stakingBefore);
        assertEq(token.balanceOf(address(pol)), polBefore);
        assertEq(controller.totalPenaltiesCollected(), 0);
    }

    function test_WalletTransferIsNotTaxed() public {
        _buy(alice, 1_000 ether);
        vm.prank(alice);
        token.transfer(bob, 1_000 ether);
        assertEq(token.balanceOf(bob), 1_000 ether);
        assertEq(controller.totalPenaltiesCollected(), 0);
    }

    function test_LaunchCaps() public {
        uint256 maxTx = controller.LAUNCH_MAX_TX();
        vm.expectRevert(AntiPvPController.LaunchTxCap.selector);
        pool.buy(sniper, maxTx + 1);

        pool.buy(sniper, maxTx);
        pool.buy(sniper, maxTx);
        vm.expectRevert(AntiPvPController.LaunchWalletCap.selector);
        pool.buy(sniper, 1);
    }

    function test_LaunchCapsLiftAfterWindow() public {
        vm.warp(block.timestamp + controller.LAUNCH_WINDOW());
        pool.buy(sniper, controller.LAUNCH_MAX_TX() + 1 ether);
        assertEq(token.balanceOf(sniper), controller.LAUNCH_MAX_TX() + 1 ether);
    }

    function test_ConfigurationIsSealed() public {
        vm.expectRevert(AntiPvPController.AlreadySealed.selector);
        controller.setAmm(address(0x1234), true);
        vm.expectRevert(AntiPvPController.AlreadySealed.selector);
        controller.setExempt(address(treasury), true);
    }

    function test_TreasuryCannotBeWiredIntoPenaltyPath() public view {
        assertFalse(controller.isExempt(address(treasury)));
        assertEq(controller.totalRoutedToStaking() + controller.totalRoutedToLiquidity(), controller.totalPenaltiesCollected());
    }

    // ---------------------------------------------------------------- founder lock

    function test_FounderVaultLockedToFounder() public view {
        assertEq(founderLock.beneficiary(), FOUNDER);
        assertEq(founderLock.ALLOCATION(), 150_000_000 ether);
        assertEq(token.balanceOf(address(founderLock)), 150_000_000 ether);
        assertEq(founderLock.vestedAmount(), 0);
        assertEq(founderLock.releasable(), 0);
        assertEq(founderLock.timeUntilCliff(), 180 days);
    }

    function test_FounderCliffBlocksRelease() public {
        vm.warp(block.timestamp + 180 days - 1);
        vm.expectRevert(FounderTimeLock.NothingToRelease.selector);
        founderLock.release();
        assertEq(token.balanceOf(FOUNDER), 0);
    }

    function test_FounderLinearVestAfterCliff() public {
        vm.warp(founderLock.cliffEnd());
        assertEq(founderLock.vestedAmount(), 0);
        assertEq(founderLock.timeUntilCliff(), 0);

        vm.warp(founderLock.cliffEnd() + 365 days);
        uint256 expected = (150_000_000 ether * 365 days) / 730 days;
        assertEq(founderLock.vestedAmount(), expected);

        founderLock.release();
        assertEq(token.balanceOf(FOUNDER), expected);
        assertEq(founderLock.released(), expected);

        vm.warp(founderLock.vestingEnd());
        assertEq(founderLock.vestedAmount(), 150_000_000 ether);
        founderLock.release();
        assertEq(token.balanceOf(FOUNDER), 150_000_000 ether);
        assertEq(token.balanceOf(address(founderLock)), 0);
    }

    function test_FounderLockHasNoAdminOverride() public {
        (bool ok,) = address(founderLock).call(abi.encodeWithSignature("emergencyWithdraw()"));
        assertFalse(ok);
        (bool ok2,) = address(founderLock).call(abi.encodeWithSignature("setBeneficiary(address)", alice));
        assertFalse(ok2);
        (bool ok3,) = address(founderLock).call(abi.encodeWithSignature("owner()"));
        assertFalse(ok3);
    }

    function test_FounderBeneficiaryIsFixedAtConstruction() public {
        TruceToken fresh = new TruceToken();
        vm.expectRevert(FounderTimeLock.ZeroAddress.selector);
        new FounderTimeLock(address(fresh), address(0));

        FounderTimeLock custom = new FounderTimeLock(address(fresh), alice);
        assertEq(custom.beneficiary(), alice);
        assertEq(custom.BENEFICIARY(), alice);

        fresh.transfer(address(custom), 150_000_000 ether);
        vm.warp(custom.cliffEnd() + 365 days);
        custom.release();
        uint256 expected = (150_000_000 ether * 365 days) / 730 days;
        assertEq(fresh.balanceOf(alice), expected);
        assertEq(fresh.balanceOf(FOUNDER), 0);
        assertEq(fresh.balanceOf(bob), 0);
    }

    // ---------------------------------------------------------------- staking

    function test_StakingEarnsPenaltyShareAndConvictionGrows() public {
        _buy(alice, 1_000_000 ether);
        vm.startPrank(alice);
        token.approve(address(staking), 1_000_000 ether);
        staking.stake(1_000_000 ether);
        vm.stopPrank();

        assertEq(staking.convictionMultiplier(alice), 1e18);
        vm.warp(block.timestamp + 90 days);
        staking.refresh(alice);
        assertEq(staking.convictionMultiplier(alice), 2e18);

        // Fresh sniper dump funds the matured staker.
        _buy(sniper, 1_000 ether);
        vm.warp(block.timestamp + 1 hours);
        _sell(sniper, 1_000 ether);

        uint256 pending = staking.pendingRewards(alice);
        assertEq(pending, 175 ether);

        uint256 before = token.balanceOf(alice);
        vm.prank(alice);
        staking.claim();
        assertEq(token.balanceOf(alice), before + 175 ether);
    }

    function test_UnstakeReturnsPrincipal() public {
        _buy(alice, 500 ether);
        vm.startPrank(alice);
        token.approve(address(staking), 500 ether);
        staking.stake(500 ether);
        staking.unstake(200 ether);
        vm.stopPrank();
        assertEq(token.balanceOf(alice), 200 ether);
        assertEq(staking.totalStaked(), 300 ether);
    }

    // ---------------------------------------------------------------- fair launch fee

    function _fundedAuction(uint256 feeBps) internal returns (FairLaunchAuction auction, MockERC20 sale) {
        sale = new MockERC20("Launch", "LNCH", 1_000_000 ether, address(this));
        auction = new FairLaunchAuction(
            address(sale),
            address(treasury),
            address(this),
            address(lpLocker),
            feeBps,
            500_000 ether,
            300_000 ether,
            200_000 ether,
            block.timestamp,
            block.timestamp + 1 days
        );
        sale.approve(address(auction), 1_000_000 ether);
        auction.fund();
    }

    function test_LaunchFeeExactSplitAt150Bps() public {
        (FairLaunchAuction auction,) = _fundedAuction(150);

        vm.deal(alice, 4 ether);
        vm.deal(bob, 6 ether);
        vm.prank(alice);
        auction.deposit{value: 4 ether}();
        vm.prank(bob);
        auction.deposit{value: 6 ether}();

        vm.warp(block.timestamp + 1 days);

        uint256 treasuryBefore = address(treasury).balance;
        auction.settle();

        uint256 fee = (10 ether * 150) / 10_000;
        uint256 net = 10 ether - fee;
        uint256 lpQuote = (net * 7_000) / 10_000;
        uint256 creatorNet = net - lpQuote;

        assertEq(fee, 0.15 ether);
        assertEq(auction.protocolFeePaid(), fee);
        assertEq(address(treasury).balance, treasuryBefore + fee);
        assertEq(auction.lpQuoteLocked(), lpQuote);
        assertEq(auction.creatorProceeds(), creatorNet);
        assertEq(address(auction).balance, creatorNet);
        (,,,,,,, bool graduated) = lpLocker.graduations(address(auction.saleToken()));
        assertTrue(graduated);
        assertGt(lpLocker.lockedLp(address(auction.saleToken())), 0);
        assertEq(address(lpLocker).balance, 0);
        assertEq(fee + lpQuote + creatorNet, 10 ether);
        assertEq(treasury.totalNativeReceived(), fee);
    }

    function test_UniformClearingPrice() public {
        (FairLaunchAuction auction, MockERC20 sale) = _fundedAuction(150);

        vm.deal(alice, 4 ether);
        vm.deal(bob, 6 ether);
        vm.prank(alice);
        auction.deposit{value: 4 ether}();
        vm.prank(bob);
        auction.deposit{value: 6 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        uint256 price = auction.clearingPriceWad();
        assertEq(price, (10 ether * 1e18) / 500_000 ether);

        vm.prank(alice);
        auction.claim();
        vm.prank(bob);
        auction.claim();

        assertEq(sale.balanceOf(alice), 200_000 ether);
        assertEq(sale.balanceOf(bob), 300_000 ether);
        // Same price: tokens per ETH match.
        assertEq(sale.balanceOf(alice) / 4, sale.balanceOf(bob) / 6);
        address poolAddr = dexAdapter.poolFor(address(sale));
        assertTrue(poolAddr != address(0));
        assertEq(sale.balanceOf(poolAddr), 300_000 ether);
        assertEq(sale.balanceOf(address(lpLocker)), 0);
        assertGt(lpLocker.lockedLp(address(sale)), 0);
    }

    function test_FeeCapIsImmutableAndEnforced() public {
        vm.expectRevert(FairLaunchAuction.FeeAboveCap.selector);
        new FairLaunchAuction(
            address(token),
            address(treasury),
            address(this),
            address(lpLocker),
            201,
            1 ether,
            1 ether,
            1 ether,
            block.timestamp,
            block.timestamp + 1 days
        );

        (FairLaunchAuction capped,) = _fundedAuction(200);
        assertEq(capped.protocolFeeBps(), 200);
        assertEq(capped.MAX_PROTOCOL_FEE_BPS(), 200);

        (bool ok,) = address(capped).call(abi.encodeWithSignature("setProtocolFeeBps(uint256)", 500));
        assertFalse(ok);
        (bool ok2,) = address(factory).call(abi.encodeWithSignature("setDefaultFee(uint256)", 500));
        assertFalse(ok2);

        assertEq(factory.DEFAULT_PROTOCOL_FEE_BPS(), 150);
        assertLe(factory.DEFAULT_PROTOCOL_FEE_BPS(), factory.MAX_PROTOCOL_FEE_BPS());
    }

    function test_FactoryUsesDefault150Bps() public {
        MockERC20 sale = new MockERC20("Launch", "LNCH", 1_000 ether, alice);
        vm.prank(alice);
        address created = factory.createAuction(
            address(sale), 500 ether, 300 ether, 200 ether, block.timestamp, block.timestamp + 1 days
        );
        FairLaunchAuction auction = FairLaunchAuction(payable(created));
        assertEq(auction.protocolFeeBps(), 150);
        assertEq(address(auction.treasury()), address(treasury));
        assertEq(treasury.controller(), FOUNDER);
    }

    function test_CreatorVestingIsMandatoryAndDelayed() public {
        (FairLaunchAuction auction, MockERC20 sale) = _fundedAuction(150);
        vm.deal(alice, 1 ether);
        vm.prank(alice);
        auction.deposit{value: 1 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        vm.expectRevert(FairLaunchAuction.CliffActive.selector);
        auction.releaseCreatorTokens();

        vm.warp(block.timestamp + 30 days + 90 days);
        auction.releaseCreatorTokens();
        assertEq(sale.balanceOf(address(this)), 100_000 ether);

        uint256 vestedProceeds = auction.vestedCreatorProceeds();
        assertGt(vestedProceeds, 0);
        auction.releaseCreatorProceeds();
        assertEq(auction.creatorProceedsReleased(), vestedProceeds);
    }

    function test_PvpPenaltiesNeverEnterLaunchTreasury() public {
        uint256 nativeBefore = address(treasury).balance;
        uint256 tokensBefore = token.balanceOf(address(treasury));

        _buy(sniper, 2_000 ether);
        _sell(sniper, 2_000 ether);

        assertGt(controller.totalPenaltiesCollected(), 0);
        assertEq(address(treasury).balance, nativeBefore);
        assertEq(token.balanceOf(address(treasury)), tokensBefore);
        assertEq(
            controller.totalRoutedToStaking() + controller.totalRoutedToLiquidity(),
            controller.totalPenaltiesCollected()
        );
    }

    function test_TreasuryWithdrawOnlyController() public {
        (FairLaunchAuction auction,) = _fundedAuction(150);
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        auction.deposit{value: 10 ether}();
        vm.warp(block.timestamp + 1 days);
        auction.settle();

        vm.prank(alice);
        vm.expectRevert(ProtocolTreasury.NotController.selector);
        treasury.withdrawNative(payable(alice), 0.15 ether);

        uint256 founderBefore = FOUNDER.balance;
        vm.prank(FOUNDER);
        treasury.withdrawNative(payable(FOUNDER), 0.15 ether);
        assertEq(FOUNDER.balance, founderBefore + 0.15 ether);
    }
}
