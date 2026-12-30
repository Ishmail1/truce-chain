# Deploy Truce

`script/Deploy.s.sol` deploys the full suite in order and wires the one-shot permissions:

1. `TruceToken`
2. `FounderTimeLock` for `FOUNDER_ADDRESS`
3. `ConvictionStaking`
4. `ProtocolOwnedLiquidity`
5. `ProtocolTreasury` controlled by `FOUNDER_ADDRESS`
6. `AntiPvPController`
7. `LaunchLpLocker`, `QuantumGuard`, `AISentinelRegistry`, `FairLaunchFactory`
8. Token distribution, controller bind, protocol seal, and launch exemptions

The deployer private key is read from `PRIVATE_KEY`. Do not commit that value, and do not put it in a tracked file.

| Variable | Required | Default |
| --- | --- | --- |
| `RPC_URL` | yes | none |
| `PRIVATE_KEY` | yes | none |
| `FOUNDER_ADDRESS` | no | `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` |
| `COMMUNITY_POOL` | no | `FOUNDER_ADDRESS` |
| `LIQUIDITY_VAULT` | no | `FOUNDER_ADDRESS` |
| `PUBLIC_GOODS` | no | `FOUNDER_ADDRESS` |

## Base Sepolia

Base Sepolia is the default public testnet target. Use the public RPC or your own endpoint.

```bash
cd contracts
export RPC_URL="https://sepolia.base.org"
export PRIVATE_KEY="<deployer private key from your shell environment>"
export FOUNDER_ADDRESS="0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6"

forge script script/Deploy.s.sol --rpc-url "$RPC_URL" --broadcast
```

`DeployBaseSepolia.s.sol` runs the same script:

```bash
forge script script/DeployBaseSepolia.s.sol --rpc-url "$RPC_URL" --broadcast
```

## Local Anvil

```bash
anvil --chain-id 77701
```

In a second shell, from `contracts`:

```bash
export RPC_URL="http://127.0.0.1:8545"
export PRIVATE_KEY="<private key printed by your local Anvil>"
export FOUNDER_ADDRESS="0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6"

forge script script/Deploy.s.sol --rpc-url "$RPC_URL" --broadcast
```

`DeployLocal.s.sol` runs the same script:

```bash
forge script script/DeployLocal.s.sol --rpc-url "$RPC_URL" --broadcast
```

Trading stays closed until the configurator calls `openTrading()` and `seal()` on `AntiPvPController`. The deploy script leaves those calls for the operator so a testnet launch window is not opened by accident.
