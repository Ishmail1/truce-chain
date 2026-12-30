"use client";

import Link from "next/link";
import { useCallback, useEffect, useMemo, useState } from "react";
import { createWalletClient, custom, parseEther, type Address, type Hex } from "viem";
import { baseSepolia } from "viem/chains";
import {
  ADDR,
  auctionAbi,
  controllerAbi,
  explorerAddress,
  factoryAbi,
  formatUnits,
  founderAbi,
  lockerAbi,
  publicClient,
  shortAddr,
  stakingAbi,
  tokenAbi,
} from "@/lib/dapp/config";
import {
  connectWallet,
  discoverWallets,
  type DiscoveredWallet,
  type Eip1193Provider,
} from "@/lib/dapp/wallet";
import "./dapp.css";

type Tab = "launchpad" | "dashboard" | "penalty" | "stake" | "claim";

type AuctionRow = {
  address: Address;
  saleToken: Address;
  funded: boolean;
  settled: boolean;
  cancelled: boolean;
  totalRaised: bigint;
  depositStart: bigint;
  depositEnd: bigint;
  saleAmount: bigint;
  clearingPriceWad: bigint;
  deposit: bigint;
  claimed: boolean;
  preview: bigint;
};

type ProofFile = {
  root: string;
  claims: Record<string, { amount: string; proof: string[] }>;
};

const TABS: { id: Tab; label: string }[] = [
  { id: "launchpad", label: "Launchpad" },
  { id: "dashboard", label: "Dashboard" },
  { id: "penalty", label: "Penalty" },
  { id: "stake", label: "Stake" },
  { id: "claim", label: "Airdrop claim" },
];

export function TestnetApp() {
  const [tab, setTab] = useState<Tab>("launchpad");
  const [wallets, setWallets] = useState<DiscoveredWallet[]>([]);
  const [provider, setProvider] = useState<Eip1193Provider | null>(null);
  const [account, setAccount] = useState<Address | null>(null);
  const [status, setStatus] = useState("Connect an injected wallet to use testnet actions.");
  const [busy, setBusy] = useState(false);
  const [refreshKey, setRefreshKey] = useState(0);

  useEffect(() => {
    discoverWallets().then(setWallets).catch(() => setWallets([]));
  }, []);

  const walletClient = useMemo(() => {
    if (!provider) return null;
    return createWalletClient({ chain: baseSepolia, transport: custom(provider) });
  }, [provider]);

  async function onConnect(wallet: DiscoveredWallet) {
    setBusy(true);
    try {
      const next = await connectWallet(wallet.provider);
      setProvider(wallet.provider);
      setAccount(next as Address);
      setStatus(`Connected ${shortAddr(next)} on Base Sepolia.`);
    } catch (error) {
      setStatus(error instanceof Error ? error.message : "Wallet connection failed.");
    } finally {
      setBusy(false);
    }
  }

  const send = useCallback(
    async (label: string, run: () => Promise<Hex>) => {
      if (!walletClient || !account) {
        setStatus("Connect a wallet first.");
        return;
      }
      setBusy(true);
      try {
        const hash = await run();
        setStatus(`${label} submitted: ${hash}`);
        await publicClient.waitForTransactionReceipt({ hash });
        setStatus(`${label} confirmed.`);
        setRefreshKey((value) => value + 1);
      } catch (error) {
        setStatus(error instanceof Error ? error.message : `${label} failed.`);
      } finally {
        setBusy(false);
      }
    },
    [account, walletClient],
  );

  return (
    <div className="dapp">
      <header className="dapp-banner">
        <strong>TESTNET</strong>
        <span>Base Sepolia · chain 84532 · not mainnet · not audited · no token for sale</span>
        <Link href="/">truce.live</Link>
      </header>

      <main className="dapp-main">
        <div className="dapp-head">
          <div>
            <p className="dapp-kicker">Truce testnet app</p>
            <h1>Launch, stake, and check the sell penalty.</h1>
          </div>
          <div className="dapp-wallets">
            {account ? (
              <span className="dapp-pill">{shortAddr(account)}</span>
            ) : wallets.length === 0 ? (
              <span className="dapp-muted">No injected wallet found.</span>
            ) : (
              wallets.map((wallet) => (
                <button key={wallet.id} type="button" disabled={busy} onClick={() => onConnect(wallet)}>
                  Connect {wallet.name}
                </button>
              ))
            )}
          </div>
        </div>

        <nav className="dapp-tabs">
          {TABS.map((item) => (
            <button
              key={item.id}
              type="button"
              className={tab === item.id ? "active" : ""}
              onClick={() => setTab(item.id)}
            >
              {item.label}
            </button>
          ))}
        </nav>

        {tab === "launchpad" && (
          <Launchpad account={account} busy={busy} refreshKey={refreshKey} send={send} walletClient={walletClient} />
        )}
        {tab === "dashboard" && <Dashboard refreshKey={refreshKey} />}
        {tab === "penalty" && <Penalty account={account} />}
        {tab === "stake" && (
          <Stake account={account} busy={busy} refreshKey={refreshKey} send={send} walletClient={walletClient} />
        )}
        {tab === "claim" && <Claim account={account} />}

        <TestnetBadge account={account} refreshKey={refreshKey} />

        <p className="dapp-status">{status}</p>
        <p className="dapp-muted">
          Not audited. Testnet contracts can change or be redeployed. This is not financial advice.
        </p>
      </main>
    </div>
  );
}

