# Truce Chain

- Chain ID: `77701`
- Native token: `TRUCE` (18 decimals)
- Genesis: `genesis.json`
- Public site: https://truce.live

## Local devnet

```bash
anvil --chain-id 77701 --hardfork cancun
```

Then deploy the protocol:

```bash
cd contracts
forge script script/DeployLocal.s.sol --rpc-url http://127.0.0.1:8545 --broadcast
```

`genesis.json` is the canonical chain config for a geth-style node. Anvil can boot the same chain id directly:

```bash
anvil --chain-id 77701
```

Public testnet deployment uses `contracts/script/Deploy.s.sol`. Exact commands are in `DEPLOY.md`. `RPC_URL` and `PRIVATE_KEY` come from the operator environment. `FOUNDER_ADDRESS` defaults to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6`. No keys are stored in this repository.
