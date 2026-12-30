// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {TruceToken} from "../src/TruceToken.sol";
import {AntiPvPController} from "../src/AntiPvPController.sol";
import {FounderTimeLock} from "../src/FounderTimeLock.sol";
import {ConvictionStaking} from "../src/ConvictionStaking.sol";
import {ProtocolOwnedLiquidity} from "../src/ProtocolOwnedLiquidity.sol";
import {ProtocolTreasury} from "../src/ProtocolTreasury.sol";
import {FairLaunchFactory} from "../src/FairLaunchAuction.sol";
import {LaunchLpLocker} from "../src/LaunchLpLocker.sol";
import {QuantumGuard} from "../src/QuantumGuard.sol";
import {AISentinelRegistry} from "../src/AISentinelRegistry.sol";
import {AerodromeClassicAdapter} from "../src/AerodromeClassicAdapter.sol";
import {MockDexAdapter} from "../src/mocks/MockDexAdapter.sol";

/// @notice Deploys the full Truce suite and wires one-shot permissions.
///         PRIVATE_KEY is read from the environment and is never stored in the repository.
///         FOUNDER_ADDRESS defaults to the official founder wallet.
///         RPC_URL is supplied to forge with --rpc-url. Base Sepolia is the default public target.
contract Deploy is Script {
    address public constant DEFAULT_FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;
    address public constant BASE_AERO_ROUTER = 0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43;
    address public constant BASE_AERO_FACTORY = 0x420DD381b31aEf6683db6B902084cB0FFECe40Da;
    address public constant BASE_WETH = 0x4200000000000000000000000000000000000006;

    error MissingPrivateKey();
    error ZeroFounder();

    function run() public virtual {
        uint256 deployerKey = vm.envOr("PRIVATE_KEY", uint256(0));
        if (deployerKey == 0) revert MissingPrivateKey();

        address founder = vm.envOr("FOUNDER_ADDRESS", DEFAULT_FOUNDER);
        if (founder == address(0)) revert ZeroFounder();

        address community = vm.envOr("COMMUNITY_POOL", founder);
        address liquidity = vm.envOr("LIQUIDITY_VAULT", founder);
        address publicGoods = vm.envOr("PUBLIC_GOODS", founder);

        vm.startBroadcast(deployerKey);
        address deployer = vm.addr(deployerKey);

        TruceToken token = new TruceToken();
        FounderTimeLock founderLock = new FounderTimeLock(address(token), founder);
        ConvictionStaking staking = new ConvictionStaking(address(token));
        ProtocolOwnedLiquidity pol = new ProtocolOwnedLiquidity(address(token));
        ProtocolTreasury treasury = new ProtocolTreasury(founder);
        AntiPvPController controller =
            new AntiPvPController(address(token), address(staking), address(pol), deployer);
        staking.bindNotifier(address(controller));

        address adapterAddr;
        address dexRouter;
        if (block.chainid == 8453) {
            AerodromeClassicAdapter aero =
                new AerodromeClassicAdapter(BASE_AERO_ROUTER, BASE_AERO_FACTORY, BASE_WETH);
            adapterAddr = address(aero);
            dexRouter = aero.router();
            LaunchLpLocker lpLocker = new LaunchLpLocker(adapterAddr);
            aero.bindLocker(address(lpLocker));
            _wireAndLog(
                deployer,
                founder,
                community,
                liquidity,
                publicGoods,
                token,
                founderLock,
                staking,
                pol,
                treasury,
                controller,
                lpLocker,
                adapterAddr,
                dexRouter
            );
        } else {
            MockDexAdapter mockDex = new MockDexAdapter();
            adapterAddr = address(mockDex);
            dexRouter = mockDex.router();
            LaunchLpLocker lpLocker = new LaunchLpLocker(adapterAddr);
            mockDex.bindLocker(address(lpLocker));
            _wireAndLog(
                deployer,
                founder,
                community,
                liquidity,
                publicGoods,
                token,
                founderLock,
                staking,
                pol,
                treasury,
                controller,
                lpLocker,
                adapterAddr,
                dexRouter
            );
        }

        vm.stopBroadcast();
    }

    function _wireAndLog(
        address deployer,
        address founder,
        address community,
        address liquidity,
        address publicGoods,
        TruceToken token,
        FounderTimeLock founderLock,
        ConvictionStaking staking,
        ProtocolOwnedLiquidity pol,
        ProtocolTreasury treasury,
        AntiPvPController controller,
        LaunchLpLocker lpLocker,
        address adapterAddr,
        address dexRouter
    ) internal {
        QuantumGuard quantumGuard = new QuantumGuard();
        AISentinelRegistry sentinel = new AISentinelRegistry(deployer);
        FairLaunchFactory factory = new FairLaunchFactory(address(treasury), address(lpLocker), address(sentinel));
        sentinel.bindFactory(address(factory));
        controller.setSentinel(address(sentinel));

        token.distribute(community, liquidity, address(founderLock), address(staking), publicGoods);
        token.bindController(address(controller));
        token.setProtocol(address(staking), true);
        token.setProtocol(address(founderLock), true);
        token.sealProtocol();

        controller.setExempt(community, true);
        controller.setExempt(liquidity, true);
        controller.setExempt(publicGoods, true);
        controller.setExempt(address(founderLock), true);
        controller.setExempt(address(factory), true);
        controller.setExempt(address(lpLocker), true);
        controller.setExempt(adapterAddr, true);
        controller.setExempt(dexRouter, true);

        console2.log("chainId", block.chainid);
        console2.log("TruceToken", address(token));
        console2.log("FounderTimeLock", address(founderLock));
        console2.log("ConvictionStaking", address(staking));
        console2.log("ProtocolOwnedLiquidity", address(pol));
        console2.log("ProtocolTreasury", address(treasury));
        console2.log("AntiPvPController", address(controller));
        console2.log("DexAdapter", adapterAddr);
        console2.log("DexRouter", dexRouter);
        console2.log("LaunchLpLocker", address(lpLocker));
        console2.log("FairLaunchFactory", address(factory));
        console2.log("QuantumGuard", address(quantumGuard));
        console2.log("AISentinelRegistry", address(sentinel));
        console2.log("Founder", founder);
        console2.log("Launch fee bps", factory.DEFAULT_PROTOCOL_FEE_BPS());
    }
}