function Launchpad({
  account,
  busy,
  refreshKey,
  send,
  walletClient,
}: {
  account: Address | null;
  busy: boolean;
  refreshKey: number;
  send: (label: string, run: () => Promise<Hex>) => Promise<void>;
  walletClient: ReturnType<typeof createWalletClient> | null;
}) {
  const [rows, setRows] = useState<AuctionRow[]>([]);
  const [amount, setAmount] = useState("0.001");
  const [error, setError] = useState("");

  useEffect(() => {
    let cancelled = false;
    loadAuctions(account)
      .then((next) => {
        if (!cancelled) {
          setRows(next);
          setError("");
        }
      })
      .catch((err) => {
        if (!cancelled) setError(err instanceof Error ? err.message : "Could not load auctions.");
      });
    return () => {
      cancelled = true;
    };
  }, [account, refreshKey]);

  return (
    <section className="dapp-card">
      <h2>Launchpad</h2>
      <p className="dapp-muted">
        Auctions are read from FairLaunchFactory{" "}
        <a href={explorerAddress(ADDR.factory)}>{shortAddr(ADDR.factory)}</a>. Deposit ETH during the
        window, settle after it ends, then claim the uniform clearing allocation.
      </p>
      {error && <p className="dapp-error">{error}</p>}
      {rows.length === 0 && !error && <p>No auctions found yet.</p>}
      {rows.map((row) => {
        const now = BigInt(Math.floor(Date.now() / 1000));
        const open = row.funded && !row.cancelled && now >= row.depositStart && now < row.depositEnd;
        const ended = now >= row.depositEnd;
        return (
          <article key={row.address} className="dapp-auction">
            <h3>
              <a href={explorerAddress(row.address)}>{shortAddr(row.address)}</a>
            </h3>
            <p>
              {row.cancelled ? "Cancelled" : row.settled ? "Settled" : open ? "Deposit open" : ended ? "Ended" : "Pending"}
              {" · "}
              raised {formatUnits(row.totalRaised)} ETH
              {" · "}
              {timeLeft(row.depositEnd)}
            </p>
            <p className="dapp-muted">
              Sale {formatUnits(row.saleAmount)} tokens · clearing{" "}
              {row.settled ? `${formatUnits(row.clearingPriceWad, 18)} ETH per token` : "after settlement"}
              {account ? ` · your deposit ${formatUnits(row.deposit)} ETH` : ""}
            </p>
            <div className="dapp-actions">
              <input value={amount} onChange={(event) => setAmount(event.target.value)} />
              <button
                type="button"
                disabled={busy || !open || !walletClient || !account}
                onClick={() =>
                  send("Deposit", () =>
                    walletClient!.writeContract({
                      chain: baseSepolia,
                      account: account!,
                      address: row.address,
                      abi: auctionAbi,
                      functionName: "deposit",
                      value: parseEther(amount || "0"),
                    }),
                  )
                }
              >
                Deposit ETH
              </button>
              <button
                type="button"
                disabled={busy || !ended || row.settled || row.cancelled || !walletClient || !account}
                onClick={() =>
                  send("Settle", () =>
                    walletClient!.writeContract({
                      chain: baseSepolia,
                      account: account!,
                      address: row.address,
                      abi: auctionAbi,
                      functionName: "settle",
                    }),
                  )
                }
              >
                Settle
              </button>
              <button
                type="button"
                disabled={busy || !row.settled || row.claimed || row.deposit === 0n || !walletClient || !account}
                onClick={() =>
                  send("Claim", () =>
                    walletClient!.writeContract({
                      chain: baseSepolia,
                      account: account!,
                      address: row.address,
                      abi: auctionAbi,
                      functionName: "claim",
                    }),
                  )
                }
              >
                Claim {row.preview > 0n ? formatUnits(row.preview) : ""}
              </button>
            </div>
          </article>
        );
      })}
    </section>
  );
}

