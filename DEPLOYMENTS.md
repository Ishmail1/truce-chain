# Deployments

Truce is pre-launch. No token is live or for sale on mainnet. Not financial advice.

## Base Sepolia testnet

TESTNET ONLY. Chain id `84532`. Not mainnet. Not audited.

Deployed from commit [`d673015`](https://github.com/Ishmail1/truce-chain/commit/d673015be8b8b96ab3c75d0d3a7590acc5727c4f) by deployer [`0xf93cae71e248727e219B655b9aC1FD6b078B432B`](https://base-sepolia.blockscout.com/address/0xf93cae71e248727e219B655b9aC1FD6b078B432B). 28/28 deployment transactions succeeded. All suite contracts below are verified on Blockscout.

| Contract | Address |
| --- | --- |
| TruceToken | [`0x6CAD9864d25DA072729f5d7AEab67a6A5BFD4Dd3`](https://base-sepolia.blockscout.com/address/0x6CAD9864d25DA072729f5d7AEab67a6A5BFD4Dd3) |
| FounderTimeLock | [`0x83EDdE76daFE75D24AA26a3D65879B7C67bC5134`](https://base-sepolia.blockscout.com/address/0x83EDdE76daFE75D24AA26a3D65879B7C67bC5134) |
| ConvictionStaking | [`0x270256E9FE216717E40c71276B94EA8285dcd243`](https://base-sepolia.blockscout.com/address/0x270256E9FE216717E40c71276B94EA8285dcd243) |
| ProtocolOwnedLiquidity | [`0xCC29101dc846c83241817FD81c697Bc440a4D8bc`](https://base-sepolia.blockscout.com/address/0xCC29101dc846c83241817FD81c697Bc440a4D8bc) |
| ProtocolTreasury | [`0x3cDf3d2Fe3c740a6cFF479FD5C91324fD7223dc4`](https://base-sepolia.blockscout.com/address/0x3cDf3d2Fe3c740a6cFF479FD5C91324fD7223dc4) |
| AntiPvPController | [`0x2133A821ae7C59d41Ba64badb3279E55716298dE`](https://base-sepolia.blockscout.com/address/0x2133A821ae7C59d41Ba64badb3279E55716298dE) |
| MockDexAdapter (testnet-only) | [`0x7d9C782149908f001Bf8c63eCa5d493bCb405558`](https://base-sepolia.blockscout.com/address/0x7d9C782149908f001Bf8c63eCa5d493bCb405558) |
| LaunchLpLocker | [`0xB16d10eE66Cfc4f8b702a149b43FF42d1b60Aafc`](https://base-sepolia.blockscout.com/address/0xB16d10eE66Cfc4f8b702a149b43FF42d1b60Aafc) |
| QuantumGuard | [`0xE40Dee0eE8C72FF925bDF59DEF684305C411532e`](https://base-sepolia.blockscout.com/address/0xE40Dee0eE8C72FF925bDF59DEF684305C411532e) |
| AISentinelRegistry | [`0x5f08a3e7887bF334EE42F45EcBb4eB7a5242A23D`](https://base-sepolia.blockscout.com/address/0x5f08a3e7887bF334EE42F45EcBb4eB7a5242A23D) |
| FairLaunchFactory | [`0x5997D97cc99c31c703a6080d42Aa90c951D05E95`](https://base-sepolia.blockscout.com/address/0x5997D97cc99c31c703a6080d42Aa90c951D05E95) |

Aerodrome classic is not deployed on Base Sepolia. This testnet run used `MockDexAdapter`.

### Test launch

Mock pool: [`0x55a9E95AEbB8e83ad4367B57C20317bd126e7d7a`](https://base-sepolia.blockscout.com/address/0x55a9E95AEbB8e83ad4367B57C20317bd126e7d7a). Graduation seeded 1,000,000 TRUCE. The LP tokens are locked in `LaunchLpLocker` for 365 days.

| Step | Transaction |
| --- | --- |
| graduate | [`0x83a22a0d95f4eb367e32768e0089359d19af8dba17ccbe24aa8690ee80cf7658`](https://base-sepolia.blockscout.com/tx/0x83a22a0d95f4eb367e32768e0089359d19af8dba17ccbe24aa8690ee80cf7658) |
| setAmm | [`0x5ef4d4ade1d3df377aedb4911b76b38d8abbbc1708086070ee730557dc9824bf`](https://base-sepolia.blockscout.com/tx/0x5ef4d4ade1d3df377aedb4911b76b38d8abbbc1708086070ee730557dc9824bf) |
| openTrading | [`0x20f1e9d0cf1e714fbedd1e3f7903fd2245f7c30f1d1cad25614aea7c67e30295`](https://base-sepolia.blockscout.com/tx/0x20f1e9d0cf1e714fbedd1e3f7903fd2245f7c30f1d1cad25614aea7c67e30295) |
| seal | [`0x400104bc80decfbf3485d4feb757d70b3f2cd9f380bb75f6ae14391b956d0e0a`](https://base-sepolia.blockscout.com/tx/0x400104bc80decfbf3485d4feb757d70b3f2cd9f380bb75f6ae14391b956d0e0a) |
| test buy | [`0xed9b77338e34abc10c8dd7f21fad3d15684b78a5a9800de02fd4b3c4536e5008`](https://base-sepolia.blockscout.com/tx/0xed9b77338e34abc10c8dd7f21fad3d15684b78a5a9800de02fd4b3c4536e5008) |
| test sell | [`0xff32fd32e150a80839ce341dbe465863b58e5ebdfa17902e6a708f970776624b`](https://base-sepolia.blockscout.com/tx/0xff32fd32e150a80839ce341dbe465863b58e5ebdfa17902e6a708f970776624b) |

The buy transferred 1,000 TRUCE and charged no exit fee. The sell, about 2 seconds later, paid the 25% penalty: 250 of 1,000 TRUCE, split 175 to conviction staking and 75 to protocol-owned liquidity. The seller received 750 TRUCE into the pool.

A later testnet auction was created at [`0x9320A031aef7CEf2058E0d9B2F728A1E8DB9e79f`](https://base-sepolia.blockscout.com/address/0x9320A031aef7CEf2058E0d9B2F728A1E8DB9e79f). The testnet app at https://truce.live/app/ reads factory auctions live. The Merkle airdrop contract is not deployed.

Deploy commands remain in [`DEPLOY.md`](DEPLOY.md).
