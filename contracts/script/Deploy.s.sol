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

/// @notice Shared deployment used by local devnet and public EVM testnets.
contract Deploy is Script {
    address public constant FOUNDER = 0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6;

    function run() external {
        uint256 deployerKey = vm.envOr("PRIVATE_KEY", uint256(0));
        address community = vm.envOr("COMMUNITY_POOL", FOUNDER);
        address liquidity = vm.envOr("LIQUIDITY_VAULT", FOUNDER);
        address publicGoods = vm.envOr("PUBLIC_GOODS", FOUNDER);

        if (deployerKey == 0) {
            vm.startBroadcast();
        } else {
            vm.startBroadcast(deployerKey);
        }

        TruceToken token = new TruceToken();
        FounderTimeLock founderLock = new FounderTimeLock(address(token));
        ConvictionStaking staking = new ConvictionStaking(address(token));
        ProtocolOwnedLiquidity pol = new ProtocolOwnedLiquidity(address(token));
        ProtocolTreasury treasury = new ProtocolTreasury(FOUNDER);
        AntiPvPController controller =
            new AntiPvPController(address(token), address(staking), address(pol), msg.sender);
        staking.bindNotifier(address(controller));
        LaunchLpLocker lpLocker = new LaunchLpLocker();
        QuantumGuard quantumGuard = new QuantumGuard();
        // The broadcasting deployer is the initial attestor so the script can bind the factory.
        // Production operators can deploy a fresh registry with the founder wallet as attestor.
        AISentinelRegistry sentinel = new AISentinelRegistry(msg.sender);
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

        console2.log("chainId", block.chainid);
        console2.log("TruceToken", address(token));
        console2.log("FounderTimeLock", address(founderLock));
        console2.log("ConvictionStaking", address(staking));
        console2.log("ProtocolOwnedLiquidity", address(pol));
        console2.log("ProtocolTreasury", address(treasury));
        console2.log("AntiPvPController", address(controller));
        console2.log("LaunchLpLocker", address(lpLocker));
        console2.log("FairLaunchFactory", address(factory));
        console2.log("QuantumGuard", address(quantumGuard));
        console2.log("AISentinelRegistry", address(sentinel));
        console2.log("Founder", FOUNDER);
        console2.log("Launch fee bps", factory.DEFAULT_PROTOCOL_FEE_BPS());

        vm.stopBroadcast();
    }
}
