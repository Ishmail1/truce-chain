"use client";

import { useMemo, useState } from "react";
import { LogoMark } from "@/components/Logo";
import { QuantumPanel, SentinelPanel } from "@/components/GuardPanels";
import { SiteShell } from "@/components/SiteShell";
import { SupportBuild } from "@/components/SupportBuild";
import {
  ALLOCATIONS,
  CHAIN_ID,
  BLUESKY_URL,
  DISCORD_URL,
  FOUNDER,
  X_HANDLE,
  X_URL,
  SITE_HOST,
  SITE_URL,
  TESTNET,
  TESTNET_CHAIN_ID,
  LAUNCH_FEE_BPS,
  LAUNCH_FEE_CAP_BPS,
  blockscoutAddress,
  blockscoutTx,
  feeBpsForHours,
  formatPct,
  formatTruce,
  vestedFounder,
} from "@/lib/protocol";

type Contracts = Record<string, string>;

const CONTRACT_TABS = [
  "TruceToken.sol",
  "AntiPvPController.sol",
  "FounderTimeLock.sol",
  "FairLaunchAuction.sol",
  "ConvictionStaking.sol",
  "ProtocolTreasury.sol",
  "QuantumGuard.sol",
  "AISentinelRegistry.sol",
];

export function Home({ contracts }: { contracts: Contracts }) {
  return (
    <SiteShell>
      <main id="top">
        <section className="wrap hero">
          <div className="hero-logo">
            <LogoMark size={72} />
          </div>
          <p className="kicker">
            Truce Chain · ID {CHAIN_ID} ·{" "}
            <a href={SITE_URL}>{SITE_HOST}</a>
          </p>
          <h1>End the PvP Trench.</h1>
          <p className="lede">
            Pump.fun culture pays snipers, rugs, and the first wallet out. Truce taxes the early dump,
            clears every launch at one price, and locks the founder allocation to a single wallet with
            no override.
          </p>
          <div style={{ display: "flex", gap: 10, marginTop: 24, flexWrap: "wrap" }}>
            <a className="btn" href="#simulator">
              Run the anti-PvP simulator
            </a>
            <a className="btn secondary" href="/launchpad/">
              Preview a fair launch
            </a>
            <a className="btn secondary" href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              Join the Discord
            </a>
          </div>
        </section>

        <TestnetStatus />
        <Manifesto />
        <Simulator />
        <Vault contracts={contracts} />
        <Launchpad />
        <QuantumPanel />
        <SentinelPanel />
        <Litepaper />
        <SupportBuild />
      </main>
    </SiteShell>
  );
}

