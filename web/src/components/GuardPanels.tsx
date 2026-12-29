"use client";

import { useMemo, useState } from "react";
import { keccak256 } from "js-sha3";

function shortHash(value: string) {
  return `${value.slice(0, 10)}…${value.slice(-8)}`;
}

function hashChain(seed: string, steps: number) {
  let value = seed;
  for (let i = 0; i < steps; i++) value = keccak256(value);
  return value;
}

export function QuantumPanel() {
  const [secret, setSecret] = useState("truce-recovery-seed");
  const [revealed, setRevealed] = useState(false);

  const demo = useMemo(() => {
    const leaf = keccak256(secret);
    const tip = hashChain(leaf, 8);
    const commitment = keccak256(tip);
    const reveal = hashChain(leaf, 3);
    const checked = hashChain(reveal, 5) === tip;
    return { leaf, tip, commitment, reveal, checked };
  }, [secret]);

  return (
    <section className="section" id="quantum">
      <div className="wrap">
        <p className="kicker">Quantum resistance</p>
        <h2>Hash chains today. ML-DSA on the chain roadmap.</h2>
        <p className="lede">
          QuantumGuard uses keccak256 Winternitz-style one-time signatures. A wallet commits to a
          public key, then reveals a hash-chain signature once. FounderTimeLock can bind that guard
          without changing the beneficiary or the cliff. Chain ID 77701 will later add ERC-4337
          post-quantum accounts and a NIST ML-DSA precompile at 0x0100. That precompile is not live
          yet.
        </p>

        <div className="grid-2" style={{ marginTop: 24 }}>
          <div className="card">
            <h3>Commit and reveal</h3>
            <label htmlFor="qg-secret">Demo secret</label>
            <input
              id="qg-secret"
              value={secret}
              onChange={(e) => {
                setSecret(e.target.value);
                setRevealed(false);
              }}
              style={{
                width: "100%",
                borderRadius: 12,
                border: "1px solid rgba(139,92,246,0.35)",
                background: "#0b0d16",
                color: "white",
                padding: "10px 12px",
              }}
            />
            <table style={{ marginTop: 12 }}>
              <tbody>
                <tr>
                  <td>Leaf</td>
                  <td className="mono">{shortHash(demo.leaf)}</td>
                </tr>
                <tr>
                  <td>Chain tip, 8 hashes</td>
                  <td className="mono">{shortHash(demo.tip)}</td>
                </tr>
                <tr>
                  <td>Published commitment</td>
                  <td className="mono">{shortHash(demo.commitment)}</td>
                </tr>
                <tr>
                  <td>Reveal check</td>
                  <td>{revealed ? (demo.checked ? "Hash chain matches" : "Mismatch") : "Hidden until reveal"}</td>
                </tr>
              </tbody>
            </table>
            <button type="button" style={{ marginTop: 12 }} onClick={() => setRevealed(true)}>
              Reveal signature step
            </button>
            <p className="muted" style={{ marginTop: 12 }}>
              The on-chain guard uses 67 keccak256 chains and consumes each commitment after one
              authorization. This card is a shortened preview of the same hash-chain check.
            </p>
          </div>

          <div className="card">
            <h3>Chain 77701 roadmap</h3>
            <table>
              <tbody>
                <tr>
                  <td>Live guard</td>
                  <td>QuantumGuard.sol, keccak256 Winternitz commitments</td>
                </tr>
                <tr>
                  <td>Founder vault</td>
                  <td>Optional secondary release path, funds still go only to the founder wallet</td>
                </tr>
                <tr>
                  <td>Account layer</td>
                  <td>ERC-4337 post-quantum account abstraction</td>
                </tr>
                <tr>
                  <td>Precompile</td>
                  <td>NIST ML-DSA (CRYSTALS-Dilithium) at 0x0100, roadmap</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </section>
  );
}

