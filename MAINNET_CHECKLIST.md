# Mainnet checklist

Truce is pre-launch. No token is live or for sale. Not financial advice.

This file records what the repository currently does and what still has to happen before a Base mainnet launch.

## Done

- Fixed-supply `TruceToken` with weighted acquisition timestamps and a decaying AMM exit fee.
- Penalty schedule: 25% under 24 hours, 15% from 1 to 7 days, 5% from 7 to 30 days, 0% after 30 days.
- Penalty split: 70% conviction staking, 30% protocol-owned liquidity, 0% treasury.
- Founder allocation locked to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` with a 180-day cliff and 730-day vest.
- Fair-launch batch clearing at one price, 150 bps protocol fee, 200 bps immutable cap.
- Graduation seeds a volatile pool and locks LP tokens in `LaunchLpLocker` for at least 365 days. The locker has no withdraw path.
- First DEX target is Aerodrome classic on Base. Uniswap v3 is not used because it is incompatible with the fee-on-transfer exit penalty.
- Adapter exemptions keep liquidity adds and removes from paying the sell penalty. Wallet sells into the registered pool still pay.
- Base mainnet fork tests against live Aerodrome contracts, plus local mock-pool tests.
- `script/DeployTestnet.s.sol` for Base Sepolia (chain id 84532). The script reads `PRIVATE_KEY` from the environment.
- Base Sepolia testnet deploy from commit `d673015`. All 11 suite contracts are verified on Blockscout. See `DEPLOYMENTS.md`.
- Testnet launch run: graduate, setAmm, openTrading, seal, test buy, and test sell. The sell about 2 seconds after the buy paid the 25% penalty, 250 of 1,000 TRUCE, split 175 / 75.
- Public site at https://truce.live. GitHub Actions builds the static export on push to `main`.
- Foundry CI: 48 tests passing locally, including 4 Base fork tests.

## Left on testnet

- Run a `FairLaunchFactory` auction on Base Sepolia. That run needs more test ETH.
- Confirm the fair-launch graduation locks LP tokens from that auction.

## Left before mainnet

- Independent audit of the token, controller, staking, founder vault, auction, locker, Aerodrome adapter, QuantumGuard, and sentinel.
- Move remaining admin roles to a multisig: `AntiPvPController` configurator, `ProtocolTreasury` controller, and `AISentinelRegistry` attestor. Today those roles start on the deployer or founder wallet.
- Register the live Aerodrome TRUCE/WETH pool as the AMM after liquidity is seeded. Do not exempt the pool.
- Keep the adapter, locker, and Aerodrome router exempt so LP adds and removes do not break.
- Confirm Aerodrome factory and router addresses on the launch date. Do not hardcode a pool address.
- Legal and communications review. The public copy must stay pre-launch until a sale actually opens.
- Monitoring for penalty routing, locker LP balance, and founder vault releases.

## Static analysis

Slither 0.11.6 was run on `contracts/` with `lib/`, `test/`, and `script/` filtered out. After the fixes below, Slither reported 6 high, 17 medium, and 43 low findings.

Aderyn 0.6.8 was built from the retained `aderyn-v0.6.8` source tag because official binaries were withdrawn on 13 November 2026. Aderyn reported 4 high and 10 low issues, and no medium issues.

High findings reviewed:

- Slither `FairLaunchAuction.fund` `transferFrom(creator, ...)`: `fund` is creator-only and pulls from the immutable creator. Slither still treats that address as arbitrary.
- Slither `LaunchLpLocker.graduate` reentrancy: `graduate` is `nonReentrant` and marks the token graduated before the adapter call. Remaining writes store the pool and LP amount returned by that call.
- Aderyn H-1 arbitrary `from` on mock pool `sell`: mock sells now require `from == msg.sender`.
- Aderyn H-2 locked Ether in `LaunchLpLocker`: intentional. Graduation spends the quote on the pool; leftover ETH stays locked. There is no withdraw path.
- Aderyn H-3 ETH recipient checks on `claimRefund` and `releaseCreatorProceeds`: refunds go to the depositor, and creator proceeds go only to the immutable creator.
- Aderyn H-4 state change after an external call: `deposit`, `stake`, `graduate`, and `createAuction` are `nonReentrant`. Factory `createAuction` now uses `ReentrancyGuard`.

Medium / low findings reviewed:

- Slither `incorrect-equality` on zero-balance and zero-amount checks. These are intentional guards.
- Slither `divide-before-multiply` in conviction reward math. Changing the order would change reward rounding.
- Residual Slither `reentrancy-no-eth` on `TruceToken` and `ConvictionStaking.stake`. Token updates take a lock; staking `stake` is `nonReentrant` and pulls tokens before increasing the position.
- Aderyn low issues are style, events, and literals. They are left for the audit.

Fixes applied in this milestone:

- Creator-only auction funding pull.
- Locker graduation marked complete before the adapter call.
- Auction settlement checks the locker return values.
- Founder quantum release checks `authorize`.
- Staking pull moved before the position increase.
- Token `_update` reentrancy lock.
- Adapter remove-liquidity no longer reads a post-call balance.
- Factory `createAuction` is `nonReentrant`.
- Mock pool sells require the caller to be the seller.

These automated results are not an audit.
