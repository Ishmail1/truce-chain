// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Deploy} from "./Deploy.s.sol";

/// @notice Base Sepolia (chain id 84532) deploy.
///         PRIVATE_KEY is read from the environment and is never stored in the repository.
///         Aerodrome classic is not deployed on Base Sepolia, so this script uses MockDexAdapter
///         through Deploy.run() when chain id is not 8453.
///
///         forge script script/DeployTestnet.s.sol --rpc-url https://sepolia.base.org --broadcast
contract DeployTestnet is Deploy {
    error WrongChain(uint256 chainId);

    function run() public override {
        if (block.chainid != 84532) revert WrongChain(block.chainid);
        super.run();
    }
}