function Dashboard({ refreshKey }: { refreshKey: number }) {
  const [data, setData] = useState<Record<string, string> | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let cancelled = false;
    loadDashboard()
      .then((next) => {
        if (!cancelled) setData(next);
      })
      .catch((err) => {
        if (!cancelled) setError(err instanceof Error ? err.message : "Dashboard read failed.");
      });
    return () => {
      cancelled = true;
    };
  }, [refreshKey]);

  if (error) return <p className="dapp-error">{error}</p>;
  if (!data) return <p>Reading testnet contracts…</p>;

  const rows = [
    ["Total supply", data.supply, ADDR.token],
    ["Founder vault", data.founderBal, ADDR.founderLock],
    ["Staking pool", data.stakingBal, ADDR.staking],
    ["Protocol-owned liquidity", data.polBal, ADDR.pol],
    ["Locker TRUCE", data.lockerBal, ADDR.locker],
    ["Locked LP", data.lockedLp, ADDR.locker],
    ["Founder vested", data.vested, ADDR.founderLock],
    ["Founder releasable", data.releasable, ADDR.founderLock],
    ["Founder released", data.released, ADDR.founderLock],
  ] as const;

  return (
    <section className="dapp-card">
      <h2>Token dashboard</h2>
      <p className="dapp-muted">Live Base Sepolia reads. Links open Blockscout.</p>
      <table>
        <tbody>
          {rows.map(([label, value, address]) => (
            <tr key={label}>
              <td>{label}</td>
              <td>{value}</td>
              <td>
                <a href={explorerAddress(address)}>{shortAddr(address)}</a>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      <p className="dapp-muted">
        Genesis split: community 45%, liquidity 20%, founder vault 15%, staking 10%, public goods 10%.
        Founder cliff ends {data.cliff}. Vesting ends {data.vestEnd}.
      </p>
    </section>
  );
}

function Penalty({ account }: { account: Address | null }) {
  const [input, setInput] = useState("");
  const [result, setResult] = useState("");

  async function check(address: string) {
    if (!/^0x[0-9a-fA-F]{40}$/.test(address)) {
      setResult("Enter a 0x address.");
      return;
    }
    const who = address as Address;
    const [bps, held, exempt] = await Promise.all([
      publicClient.readContract({ address: ADDR.controller, abi: controllerAbi, functionName: "feeBpsFor", args: [who] }),
      publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "holdDuration", args: [who] }),
      publicClient.readContract({ address: ADDR.controller, abi: controllerAbi, functionName: "isExempt", args: [who] }),
    ]);
    const tier = exempt
      ? "exempt, no sell penalty"
      : bps === 2500n
        ? "25% · held under 24 hours"
        : bps === 1500n
          ? "15% · held 1 to 7 days"
          : bps === 500n
            ? "5% · held 7 to 30 days"
            : "0% · held 30 days or more";
    setResult(`${tier}. Hold duration ${held.toString()} seconds. Controller fee ${bps.toString()} bps.`);
  }

  return (
    <section className="dapp-card">
      <h2>Penalty checker</h2>
      <p className="dapp-muted">Reads AntiPvPController.feeBpsFor for the address. Wallet-to-wallet transfers are not taxed.</p>
      <div className="dapp-actions">
        <input
          value={input}
          placeholder={account ?? "0x…"}
          onChange={(event) => setInput(event.target.value)}
        />
        <button type="button" onClick={() => check(input || account || "")}>
          Check tier
        </button>
        {account && (
          <button type="button" onClick={() => check(account)}>
            Use connected wallet
          </button>
        )}
      </div>
      {result && <p>{result}</p>}
    </section>
  );
}

