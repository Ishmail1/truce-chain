# Deploy Truce

`script/Deploy.s.sol` deploys the full suite in order and wires the one-shot permissions:

1. `TruceToken`
2. `FounderTimeLock` for `FOUNDER_ADDRESS`
3. `ConvictionStaking`
4. `ProtocolOwnedLiquidity`
5. `ProtocolTreasury` controlled by `FOUNDER_ADDRESS`
6. `AntiPvPController`
7. DEX adapter, `LaunchLpLocker`, `QuantumGuard`, `AISentinelRegistry`, `FairLaunchFactory`
8. Token distribution, controller bind, protocol seal, and launch exemptions

On Base mainnet (chain id 8453) the adapter is `AerodromeClassicAdapter` pointed at Aerodrome classic:
router `0xcF77a3Ba9A5CA399B7c97c74d54e5b1Beb874E43`, factory `0x420DD381b31aEf6683db6B902084cB0FFECe40Da`, WETH `0x4200000000000000000000000000000000000006`.

On every other chain, including Base Sepolia, the script deploys `MockDexAdapter`. Aerodrome classic is not deployed on Base Sepolia.

The deployer private key is read from `PRIVATE_KEY`. Do not commit that value, and do not put it in a tracked file.

| Variable | Required | Default |
| --- | --- | --- |
| `RPC_URL` | yes | none |
| `PRIVATE_KEY` | yes | none |
| `FOUNDER_ADDRESS` | no | `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` |
| `COMMUNITY_POOL` | no | `FOUNDER_ADDRESS` |
| `LIQUIDITY_VAULT` | no | `FOUNDER_ADDRESS` |
| `PUBLIC_GOODS` | no | `FOUNDER_ADDRESS` |

Founder allocations go to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` unless `FOUNDER_ADDRESS` is overridden.

## Base Sepolia

Base Sepolia (chain id 84532) is the public testnet target. Use `DeployTestnet.s.sol`. The script reverts if `block.chainid` is not 84532.

```bash
cd contracts
export PRIVATE_KEY="<deployer private key from your shell environment>"
export FOUNDER_ADDRESS="0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6"

forge script script/DeployTestnet.s.sol --rpc-url https://sepolia.base.org --broadcast
```

Simulate first without `--broadcast`:

```bash
forge script script/DeployTestnet.s.sol --rpc-url https://sepolia.base.org
```

`DeployBaseSepolia.s.sol` still runs the shared `Deploy` script. Prefer `DeployTestnet.s.sol` so a mainnet RPC cannot be used by accident.

The live Base Sepolia deployment, verified addresses, and test-launch transactions are in [`DEPLOYMENTS.md`](DEPLOYMENTS.md).

## After deploy

Trading stays closed until the configurator calls `openTrading()` and `seal()` on `AntiPvPController`. The deploy script leaves those calls for the operator so a launch window is not opened by accident.

Graduation of a fair launch calls `LaunchLpLocker.graduate`, which seeds the token/WETH volatile pool and locks the LP tokens for at least 365 days. The locker has no withdraw path.

To make TRUCE sells pay the exit fee:

1. Send TRUCE and ETH to `LaunchLpLocker`.
2. Call `graduate(truceToken)`.
3. Call `AntiPvPController.setAmm(pool, true)` with the graduated pool.
4. Leave the adapter, locker, and router exempt so liquidity adds and removes do not pay the sell penalty.
5. Then `openTrading()` and `seal()`.

Wallet sells through the Aerodrome router transfer TRUCE from the seller into the pool and pay 25% / 15% / 5% / 0% by hold time. Add or remove TRUCE liquidity through `AerodromeClassicAdapter`, not the raw Aerodrome router.

## Local Anvil

```bash
anvil --chain-id 77701
```

In a second shell, from `contracts`:

```bash
export PRIVATE_KEY="<private key printed by your local Anvil>"
export FOUNDER_ADDRESS="0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6"

forge script script/DeployLocal.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```
