# Truce ($TRUCE)

Anti-PvP EVM protocol and public site. Fixed supply of 1,000,000,000 TRUCE. Early dumps into AMM pools pay a decaying exit fee that goes only to conviction stakers and protocol-owned liquidity. Fair launches clear at one price and pay a transparent 1.5% protocol fee, capped at 2%.

Founder allocation: 150,000,000 TRUCE locked to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6` with a 180-day cliff and 730-day linear vest. No private keys are stored in this repository.

Official site: https://truce.live

Official Discord: https://discord.gg/JRpGhKEEu2

## Contracts

```bash
cd contracts
forge test
```

Deploy commands for Base Sepolia and local Anvil are in `DEPLOY.md`. `PRIVATE_KEY` comes from the operator environment and is never stored in this repository. `FOUNDER_ADDRESS` defaults to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6`.

## Web

The public site is https://truce.live.

```bash
cd web
npm install
npm run dev
```

Static export for GitHub Pages:

```bash
cd web
npm run build
```

The export lands in `web/out` and includes `CNAME` set to `truce.live`. On push to `main`, `.github/workflows/deploy-pages.yml` builds that export and deploys it to GitHub Pages. In the repository settings, set Pages to GitHub Actions and save the custom domain `truce.live`. GitHub Actions publishing reads that setting; the `CNAME` file is kept in the export as well. At Dynadot, point the apex `truce.live` at GitHub Pages:

- `A` records: `185.199.108.153`, `185.199.109.153`, `185.199.110.153`, `185.199.111.153`
- `AAAA` records: `2606:50c0:8000::153`, `2606:50c0:8001::153`, `2606:50c0:8002::153`, `2606:50c0:8003::153`
- `www` `CNAME`: `ishmail1.github.io`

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
