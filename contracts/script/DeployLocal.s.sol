// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Deploy} from "./Deploy.s.sol";

/// @notice Local devnet deploy. Start anvil with chain id 77701, then:
///         forge script script/DeployLocal.s.sol --rpc-url truce_devnet --broadcast
contract DeployLocal is Deploy {}
