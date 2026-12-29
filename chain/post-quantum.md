# Truce Chain post-quantum roadmap

Chain ID: `77701`

Public site: https://truce.live

## Live today

`QuantumGuard.sol` is a hash-based secondary guard. Wallets and `FounderTimeLock` can bind a Winternitz-style one-time commitment:

1. The wallet publishes `commitment = keccak256(publicKey)`.
2. Later it reveals the public key and a one-time signature made of keccak256 hash chains.
3. The guard verifies the chains, consumes the commitment, and authorizes one action.
4. `FounderTimeLock.releaseWithQuantumGuard` still sends vested TRUCE only to `0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6`. The cliff and vesting schedule do not change.

Hash-based signatures remain secure against Shor's algorithm because they do not rely on elliptic curves. Each key is one-time: after a reveal, the wallet commits a fresh key.

## Roadmap

These items are specified for Truce Chain and are not active precompiles on the current devnet:

- ERC-4337 post-quantum account abstraction, so smart accounts can rotate from ECDSA to hash-based or lattice signatures without changing the founder vault rules.
- Native NIST ML-DSA (CRYSTALS-Dilithium) signature verification precompile at address `0x0100`.

Until that precompile ships, contracts verify the keccak256 Winternitz guard directly. No contract treats `0x0100` as live.
