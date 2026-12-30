import type { Metadata } from "next";
import Link from "next/link";
import { SiteShell } from "@/components/SiteShell";
import { DISCORD_URL, X_HANDLE, X_URL } from "@/lib/protocol";

export const metadata: Metadata = {
  title: "Airdrop list — Truce",
  description: "How to join the Truce airdrop list. Pre-launch. No token is live or for sale.",
  alternates: { canonical: "https://truce.live/airdrop/" },
  openGraph: { url: "https://truce.live/airdrop/" },
};

export default function AirdropPage() {
  return (
    <SiteShell>
      <main className="page-main">
        <p className="eyebrow">Community</p>
        <h1>Airdrop list</h1>
        <p className="lede">
          Truce is pre-launch. No token is live or for sale. This page explains who can ask to be
          considered. It is not a claim page and not financial advice.
        </p>

        <section className="card" style={{ marginTop: 24 }}>
          <h2>Who can qualify</h2>
          <ul>
            <li>Early Discord community members.</li>
            <li>
              People following the official X account{" "}
              <a href={X_URL}>{X_HANDLE}</a>.
            </li>
            <li>Wallets that used the Base Sepolia testnet, including a fair-launch deposit or claim.</li>
          </ul>
        </section>

        <section className="card" style={{ marginTop: 16 }}>
          <h2>How to submit a wallet</h2>
          <p>
            The site is static, so there is no sign-up form here. Join Discord and post your wallet
            address in the <strong>#airdrop</strong> channel.
          </p>
          <p>
            <a className="btn btn-primary" href={DISCORD_URL}>
              Open Discord
            </a>
          </p>
        </section>

        <section className="card" style={{ marginTop: 16 }}>
          <h2>Testnet badge</h2>
          <p>
            Connect a wallet in the testnet app. If that wallet deposited or claimed in a testnet
            auction, the app shows a “you’ve used the testnet” badge.
          </p>
          <p>
            <Link href="/app/">Open the testnet app</Link>
          </p>
        </section>
      </main>
    </SiteShell>
  );
}
