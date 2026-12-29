# Truce ($TRUCE)

Anti-PvP EVM protocol and public site. Fixed supply of 1,000,000,000 TRUCE. Early dumps into AMM pools pay a decaying exit fee that goes only to conviction stakers and protocol-owned liquidity. Fair launches clear at one price and pay a transparent 1.5% protocol fee, capped at 2%.

Founder allocation: 150,000,000 TRUCE locked to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` with a 180-day cliff and 730-day linear vest. No private keys are stored in this repository.

Official Discord: https://discord.gg/JRpGhKEEu2

## Contracts

```bash
cd contracts
forge test
```

Local deploy (chain id 77701):

```bash
anvil --chain-id 77701
forge script script/DeployLocal.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

Base Sepolia:

```bash
forge script script/DeployBaseSepolia.s.sol --rpc-url base_sepolia --broadcast
```

`PRIVATE_KEY` and `BASE_SEPOLIA_RPC_URL` come from the operator environment.

## Web

```bash
cd web
npm install
npm run dev
```

## Tokenomics

| Bucket | Share |
| --- | --- |
| Community & Fair Launch Pool | 45% |
| Liquidity & Ecosystem | 20% |
| Founder Time-Lock | 15% |
| Conviction Staking Rewards | 10% |
| Public Goods & Grants | 10% |

PvP penalties: 70% conviction staking, 30% protocol-owned liquidity, 0% treasury.

Launchpad fee: 1.5% of settled auction proceeds to the protocol treasury, immutable cap 2%.

## Quantum resistance and AI modules

- `QuantumGuard.sol` verifies keccak256 Winternitz one-time commitments. `FounderTimeLock` can bind it as a secondary release path. Funds still go only to the founder wallet.
- Chain 77701 roadmap: ERC-4337 post-quantum account abstraction and NIST ML-DSA (CRYSTALS-Dilithium) verification at precompile `0x0100`. See `chain/post-quantum.md`.
- `AISentinelRegistry.sol` stores immutable launch audit scores, flags sybil clusters, and can adjust the launch window only within hard caps. It cannot move user funds.
