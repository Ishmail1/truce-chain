// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {QuantumGuard} from "../src/QuantumGuard.sol";
import {AISentinelRegistry} from "../src/AISentinelRegistry.sol";
import {FounderTimeLock} from "../src/FounderTimeLock.sol";
import {TruceToken} from "../src/TruceToken.sol";
import {FairLaunchFactory, FairLaunchAuction} from "../src/FairLaunchAuction.sol";
import {ProtocolTreasury} from "../src/ProtocolTreasury.sol";
import {LaunchLpLocker} from "../src/LaunchLpLocker.sol";
import {MockDexAdapter} from "../src/mocks/MockDexAdapter.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";
import {AntiPvPController} from "../src/AntiPvPController.sol";
import {ConvictionStaking} from "../src/ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "../src/ProtocolOwnedLiquidity.sol";
import {MockAmmPool} from "../src/mocks/MockAmmPool.sol";

contract QuantumAndSentinelTest is Test {
    address constant FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;

    QuantumGuard guard;
    AISentinelRegistry sentinel;

    function setUp() public {
        vm.warp(1_800_000_000);
        guard = new QuantumGuard();
        sentinel = new AISentinelRegistry(address(this));
    }

    function _secrets(bytes32 seed) internal pure returns (bytes32[67] memory sk) {
        for (uint256 i = 0; i < 67; i++) {
            sk[i] = keccak256(abi.encode(seed, i));
        }
    }

    function _publicKey(bytes32[67] memory sk) internal view returns (bytes32[67] memory pk) {
        for (uint256 i = 0; i < 67; i++) {
            pk[i] = guard.hashChain(sk[i], 15);
        }
    }

    function _sign(bytes32[67] memory sk, bytes32 digest) internal view returns (bytes32[67] memory sig) {
        uint8[67] memory digits = guard.messageDigits(digest);
        for (uint256 i = 0; i < 67; i++) {
            sig[i] = guard.hashChain(sk[i], digits[i]);
        }
    }

    function test_WinternitzCommitRevealAuthorizesOnce() public {
        bytes32[67] memory sk = _secrets(bytes32(uint256(7)));
        bytes32[67] memory pk = _publicKey(sk);
        bytes32 commitment = guard.hashPublicKey(pk);

        vm.prank(FOUNDER);
        guard.commit(commitment);

        bytes32 action = keccak256("recover");
        bytes32 digest = keccak256(abi.encode(FOUNDER, uint256(0), action));
        bytes32[67] memory sig = _sign(sk, digest);

        assertTrue(guard.verify(pk, sig, digest));
        guard.authorize(FOUNDER, pk, sig, action);
        assertEq(guard.nonceOf(FOUNDER), 1);
        assertEq(guard.commitmentOf(FOUNDER), bytes32(0));

        vm.expectRevert(QuantumGuard.NoCommitment.selector);
        guard.authorize(FOUNDER, pk, sig, action);
    }

    function test_WinternitzRejectsTamperedSignature() public {
        bytes32[67] memory sk = _secrets(bytes32(uint256(9)));
        bytes32[67] memory pk = _publicKey(sk);
        bytes32 commitment = guard.hashPublicKey(pk);
        vm.prank(FOUNDER);
        guard.commit(commitment);

        bytes32 action = keccak256("recover");
        bytes32 digest = keccak256(abi.encode(FOUNDER, uint256(0), action));
        bytes32[67] memory sig = _sign(sk, digest);
        sig[0] = keccak256("tampered");

        vm.expectRevert(QuantumGuard.BadSignature.selector);
        guard.authorize(FOUNDER, pk, sig, action);
    }

    function test_FounderLockBindsGuardAndReleasesOnlyToBeneficiary() public {
        TruceToken token = new TruceToken();
        FounderTimeLock lock = new FounderTimeLock(address(token), FOUNDER);
        token.transfer(address(lock), 150_000_000 ether);

        vm.prank(address(0xBEEF));
        vm.expectRevert(FounderTimeLock.NotBeneficiary.selector);
        lock.bindQuantumGuard(address(guard));

        vm.prank(FOUNDER);
        lock.bindQuantumGuard(address(guard));

        bytes32[67] memory sk = _secrets(bytes32(uint256(11)));
        bytes32[67] memory pk = _publicKey(sk);
        bytes32 commitment = guard.hashPublicKey(pk);
        vm.prank(FOUNDER);
        guard.commit(commitment);

        bytes32 action = keccak256(abi.encode(address(lock), FOUNDER, uint256(0), bytes32("release")));
        bytes32 digest = keccak256(abi.encode(FOUNDER, uint256(0), action));
        bytes32[67] memory sig = _sign(sk, digest);

        vm.expectRevert(FounderTimeLock.NothingToRelease.selector);
        lock.releaseWithQuantumGuard(pk, sig);

        vm.warp(lock.cliffEnd() + 365 days);
        // Commitment was not consumed by the failed pre-cliff release.
        lock.releaseWithQuantumGuard(pk, sig);

        uint256 expected = (150_000_000 ether * 365 days) / 730 days;
        assertEq(token.balanceOf(FOUNDER), expected);
        assertEq(token.balanceOf(address(0xBEEF)), 0);
        assertEq(lock.quantumNonce(), 1);
    }

    function test_AuditIsImmutableAndGatesLaunch() public {
        MockERC20 sale = new MockERC20("Launch", "LNCH", 1_000 ether, address(this));
        ProtocolTreasury treasury = new ProtocolTreasury(FOUNDER);
        LaunchLpLocker locker = _locker();
        FairLaunchFactory factory = new FairLaunchFactory(address(treasury), address(locker), address(sentinel));
        sentinel.bindFactory(address(factory));

        vm.expectRevert(AISentinelRegistry.LaunchBlocked.selector);
        factory.createAuction(address(sale), 500 ether, 300 ether, 200 ether, block.timestamp, block.timestamp + 1 days);

        sentinel.recordAudit(address(sale), keccak256("code"), keccak256("audit"), 41, false, false, false);
        (, , uint8 recordedScore, , , , , bool recorded) = sentinel.audits(address(sale));
        assertEq(recordedScore, 41);
        assertTrue(recorded);
        assertFalse(sentinel.launchAllowed(address(sale)));

        vm.expectRevert(AISentinelRegistry.AlreadyAudited.selector);
        sentinel.recordAudit(address(sale), keccak256("code"), keccak256("audit2"), 10, false, false, false);

        MockERC20 clean = new MockERC20("Clean", "CLN", 1_000 ether, address(this));
        sentinel.recordAudit(address(clean), keccak256("clean-code"), keccak256("clean-audit"), 12, false, false, false);
        assertTrue(sentinel.launchAllowed(address(clean)));

        address auction = factory.createAuction(
            address(clean), 500 ether, 300 ether, 200 ether, block.timestamp, block.timestamp + 1 days
        );
        assertEq(FairLaunchAuction(payable(auction)).protocolFeeBps(), 150);
        assertTrue(sentinel.registeredAuction(auction));
    }

    function test_HoneypotAuditBlocksLaunch() public {
        MockERC20 sale = new MockERC20("Pot", "POT", 1_000 ether, address(this));
        sentinel.recordAudit(address(sale), keccak256("code"), keccak256("audit"), 5, true, false, false);
        assertFalse(sentinel.launchAllowed(address(sale)));
    }

    function test_RiskScoreAbove100Reverts() public {
        vm.expectRevert(AISentinelRegistry.RiskOutOfRange.selector);
        sentinel.recordAudit(address(0x1234), keccak256("code"), keccak256("audit"), 101, false, false, false);
    }

    function test_ClusterDepositCapAndFeeBoost() public {
        address alice = address(0xA11CE);
        address bob = address(0xB0B);
        address[] memory members = new address[](2);
        members[0] = alice;
        members[1] = bob;
        sentinel.flagCluster(keccak256("cluster-1"), members, keccak256("evidence"));

        assertTrue(sentinel.isFlagged(alice));
        assertEq(sentinel.boostedFeeBps(alice, 500), 1_500);
        assertEq(sentinel.boostedFeeBps(alice, 2_500), 2_500);
        assertEq(sentinel.boostedFeeBps(alice, 0), 0);
        assertEq(sentinel.boostedFeeBps(address(0xCAFE), 500), 500);

        MockERC20 sale = new MockERC20("Launch", "LNCH", 1_000 ether, address(this));
        FairLaunchAuction auction = new FairLaunchAuction(
            address(sale),
            address(new ProtocolTreasury(FOUNDER)),
            address(this),
            address(_locker()),
            150,
            500 ether,
            300 ether,
            200 ether,
            block.timestamp,
            block.timestamp + 1 days
        );
        sale.approve(address(auction), 1_000 ether);
        auction.fund();
        auction.bindSentinel(address(sentinel));

        // Direct auctions are not registered, so a cluster deposit cannot be grief-counted
        // until the factory registers the auction. Register through a factory binding.
        ProtocolTreasury treasury = new ProtocolTreasury(FOUNDER);
        LaunchLpLocker locker = _locker();
        FairLaunchFactory factory = new FairLaunchFactory(address(treasury), address(locker), address(sentinel));
        sentinel.bindFactory(address(factory));
        sentinel.recordAudit(address(sale), keccak256("code"), keccak256("audit"), 8, false, false, false);

        vm.prank(alice);
        address created = factory.createAuction(
            address(sale), 100 ether, 50 ether, 25 ether, block.timestamp, block.timestamp + 1 days
        );
        FairLaunchAuction live = FairLaunchAuction(payable(created));
        sale.mint(alice, 175 ether);
        vm.startPrank(alice);
        sale.approve(created, 175 ether);
        live.fund();
        vm.stopPrank();

        vm.deal(alice, 2 ether);
        vm.deal(bob, 1 ether);
        vm.prank(alice);
        live.deposit{value: 1.5 ether}();
        vm.prank(bob);
        vm.expectRevert(AISentinelRegistry.ClusterCap.selector);
        live.deposit{value: 0.6 ether}();

        assertEq(sentinel.clusterDeposited(keccak256("cluster-1")), 1.5 ether);
    }

    function test_LaunchWindowGuardRespectsHardCaps() public {
        sentinel.proposeLaunchWindow(45 minutes);
        assertEq(sentinel.launchWindow(), 45 minutes);

        vm.expectRevert(AISentinelRegistry.WindowOutOfRange.selector);
        sentinel.proposeLaunchWindow(10 minutes);
        vm.expectRevert(AISentinelRegistry.WindowOutOfRange.selector);
        sentinel.proposeLaunchWindow(3 hours);

        vm.prank(address(0xBAD));
        vm.expectRevert(AISentinelRegistry.NotAttestor.selector);
        sentinel.proposeLaunchWindow(1 hours);
    }

    function test_SentinelCannotMoveFunds() public {
        vm.deal(address(sentinel), 1 ether);
        (bool ok,) = address(sentinel).call(abi.encodeWithSignature("withdraw(address,uint256)", address(this), 1 ether));
        assertFalse(ok);
        assertEq(address(sentinel).balance, 1 ether);
    }

    function test_FlaggedSellerPaysHigherPvpFeeWithinCap() public {
        TruceToken token = new TruceToken();
        FounderTimeLock founderLock = new FounderTimeLock(address(token), FOUNDER);
        ConvictionStaking staking = new ConvictionStaking(address(token));
        ProtocolOwnedLiquidity pol = new ProtocolOwnedLiquidity(address(token));
        AntiPvPController controller =
            new AntiPvPController(address(token), address(staking), address(pol), address(this));
        staking.bindNotifier(address(controller));
        MockAmmPool pool = new MockAmmPool(address(token));

        token.distribute(address(0xC0), address(0x11), address(founderLock), address(staking), address(0x66));
        token.bindController(address(controller));
        token.sealProtocol();

        controller.setExempt(address(0x11), true);
        controller.setAmm(address(pool), true);
        controller.setSentinel(address(sentinel));
        vm.prank(address(0x11));
        token.transfer(address(pool), 20_000_000 ether);
        controller.setExempt(address(0x11), false);
        controller.openTrading();
        controller.seal();

        address sniper = address(0x51);
        address[] memory members = new address[](1);
        members[0] = sniper;
        sentinel.flagCluster(keccak256("sniper-cluster"), members, keccak256("split"));

        pool.buy(sniper, 1_000 ether);
        vm.warp(block.timestamp + 8 days);
        // Base fee at 8 days is 5%. Cluster boost adds 10 points, to 15%.
        vm.startPrank(sniper);
        token.approve(address(pool), 1_000 ether);
        pool.sell(sniper, 1_000 ether);
        vm.stopPrank();

        assertEq(controller.totalPenaltiesCollected(), 150 ether);
        assertEq(controller.totalRoutedToStaking() + controller.totalRoutedToLiquidity(), 150 ether);
    }

    function _locker() internal returns (LaunchLpLocker locker) {
        MockDexAdapter adapter = new MockDexAdapter();
        locker = new LaunchLpLocker(address(adapter));
        adapter.bindLocker(address(locker));
    }
}
