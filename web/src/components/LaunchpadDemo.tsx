"use client";

import { useMemo, useState } from "react";
import {
  LAUNCH_FEE_BPS,
  LAUNCH_FEE_CAP_BPS,
  feeBpsForHours,
  formatPct,
  formatTruce,
} from "@/lib/protocol";

type EthereumProvider = {
  request: (args: { method: string; params?: unknown[] }) => Promise<unknown>;
};

const SALE_TOKENS = 1_000_000;

function getProvider(): EthereumProvider | null {
  if (typeof window === "undefined") return null;
  const injected = (window as Window & { ethereum?: EthereumProvider }).ethereum;
  return injected ?? null;
}

export function LaunchpadDemo() {
  const [account, setAccount] = useState<string | null>(null);
  const [chainId, setChainId] = useState<string | null>(null);
  const [walletNote, setWalletNote] = useState("No wallet connected. The demo works without one.");

  const [buySize, setBuySize] = useState(25_000);
  const [holdAmount, setHoldAmount] = useState(6);
  const [holdUnit, setHoldUnit] = useState<"hours" | "days">("hours");

  const [deposits, setDeposits] = useState([4, 6, 2]);
  const [nextDeposit, setNextDeposit] = useState(3);

  const [risk, setRisk] = useState(18);
  const [raised, setRaised] = useState(12);

  const holdHours = holdUnit === "days" ? holdAmount * 24 : holdAmount;
  const feeBps = feeBpsForHours(holdHours);
  const penalty = (buySize * feeBps) / 10_000;
  const sellerReceives = buySize - penalty;
  const toStakers = penalty * 0.7;
  const toLiquidity = penalty * 0.3;
  const launchFee = (raised * LAUNCH_FEE_BPS) / 10_000;

  const batch = useMemo(() => {
    const total = deposits.reduce((sum, value) => sum + value, 0);
    const price = total === 0 ? 0 : total / SALE_TOKENS;
    return {
      total,
      price,
      rows: deposits.map((deposit, index) => ({
        id: index + 1,
        deposit,
        tokens: price === 0 ? 0 : deposit / price,
      })),
    };
  }, [deposits]);

  const blocked = risk > 40;

  async function connectWallet() {
    const provider = getProvider();
    if (!provider) {
      setAccount(null);
      setChainId(null);
      setWalletNote("No injected wallet found. Install MetaMask or another EIP-1193 wallet, or keep using the demo without connecting.");
      return;
    }

    try {
      const accounts = (await provider.request({ method: "eth_requestAccounts" })) as string[];
      const chain = (await provider.request({ method: "eth_chainId" })) as string;
      const next = accounts[0] ?? null;
      setAccount(next);
      setChainId(chain);
      setWalletNote(next ? "Wallet connected for display only. This demo never asks for a signature or a transaction." : "The wallet returned no account.");
    } catch {
      setWalletNote("Wallet connection was cancelled or refused. The demo is still available.");
    }
  }

  return (
    <main className="wrap page-main">
      <p className="kicker">Launchpad demo</p>
      <h1>Try the fair launch. No real funds.</h1>
      <p className="demo-banner">
        Demo only. Nothing on this page moves tokens, ETH, or any other asset. Connecting a wallet
        only reads the public address.
      </p>

      <section className="card" style={{ marginTop: 20 }}>
        <h2>Wallet</h2>
        <p className="muted">{walletNote}</p>
        <div className="demo-actions">
          <button type="button" onClick={connectWallet}>
            Connect wallet
          </button>
          {account && (
            <button
              type="button"
              className="secondary"
              onClick={() => {
                setAccount(null);
                setChainId(null);
                setWalletNote("Wallet disconnected from this demo. No transaction was sent.");
              }}
            >
              Disconnect
            </button>
          )}
        </div>
        {account && (
          <p className="mono" style={{ marginTop: 12 }}>
            {account}
            {chainId ? ` · chain ${chainId}` : ""}
          </p>
        )}
      </section>

      <section className="grid-2" style={{ marginTop: 16 }}>
        <div className="card">
          <h2>PvP penalty simulator</h2>
          <label htmlFor="buy-size">Buy size (TRUCE)</label>
          <input
            id="buy-size"
            type="number"
            min={0}
            value={buySize}
            onChange={(e) => setBuySize(Math.max(0, Number(e.target.value) || 0))}
          />
          <label htmlFor="hold-amount" style={{ marginTop: 12 }}>
            Hold time
          </label>
          <div className="demo-actions">
            <input
              id="hold-amount"
              type="number"
              min={0}
              value={holdAmount}
              onChange={(e) => setHoldAmount(Math.max(0, Number(e.target.value) || 0))}
            />
            <select
              aria-label="Hold time unit"
              value={holdUnit}
              onChange={(e) => setHoldUnit(e.target.value as "hours" | "days")}
            >
              <option value="hours">Hours</option>
              <option value="days">Days</option>
            </select>
          </div>
          <p className="stat" style={{ marginTop: 16 }}>
            {formatPct(feeBps)}
          </p>
          <p className="muted">
            Sell penalty after this hold. 25% under 24 hours, 15% from 1 to 7 days, 5% from 7 to 30
            days, and 0% after 30 days.
          </p>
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
                <td>{formatTruce(sellerReceives)} TRUCE</td>
              </tr>
              <tr>
                <td>Conviction stakers, 70%</td>
                <td>{formatTruce(toStakers)} TRUCE</td>
              </tr>
              <tr>
                <td>Protocol liquidity, 30%</td>
                <td>{formatTruce(toLiquidity)} TRUCE</td>
              </tr>
              <tr>
                <td>Dev or treasury</td>
                <td>0 TRUCE</td>
              </tr>
            </tbody>
          </table>
        </div>

        <div className="card">
          <h2>Launch fee</h2>
          <p className="muted">
            A settled fair launch pays {LAUNCH_FEE_BPS / 100}% of raised proceeds to the protocol
            treasury. The on-chain cap is {LAUNCH_FEE_CAP_BPS / 100}%. PvP penalties never enter that
            fee.
          </p>
          <label htmlFor="raised">Demo raise (ETH units)</label>
          <input
            id="raised"
            type="number"
            min={0}
            step={0.1}
            value={raised}
            onChange={(e) => setRaised(Math.max(0, Number(e.target.value) || 0))}
          />
          <table style={{ marginTop: 12 }}>
            <tbody>
              <tr>
                <td>Launch fee at 1.5%</td>
                <td>{launchFee.toFixed(4)}</td>
              </tr>
              <tr>
                <td>Hard cap</td>
                <td>2%</td>
              </tr>
              <tr>
                <td>Penalty share of this fee</td>
                <td>0</td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <section className="card" style={{ marginTop: 16 }}>
        <h2>Mock batch auction</h2>
        <p className="muted">
          Every deposit in the batch clears at one price. Order inside the window does not change
          what a participant pays. Sale inventory in this mock is {formatTruce(SALE_TOKENS)} TRUCE.
        </p>
        <label htmlFor="next-deposit" style={{ marginTop: 16 }}>
          Add a deposit
        </label>
        <div className="demo-actions">
          <input
            id="next-deposit"
            type="number"
            min={0}
            step={0.1}
            value={nextDeposit}
            onChange={(e) => setNextDeposit(Math.max(0, Number(e.target.value) || 0))}
          />
          <button
            type="button"
            onClick={() => {
              if (nextDeposit > 0) setDeposits((current) => [...current, nextDeposit]);
            }}
          >
            Add to batch
          </button>
          <button type="button" className="secondary" onClick={() => setDeposits([4, 6, 2])}>
            Reset batch
          </button>
        </div>
        <p className="stat" style={{ marginTop: 16 }}>
          {batch.price === 0 ? "—" : batch.price.toExponential(3)}
        </p>
        <p className="muted">One clearing price for every participant in this batch.</p>
        <table>
          <thead>
            <tr>
              <th>Participant</th>
              <th>Deposit</th>
              <th>Clearing price</th>
              <th>Tokens</th>
            </tr>
          </thead>
          <tbody>
            {batch.rows.map((row) => (
              <tr key={row.id}>
                <td>{row.id}</td>
                <td>{row.deposit}</td>
                <td>{batch.price === 0 ? "—" : batch.price.toExponential(3)}</td>
                <td>{formatTruce(row.tokens)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </section>

      <section className="card" style={{ marginTop: 16 }}>
        <h2>AI Sentinel risk score</h2>
        <p className="muted">
          Sample launch only. A score above 40 blocks the launch. The on-chain registry stores the
          score once and cannot move user funds.
        </p>
        <label htmlFor="launch-risk">Bytecode risk score: {risk}</label>
        <input
          id="launch-risk"
          type="range"
          min={0}
          max={100}
          value={risk}
          onChange={(e) => setRisk(Number(e.target.value))}
        />
        <p className="stat" style={{ marginTop: 16 }}>
          {blocked ? "Launch blocked" : "Launch allowed"}
        </p>
        <p className="muted">
          {blocked
            ? "This sample score is above 40, so the batch window stays closed."
            : "This sample score is 40 or lower, so the batch window can open."}
        </p>
      </section>
    </main>
  );
}