export function SentinelPanel() {
  const [score, setScore] = useState(18);
  const [honeypot, setHoneypot] = useState(false);
  const [hiddenMint, setHiddenMint] = useState(false);
  const [rugHook, setRugHook] = useState(false);
  const [clustered, setClustered] = useState(true);
  const [walletA, setWalletA] = useState(1.2);
  const [walletB, setWalletB] = useState(0.6);
  const [baseFee, setBaseFee] = useState(5);

  const blocked = score > 40 || honeypot || hiddenMint || rugHook;
  const combined = walletA + walletB;
  const overCap = clustered && combined > 2;
  const boosted = clustered && baseFee > 0 ? Math.min(25, baseFee + 10) : baseFee;

  return (
    <section className="section" id="sentinel">
      <div className="wrap">
        <p className="kicker">Chain-native AI modules</p>
        <h2>Auditor scores, sybil clusters, and capped fee tweaks.</h2>
        <p className="lede">
          AISentinelRegistry stores attestations. It cannot move user funds. A launch needs a risk
          score of 40 or lower and no honeypot, hidden mint, or rug hook. Flagged clusters share a
          2 ETH deposit cap. A flagged seller can be moved up one PvP tier, never above 25%.
        </p>

        <div className="grid-2" style={{ marginTop: 24 }}>
          <div className="card">
            <h3>Launchpad auditor</h3>
            <label htmlFor="risk">Bytecode risk score: {score}</label>
            <input
              id="risk"
              type="range"
              min={0}
              max={100}
              value={score}
              onChange={(e) => setScore(Number(e.target.value))}
            />
            <div style={{ display: "flex", gap: 8, flexWrap: "wrap", marginTop: 12 }}>
              <button type="button" className={honeypot ? "active" : "secondary"} onClick={() => setHoneypot((v) => !v)}>
                Honeypot
              </button>
              <button type="button" className={hiddenMint ? "active" : "secondary"} onClick={() => setHiddenMint((v) => !v)}>
                Hidden mint
              </button>
              <button type="button" className={rugHook ? "active" : "secondary"} onClick={() => setRugHook((v) => !v)}>
                Rug hook
              </button>
            </div>
            <p className="stat" style={{ marginTop: 16 }}>
              {blocked ? "Launch blocked" : "Launch allowed"}
            </p>
            <p className="muted">
              Audit hashes are written once, before the batch window opens. A second score cannot
              replace the first.
            </p>
          </div>

          <div className="card">
            <h3>Sybil and sniper cluster</h3>
            <button
              type="button"
              className={clustered ? "active" : "secondary"}
              onClick={() => setClustered((v) => !v)}
            >
              {clustered ? "Cluster flagged" : "Wallets independent"}
            </button>
            <label htmlFor="wa" style={{ marginTop: 14 }}>
              Wallet A deposit: {walletA.toFixed(1)} ETH
            </label>
            <input
              id="wa"
              type="range"
              min={0}
              max={3}
              step={0.1}
              value={walletA}
              onChange={(e) => setWalletA(Number(e.target.value))}
            />
            <label htmlFor="wb" style={{ marginTop: 12 }}>
              Wallet B deposit: {walletB.toFixed(1)} ETH
            </label>
            <input
              id="wb"
              type="range"
              min={0}
              max={3}
              step={0.1}
              value={walletB}
              onChange={(e) => setWalletB(Number(e.target.value))}
            />
            <label htmlFor="fee" style={{ marginTop: 12 }}>
              Base PvP fee if this cluster sells: {baseFee}%
            </label>
            <input
              id="fee"
              type="range"
              min={0}
              max={25}
              step={5}
              value={baseFee}
              onChange={(e) => setBaseFee(Number(e.target.value))}
            />
            <table style={{ marginTop: 12 }}>
              <tbody>
                <tr>
                  <td>Combined cluster deposit</td>
                  <td>{combined.toFixed(1)} ETH</td>
                </tr>
                <tr>
                  <td>Cluster cap</td>
                  <td>{overCap ? "Rejected above 2 ETH" : "Within cap"}</td>
                </tr>
                <tr>
                  <td>Exit fee after sentinel</td>
                  <td>{boosted}%</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </section>
  );
}