function Stake({
  account,
  busy,
  refreshKey,
  send,
  walletClient,
}: {
  account: Address | null;
  busy: boolean;
  refreshKey: number;
  send: (label: string, run: () => Promise<Hex>) => Promise<void>;
  walletClient: ReturnType<typeof createWalletClient> | null;
}) {
  const [amount, setAmount] = useState("1");
  const [info, setInfo] = useState("Connect a wallet to see your stake.");

  useEffect(() => {
    if (!account) return;
    Promise.all([
      publicClient.readContract({ address: ADDR.staking, abi: stakingAbi, functionName: "positions", args: [account] }),
      publicClient.readContract({ address: ADDR.staking, abi: stakingAbi, functionName: "pendingRewards", args: [account] }),
      publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "balanceOf", args: [account] }),
    ]).then(([position, pending, balance]) => {
      setInfo(
        `Wallet ${formatUnits(balance)} TRUCE · staked ${formatUnits(position[0])} · pending ${formatUnits(pending)}`,
      );
    });
  }, [account, refreshKey]);

  async function approveAndStake() {
    if (!walletClient || !account) return;
    const value = parseEther(amount || "0");
    await send("Approve", () =>
      walletClient.writeContract({
                      chain: baseSepolia,
        account,
        address: ADDR.token,
        abi: tokenAbi,
        functionName: "approve",
        args: [ADDR.staking, value],
      }),
    );
    await send("Stake", () =>
      walletClient.writeContract({
                      chain: baseSepolia,
        account,
        address: ADDR.staking,
        abi: stakingAbi,
        functionName: "stake",
        args: [value],
      }),
    );
  }

  return (
    <section className="dapp-card">
      <h2>Conviction staking</h2>
      <p className="dapp-muted">
        Stake and unstake TRUCE on{" "}
        <a href={explorerAddress(ADDR.staking)}>{shortAddr(ADDR.staking)}</a>. Approve first, then stake.
      </p>
      <p>{info}</p>
      <div className="dapp-actions">
        <input value={amount} onChange={(event) => setAmount(event.target.value)} />
        <button type="button" disabled={busy || !account} onClick={approveAndStake}>
          Approve and stake
        </button>
        <button
          type="button"
          disabled={busy || !account || !walletClient}
          onClick={() =>
            send("Unstake", () =>
              walletClient!.writeContract({
                      chain: baseSepolia,
                account: account!,
                address: ADDR.staking,
                abi: stakingAbi,
                functionName: "unstake",
                args: [parseEther(amount || "0")],
              }),
            )
          }
        >
          Unstake
        </button>
        <button
          type="button"
          disabled={busy || !account || !walletClient}
          onClick={() =>
            send("Claim rewards", () =>
              walletClient!.writeContract({
                      chain: baseSepolia,
                account: account!,
                address: ADDR.staking,
                abi: stakingAbi,
                functionName: "claim",
              }),
            )
          }
        >
          Claim rewards
        </button>
      </div>
    </section>
  );
}

function TestnetBadge({ account, refreshKey }: { account: Address | null; refreshKey: number }) {
  const [badge, setBadge] = useState("");

  useEffect(() => {
    if (!account) {
      setBadge("");
      return;
    }
    let cancelled = false;
    loadAuctions(account)
      .then((rows) => {
        if (cancelled) return;
        const deposited = rows.some((row) => row.deposit > 0n);
        const claimed = rows.some((row) => row.claimed);
        if (deposited || claimed) {
          const parts = [];
          if (deposited) parts.push("deposited");
          if (claimed) parts.push("claimed");
          setBadge(`You've used the testnet: ${parts.join(" and ")} in a testnet auction.`);
        } else {
          setBadge("No testnet auction deposit or claim found for this wallet yet.");
        }
      })
      .catch(() => {
        if (!cancelled) setBadge("Could not check testnet auction activity.");
      });
    return () => {
      cancelled = true;
    };
  }, [account, refreshKey]);

  if (!badge) return null;
  return <p className="dapp-pill">{badge}</p>;
}

function Claim({ account }: { account: Address | null }) {
  const [proofs, setProofs] = useState<ProofFile | null>(null);
  const [message, setMessage] = useState("Load a proofs JSON built by scripts/build-merkle.mjs.");

  function onFile(file: File | undefined) {
    if (!file) return;
    file.text().then((text) => {
      const parsed = JSON.parse(text) as ProofFile;
      setProofs(parsed);
      setMessage(`Loaded root ${parsed.root}.`);
    });
  }

  const entry = account && proofs ? proofs.claims[account.toLowerCase()] : undefined;

  return (
    <section className="dapp-card">
      <h2>Airdrop claim</h2>
      <p className="dapp-muted">
        The Merkle airdrop contract is not deployed. You can still load a proofs file and see whether
        the connected wallet is on the list. Claiming stays disabled until an owner publishes a
        contract address.
      </p>
      <input type="file" accept="application/json" onChange={(event) => onFile(event.target.files?.[0])} />
      <p>{message}</p>
      {account && proofs && (
        <p>
          {entry
            ? `This wallet is on the list for ${formatUnits(BigInt(entry.amount))} tokens.`
            : "This wallet is not in the loaded proofs file."}
        </p>
      )}
      <button type="button" disabled>
        Claim unavailable until the airdrop is deployed
      </button>
    </section>
  );
}

