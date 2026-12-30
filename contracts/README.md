# Truce contracts

Solidity 0.8.24. Run `forge test` from this directory.

- `TruceToken.sol` — fixed supply, weighted acquisition timestamps
- `AntiPvPController.sol` — decaying AMM exit fee, 100% to staking and liquidity
- `FounderTimeLock.sol` — founder vest locked to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6`
- `FairLaunchAuction.sol` — batch clearing, 150 bps fee, 200 bps immutable cap
- `ConvictionStaking.sol` — time-weighted conviction rewards
- `ProtocolTreasury.sol` — launchpad fees only
- `LaunchLpLocker.sol` — seeds the pool at graduation and locks LP tokens
- `AerodromeClassicAdapter.sol` — Aerodrome classic volatile pool adapter for Base
