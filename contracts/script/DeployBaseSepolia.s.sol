// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Deploy} from "./Deploy.s.sol";

/// @notice Base Sepolia deploy.
///         BASE_SEPOLIA_RPC_URL and PRIVATE_KEY must be provided by the operator environment.
///         forge script script/DeployBaseSepolia.s.sol --rpc-url base_sepolia --broadcast
contract DeployBaseSepolia is Deploy {}