async function loadAuctions(account: Address | null): Promise<AuctionRow[]> {
  const addresses: Address[] = [];
  try {
    const logs = await publicClient.getLogs({
      address: ADDR.factory,
      event: factoryAbi[0],
      fromBlock: 78537336n,
      toBlock: "latest",
    });
    for (const log of logs) {
      if (log.args.auction) addresses.push(log.args.auction);
    }
  } catch {
    // Public RPC log queries can fail; the factory index below is the fallback.
  }

  if (addresses.length === 0) {
    const count = await publicClient.readContract({
      address: ADDR.factory,
      abi: factoryAbi,
      functionName: "auctionCount",
    });
    for (let i = 0; i < Number(count); i++) {
      addresses.push(
        await publicClient.readContract({
          address: ADDR.factory,
          abi: factoryAbi,
          functionName: "auctions",
          args: [BigInt(i)],
        }),
      );
    }
  }

  const rows: AuctionRow[] = [];
  for (const address of addresses) {
    const [
      saleToken,
      funded,
      settled,
      cancelled,
      totalRaised,
      depositStart,
      depositEnd,
      saleAmount,
      clearingPriceWad,
    ] = await Promise.all([
      publicClient.readContract({ address, abi: auctionAbi, functionName: "saleToken" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "funded" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "settled" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "cancelled" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "totalRaised" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "depositStart" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "depositEnd" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "saleAmount" }),
      publicClient.readContract({ address, abi: auctionAbi, functionName: "clearingPriceWad" }),
    ]);
    let deposit = 0n;
    let claimed = false;
    let preview = 0n;
    if (account) {
      [deposit, claimed, preview] = await Promise.all([
        publicClient.readContract({ address, abi: auctionAbi, functionName: "deposits", args: [account] }),
        publicClient.readContract({ address, abi: auctionAbi, functionName: "claimed", args: [account] }),
        publicClient.readContract({ address, abi: auctionAbi, functionName: "previewClaim", args: [account] }),
      ]);
    }
    rows.push({
      address,
      saleToken,
      funded,
      settled,
      cancelled,
      totalRaised,
      depositStart,
      depositEnd,
      saleAmount,
      clearingPriceWad,
      deposit,
      claimed,
      preview,
    });
  }
  return rows;
}

async function loadDashboard() {
  const [
    supply,
    founderBal,
    stakingBal,
    polBal,
    lockerBal,
    lockedLp,
    vested,
    releasable,
    released,
    cliff,
    vestEnd,
  ] = await Promise.all([
    publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "totalSupply" }),
    publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "balanceOf", args: [ADDR.founderLock] }),
    publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "balanceOf", args: [ADDR.staking] }),
    publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "balanceOf", args: [ADDR.pol] }),
    publicClient.readContract({ address: ADDR.token, abi: tokenAbi, functionName: "balanceOf", args: [ADDR.locker] }),
    publicClient.readContract({ address: ADDR.locker, abi: lockerAbi, functionName: "lockedLp", args: [ADDR.token] }),
    publicClient.readContract({ address: ADDR.founderLock, abi: founderAbi, functionName: "vestedAmount" }),
    publicClient.readContract({ address: ADDR.founderLock, abi: founderAbi, functionName: "releasable" }),
    publicClient.readContract({ address: ADDR.founderLock, abi: founderAbi, functionName: "released" }),
    publicClient.readContract({ address: ADDR.founderLock, abi: founderAbi, functionName: "cliffEnd" }),
    publicClient.readContract({ address: ADDR.founderLock, abi: founderAbi, functionName: "vestingEnd" }),
  ]);

  return {
    supply: `${formatUnits(supply)} TRUCE`,
    founderBal: `${formatUnits(founderBal)} TRUCE`,
    stakingBal: `${formatUnits(stakingBal)} TRUCE`,
    polBal: `${formatUnits(polBal)} TRUCE`,
    lockerBal: `${formatUnits(lockerBal)} TRUCE`,
    lockedLp: formatUnits(lockedLp),
    vested: `${formatUnits(vested)} TRUCE`,
    releasable: `${formatUnits(releasable)} TRUCE`,
    released: `${formatUnits(released)} TRUCE`,
    cliff: new Date(Number(cliff) * 1000).toISOString(),
    vestEnd: new Date(Number(vestEnd) * 1000).toISOString(),
  };
}

function timeLeft(end: bigint) {
  const seconds = Number(end) - Math.floor(Date.now() / 1000);
  if (seconds <= 0) return "window ended";
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  return `${hours}h ${minutes}m left`;
}