function TestnetStatus() {
  const rows = [
    ["TruceToken", TESTNET.token],
    ["AntiPvPController", TESTNET.controller],
    ["LaunchLpLocker", TESTNET.locker],
    ["FounderTimeLock", TESTNET.founderLock],
    ["ConvictionStaking", TESTNET.staking],
    ["FairLaunchFactory", TESTNET.factory],
    ["Mock pool", TESTNET.pool],
  ] as const;

  return (
    <section className="section" id="testnet">
      <div className="wrap">
        <p className="kicker">TESTNET · Base Sepolia · chain {TESTNET_CHAIN_ID}</p>
        <h2>Live on Base Sepolia testnet.</h2>
        <p className="lede">
          This is TESTNET, not mainnet, and not audited. No token is for sale. Not financial advice.
          The verified testnet token is{" "}
          <a className="mono" href={blockscoutAddress(TESTNET.token)} target="_blank" rel="noopener noreferrer">
            {TESTNET.token}
          </a>
          .
        </p>
        <div className="card" style={{ marginTop: 20 }}>
          <table>
            <tbody>
              {rows.map(([label, address]) => (
                <tr key={address}>
                  <td>{label}</td>
                  <td>
                    <a className="mono" href={blockscoutAddress(address)} target="_blank" rel="noopener noreferrer">
                      {address}
                    </a>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="card" style={{ marginTop: 16 }}>
          <h3>Testnet penalty demo</h3>
          <p className="muted">
            A test buy of 1,000 TRUCE charged no exit fee. A sell about 2 seconds later paid the 25%
            penalty: 250 TRUCE, split 175 to conviction staking and 75 to protocol-owned liquidity.
          </p>
          <p className="muted">
            Buy{" "}
            <a href={blockscoutTx(TESTNET.buyTx)} target="_blank" rel="noopener noreferrer">
              transaction
            </a>
            {" · "}
            Sell{" "}
            <a href={blockscoutTx(TESTNET.sellTx)} target="_blank" rel="noopener noreferrer">
              transaction
            </a>
            . Full addresses and launch transactions are in the repository `DEPLOYMENTS.md`.
          </p>
        </div>
      </div>
    </section>
  );
}

function Manifesto() {
  return (
    <section className="section" id="manifesto">
      <div className="wrap">
        <p className="kicker">Manifesto</p>
        <h2>The trench rewards exit speed. Truce rewards time held.</h2>
        <div className="grid-2" style={{ marginTop: 24 }}>
          <article className="card pvp">
            <span className="pill">Pump.fun / PvP trenches</span>
            <h3>Snipers vs. everyone else</h3>
            <ul className="muted">
              <li>Bonding-curve launches let bots buy the first ticks.</li>
              <li>Dev wallets keep mint, freeze, or LP-pull privileges.</li>
              <li>Short-term dumpers extract from the people still holding.</li>
            </ul>
          </article>
          <article className="card truce">
            <span className="pill">Truce Chain</span>
            <h3>Batch clearing and conviction</h3>
            <ul className="muted">
              <li>Every fair-launch deposit clears at one uniform price.</li>
              <li>Founder tokens sit in an immutable 180-day cliff vault.</li>
              <li>Early dumps pay a decaying fee to stakers and protocol liquidity.</li>
            </ul>
          </article>
        </div>
      </div>
    </section>
  );
}

function Simulator() {
  const [role, setRole] = useState<"sniper" | "holder">("sniper");
  const [buySize, setBuySize] = useState(25_000);
  const [holdHours, setHoldHours] = useState(6);
  const [dailyVolume, setDailyVolume] = useState(2_000_000);
  const [earlyShare, setEarlyShare] = useState(55);

  const feeBps = feeBpsForHours(holdHours);
  const penalty = (buySize * feeBps) / 10_000;
  const net = buySize - penalty;
  const toStakers = penalty * 0.7;
  const toLiquidity = penalty * 0.3;

  const dailyPenalty = (dailyVolume * (earlyShare / 100) * 0.15);
  const holderYield = dailyPenalty * 0.7;

  const holdLabel =
    holdHours < 48 ? `${holdHours} hours` : `${Math.round(holdHours / 24)} days`;

  return (
    <section className="section" id="simulator">
      <div className="wrap">
        <p className="kicker">Interactive simulator</p>
        <h2>See who pays, and who gets paid.</h2>
        <p className="lede">
          Exit fees apply only when tokens move into an AMM pool. Wallet-to-wallet transfers are not
          taxed. After 30 days the penalty is zero.
        </p>

        <div className="grid-2" style={{ marginTop: 24 }}>
          <div className="card">
            <div style={{ display: "flex", gap: 8, marginBottom: 18 }}>
              <button
                className={role === "sniper" ? "active" : "secondary"}
                onClick={() => {
                  setRole("sniper");
                  setHoldHours(6);
                }}
                type="button"
              >
                Sniper / Flipper
              </button>
              <button
                className={role === "holder" ? "active" : "secondary"}
                onClick={() => {
                  setRole("holder");
                  setHoldHours(24 * 45);
                }}
                type="button"
              >
                Conviction Holder
              </button>
            </div>

            <label htmlFor="buy">Buy size: {formatTruce(buySize)} TRUCE</label>
            <input
              id="buy"
              type="range"
              min={500}
              max={500_000}
              step={500}
              value={buySize}
              onChange={(e) => setBuySize(Number(e.target.value))}
            />

            <label htmlFor="hold" style={{ marginTop: 16 }}>
              Hold time: {holdLabel}
            </label>
            <input
              id="hold"
              type="range"
              min={1}
              max={24 * 90}
              value={holdHours}
              onChange={(e) => setHoldHours(Number(e.target.value))}
            />

            <label htmlFor="vol" style={{ marginTop: 16 }}>
              Daily PvP volume: {formatTruce(dailyVolume)} TRUCE
            </label>
            <input
              id="vol"
              type="range"
              min={50_000}
              max={20_000_000}
              step={50_000}
              value={dailyVolume}
              onChange={(e) => setDailyVolume(Number(e.target.value))}
            />

            <label htmlFor="share" style={{ marginTop: 16 }}>
              Share of volume exiting before 30 days: {earlyShare}%
            </label>
            <input
              id="share"
              type="range"
              min={0}
              max={100}
              value={earlyShare}
              onChange={(e) => setEarlyShare(Number(e.target.value))}
            />
          </div>

          <div className="card">
            <p className="muted">Exit fee on this sell</p>
            <p className="stat">{formatPct(feeBps)}</p>
            <div className="bar" style={{ margin: "12px 0 18px" }}>
              <span style={{ width: `${feeBps / 25}%` }} />
            </div>
            <table>
              <tbody>
                <tr>
                  <td>Gross sell</td>
                  <td>{formatTruce(buySize)} TRUCE</td>
                </tr>
                <tr>
                  <td>PvP penalty</td>
                  <td>{formatTruce(penalty)} TRUCE</td>
                </tr>
                <tr>
                  <td>Seller receives</td>
                  <td>{formatTruce(net)} TRUCE</td>
                </tr>
                <tr>
                  <td>To conviction stakers (70%)</td>
                  <td>{formatTruce(toStakers)} TRUCE</td>
                </tr>
                <tr>
                  <td>To protocol liquidity (30%)</td>
                  <td>{formatTruce(toLiquidity)} TRUCE</td>
                </tr>
                <tr>
                  <td>To team / treasury</td>
                  <td>0 TRUCE</td>
                </tr>
              </tbody>
            </table>
            <p className="muted" style={{ marginTop: 16 }}>
              At this daily volume, about {formatTruce(holderYield)} TRUCE per day flows to 30+ day
              conviction stakers. Early dumpers fund that yield. The launchpad treasury does not.
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}

function Vault({ contracts }: { contracts: Contracts }) {
  const [day, setDay] = useState(0);
  const [tab, setTab] = useState(CONTRACT_TABS[0]);
  const vested = vestedFounder(day);
  const points = useMemo(() => {
    const coords: string[] = [];
    for (let d = 0; d <= 910; d += 10) {
      const x = (d / 910) * 640;
      const y = 180 - (vestedFounder(d) / 150_000_000) * 160;
      coords.push(`${x},${y}`);
    }
    return coords.join(" ");
  }, []);
  const markerX = (Math.min(day, 910) / 910) * 640;
  const markerY = 180 - (vested / 150_000_000) * 160;

  return (
    <section className="section" id="vault">
      <div className="wrap">
        <p className="kicker">Founder vault and tokenomics</p>
        <h2>One billion TRUCE. Fifteen percent locked.</h2>
        <p className="lede">
          The founder allocation is 150,000,000 TRUCE in FounderTimeLock, beneficiary{" "}
          <span className="mono">{FOUNDER}</span>. Cliff is 180 days, then 730 days of linear vesting.
          There is no early withdraw and no admin key.
        </p>

        <div className="grid-2" style={{ marginTop: 24 }}>
          <div className="card">
            <table className="figures">
              <thead>
                <tr>
                  <th>Bucket</th>
                  <th>Share</th>
                  <th>TRUCE</th>
                </tr>
              </thead>
              <tbody>
                {ALLOCATIONS.map((row) => (
                  <tr key={row.label}>
                    <td>{row.label}</td>
                    <td>{row.pct}%</td>
                    <td>{row.amount}</td>
                  </tr>
                ))}
              </tbody>
            </table>
            <p className="muted" style={{ marginTop: 16 }}>
              Separate from token supply: settled fair-launch auctions pay a {LAUNCH_FEE_BPS / 100}%
              protocol fee to the treasury controlled by the founder wallet. The fee is capped on-chain
              at {LAUNCH_FEE_CAP_BPS / 100}% and cannot be raised. Early-dump PvP penalties never enter
              that treasury.
            </p>
          </div>

          <div className="card">
            <label htmlFor="day">Day {day} · vested {formatTruce(vested)} TRUCE</label>
            <input
              id="day"
              type="range"
              min={0}
              max={910}
              value={day}
              onChange={(e) => setDay(Number(e.target.value))}
            />
            <svg viewBox="0 0 640 200" width="100%" role="img" aria-label="Founder vesting schedule">
              <polyline fill="none" stroke="#8B5CF6" strokeWidth="3" points={points} />
              <line x1={(180 / 910) * 640} y1="10" x2={(180 / 910) * 640} y2="190" stroke="#3B82F6" strokeDasharray="4 4" />
              <circle cx={markerX} cy={markerY} r="5" fill="#0EA5E9" />
            </svg>
            <p className="muted">Dashed line marks the 180-day cliff. Vesting finishes on day 910.</p>
          </div>
        </div>

        <div className="card" style={{ marginTop: 16 }}>
          <h3>Contract viewer</h3>
          <div className="tabs">
            {CONTRACT_TABS.map((name) => (
              <button
                key={name}
                type="button"
                className={tab === name ? "active" : "secondary"}
                onClick={() => setTab(name)}
              >
                {name}
              </button>
            ))}
          </div>
          <pre>{contracts[tab]}</pre>
        </div>
      </div>
    </section>
  );
}

function Launchpad() {
  const [phase, setPhase] = useState<"deposit" | "clear" | "lock" | "live">("deposit");
  const [deposits, setDeposits] = useState<number[]>([4, 6, 2]);
  const [amount, setAmount] = useState(3);
  const saleTokens = 500_000;
  const raised = deposits.reduce((a, b) => a + b, 0);
  const fee = (raised * LAUNCH_FEE_BPS) / 10_000;
  const net = raised - fee;
  const lpQuote = net * 0.7;
  const creatorQuote = net - lpQuote;
  const price = raised === 0 ? 0 : raised / saleTokens;

  return (
    <section className="section" id="launchpad">
      <div className="wrap">
        <p className="kicker">Anti-pump.fun fair launchpad</p>
        <h2>One window. One clearing price. Then the decay curve.</h2>
        <p className="lede">
          Deposits land during a fixed batch. Settlement charges a transparent {LAUNCH_FEE_BPS / 100}%
          fee on raised proceeds, hard-capped at {LAUNCH_FEE_CAP_BPS / 100}%. Liquidity locks. Creator
          tokens vest. After launch, the anti-PvP exit fee decays with hold time.
        </p>

        <div className="tabs" style={{ marginTop: 20 }}>
          {(
            [
              ["deposit", "1 · Deposit"],
              ["clear", "2 · Uniform clear"],
              ["lock", "3 · LP lock"],
              ["live", "4 · Anti-PvP curve"],
            ] as const
          ).map(([id, label]) => (
            <button
              key={id}
              type="button"
              className={phase === id ? "active" : "secondary"}
              onClick={() => setPhase(id)}
            >
              {label}
            </button>
          ))}
        </div>

        <div className="grid-2">
          <div className="card">
            {phase === "deposit" && (
              <>
                <h3>Batch deposits</h3>
                <p className="muted">Order inside the window does not change the price.</p>
                <label htmlFor="dep">Add a deposit (ETH units in this demo)</label>
                <input
                  id="dep"
                  type="range"
                  min={1}
                  max={20}
                  value={amount}
                  onChange={(e) => setAmount(Number(e.target.value))}
                />
                <div style={{ display: "flex", gap: 8, marginTop: 12 }}>
                  <button type="button" onClick={() => setDeposits((d) => [...d, amount])}>
                    Deposit {amount}
                  </button>
                  <button type="button" className="secondary" onClick={() => setDeposits([])}>
                    Reset
                  </button>
                </div>
                <ul>
                  {deposits.map((d, i) => (
                    <li key={`${d}-${i}`}>Participant {i + 1}: {d}</li>
                  ))}
                </ul>
              </>
            )}
            {phase === "clear" && (
              <>
                <h3>Uniform clearing</h3>
                <p className="stat">{price.toExponential(3)}</p>
                <p className="muted">Quote per sale token. Every participant pays this same price.</p>
                <table>
                  <tbody>
                    <tr>
                      <td>Raised</td>
                      <td>{raised}</td>
                    </tr>
                    <tr>
                      <td>Protocol fee 1.5%</td>
                      <td>{fee.toFixed(4)}</td>
                    </tr>
                    <tr>
                      <td>Net proceeds</td>
                      <td>{net.toFixed(4)}</td>
                    </tr>
                  </tbody>
                </table>
              </>
            )}
            {phase === "lock" && (
              <>
                <h3>LP lock and creator vest</h3>
                <p>Settlement seeds a volatile pool with 70% of net quote plus LP inventory, then locks the LP tokens. The locker has no withdraw path.</p>
                <p>Creator proceeds and creator tokens vest. Nothing unlocks at settlement.</p>
              </>
            )}
            {phase === "live" && (
              <>
                <h3>Live anti-PvP decay</h3>
                <table>
                  <tbody>
                    <tr>
                      <td>Held under 24 hours</td>
                      <td>25%</td>
                    </tr>
                    <tr>
                      <td>Held 1–7 days</td>
                      <td>15%</td>
                    </tr>
                    <tr>
                      <td>Held 7–30 days</td>
                      <td>5%</td>
                    </tr>
                    <tr>
                      <td>Held 30+ days</td>
                      <td>0%</td>
                    </tr>
                  </tbody>
                </table>
              </>
            )}
          </div>

          <div className="card">
            <h3>Settlement split</h3>
            <table>
              <tbody>
                <tr>
                  <td>Participants</td>
                  <td>{deposits.length}</td>
                </tr>
                <tr>
                  <td>Total raised</td>
                  <td>{raised}</td>
                </tr>
                <tr>
                  <td>Treasury fee (1.5%, cap 2%)</td>
                  <td>{fee.toFixed(4)}</td>
                </tr>
                <tr>
                  <td>Locked LP quote (70% of net)</td>
                  <td>{lpQuote.toFixed(4)}</td>
                </tr>
                <tr>
                  <td>Creator proceeds, vested</td>
                  <td>{creatorQuote.toFixed(4)}</td>
                </tr>
                <tr>
                  <td>PvP penalties in this fee</td>
                  <td>0, routed only to stakers and liquidity</td>
                </tr>
              </tbody>
            </table>
            <p className="muted" style={{ marginTop: 12 }}>
              Treasury controller: <span className="mono">{FOUNDER}</span>
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}

function Litepaper() {
  return (
    <section className="section" id="litepaper">
      <div className="wrap">
        <p className="kicker">Litepaper and chain specs</p>
        <h2>Chain ID {CHAIN_ID}. Native token TRUCE.</h2>
        <div className="grid-3" style={{ marginTop: 20 }}>
          <article className="card">
            <h3>Token</h3>
            <p className="muted">
              ERC-20 Truce / TRUCE. Fixed supply 1,000,000,000. No mint after construction. Weighted
              acquisition time is stored per wallet.
            </p>
          </article>
          <article className="card">
            <h3>Anti-PvP</h3>
            <p className="muted">
              AMM exits pay 25% / 15% / 5% / 0% by hold time. 70% of penalties go to conviction
              staking, 30% to protocol-owned liquidity, 0% to the treasury.
            </p>
          </article>
          <article className="card">
            <h3>Quantum guard</h3>
            <p className="muted">
              QuantumGuard verifies keccak256 Winternitz one-time commitments. Chain 77701 roadmap:
              ERC-4337 post-quantum accounts and NIST ML-DSA verification at precompile 0x0100.
            </p>
          </article>
          <article className="card">
            <h3>AI sentinel</h3>
            <p className="muted">
              AISentinelRegistry stores launch risk scores, flags sybil clusters, and can propose
              launch-window changes only inside hard caps. It cannot move user funds.
            </p>
          </article>
          <article className="card">
            <h3>Launch fee</h3>
            <p className="muted">
              Fair launches pay 1.5% of settled proceeds to ProtocolTreasury. The fee cannot exceed
              2%. Founder vesting is independent of that fee.
            </p>
          </article>
        </div>

        <div className="card" style={{ marginTop: 16 }}>
          <h3>Launch window</h3>
          <p className="muted">
            For the first hour of trading, each buy is capped at 2,500,000 TRUCE and each wallet at
            5,000,000 TRUCE. Genesis and devnet config live in <span className="mono">/chain</span>.
          </p>
          <h3>Community</h3>
          <p className="muted">
            The official site is{" "}
            <a href={SITE_URL}>{SITE_URL}</a>. Community channels are Discord, X {X_HANDLE}, and
            Bluesky. Docs are on this page.
          </p>
          <p style={{ marginTop: 14, display: "flex", gap: 10, flexWrap: "wrap" }}>
            <a className="btn" href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              Open Discord
            </a>
            <a className="btn secondary" href={X_URL} target="_blank" rel="noopener noreferrer">
              Follow {X_HANDLE}
            </a>
            <a className="btn secondary" href={BLUESKY_URL} target="_blank" rel="noopener noreferrer">
              Follow on Bluesky
            </a>
          </p>
          <p className="mono" style={{ marginTop: 12 }}>
            <a href={SITE_URL}>{SITE_URL}</a>
          </p>
          <p className="mono" style={{ marginTop: 12 }}>
            <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              {DISCORD_URL}
            </a>
          </p>
          <p className="mono" style={{ marginTop: 12 }}>
            <a href={X_URL} target="_blank" rel="noopener noreferrer">
              {X_URL}
            </a>
          </p>
          <p className="mono" style={{ marginTop: 12 }}>
            <a href={BLUESKY_URL} target="_blank" rel="noopener noreferrer">
              {BLUESKY_URL}
            </a>
          </p>
        </div>
      </div>
    </section>
  );
}
