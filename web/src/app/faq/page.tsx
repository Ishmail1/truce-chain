import type { Metadata } from "next";
import { SiteShell } from "@/components/SiteShell";
import { BLUESKY_URL, DISCORD_URL, FOUNDER, SITE_URL, X_URL } from "@/lib/protocol";

export const metadata: Metadata = {
  title: "FAQ — Truce ($TRUCE)",
  description: "Answers about Truce penalties, founder vesting, quantum resistance, and AI modules.",
  alternates: { canonical: "https://truce.live/faq/" },
  openGraph: { url: "https://truce.live/faq/" },
};

const FAQS = [
  {
    q: "What is Truce?",
    a: "Truce ($TRUCE) is an anti-PvP launch protocol. Fair launches clear at one price, graduation seeds a pool and locks LP tokens, and early sells into a registered pool pay a decaying penalty. The project is pre-launch. A Base Sepolia testnet deployment is live. That is not mainnet. No token is for sale.",
  },
  {
    q: "How does the penalty work?",
    a: "A sell into a registered pool pays 25% if the tokens were held under 24 hours, 15% from 1 to 7 days, 5% from 7 to 30 days, and 0% after 30 days. 70% of the penalty goes to conviction stakers and 30% to protocol-owned liquidity. The dev share is zero.",
  },
  {
    q: "Why is this anti-pump.fun?",
    a: "Pump-style launches reward the first wallet out and leave later buyers holding the dump. Truce batches deposits at one clearing price and taxes the early exit, so speed is no longer the winning trade.",
  },
  {
    q: "Is the founder allocation locked?",
    a: `Yes. 150,000,000 TRUCE sit in FounderTimeLock for ${FOUNDER}. The cliff is 180 days. After that, the allocation unlocks linearly over 730 days. There is no early withdraw and no admin override.`,
  },
  {
    q: "Is Truce quantum resistant?",
    a: "QuantumGuard is live as a hash-based secondary guard using keccak256 Winternitz commitments. Chain ID 77701 is planned to add ERC-4337 post-quantum accounts and a NIST ML-DSA precompile at 0x0100. That precompile is a roadmap item.",
  },
  {
    q: "Which DEX does Truce use?",
    a: "The first DEX target is Aerodrome classic volatile pools on Base. Uniswap v3 is not used because concentrated-liquidity accounting does not support the fee-on-transfer exit penalty. Wallet sells into the registered pool still pay the penalty. Liquidity adds and removes go through the adapter so those transfers are not treated as sells.",
  },
  {
    q: "How is AI used?",
    a: "AISentinelRegistry records launch risk scores from 0 to 100 and blocks a launch above 40, or when the audit flags a honeypot, hidden mint, or rug hook. It can flag sybil clusters and propose launch-window changes only inside hard caps. It cannot move user funds.",
  },
];

export default function FaqPage() {
  return (
    <SiteShell>
      <main className="wrap page-main">
        <p className="kicker">FAQ</p>
        <h1>Straight answers before any launch.</h1>
        <div className="faq-list">
          {FAQS.map((item) => (
            <article key={item.q} className="card">
              <h2>{item.q}</h2>
              <p className="muted">
                {item.a.includes(FOUNDER) ? (
                  <>
                    {item.a.split(FOUNDER)[0]}
                    <span className="mono">{FOUNDER}</span>
                    {item.a.split(FOUNDER)[1]}
                  </>
                ) : (
                  item.a
                )}
              </p>
            </article>
          ))}
          <article className="card">
            <h2>Risk disclaimer</h2>
            <p className="muted">
              Truce contracts, the launchpad demo, and this site are experimental. Token launches can
              lose all value. Smart contracts can fail. This is not financial advice, an offer to sell
              tokens, or a promise of profit. The official site is{" "}
              <a href={SITE_URL}>{SITE_URL}</a>. Community discussion is on{" "}
              <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
                Discord
              </a>
              ,{" "}
              <a href={X_URL} target="_blank" rel="noopener noreferrer">
                X
              </a>
              , and{" "}
              <a href={BLUESKY_URL} target="_blank" rel="noopener noreferrer">
                Bluesky
              </a>
              .
            </p>
          </article>
        </div>
      </main>
    </SiteShell>
  );
}
