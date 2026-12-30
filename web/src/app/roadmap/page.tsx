import type { Metadata } from "next";
import { SiteShell } from "@/components/SiteShell";

export const metadata: Metadata = {
  title: "Roadmap — Truce ($TRUCE)",
  description: "Truce roadmap from testnet through the Chain ID 77701 appchain.",
  alternates: { canonical: "https://truce.live/roadmap/" },
  openGraph: { url: "https://truce.live/roadmap/" },
};

const PHASES = [
  {
    name: "Contracts and public site",
    status: "Done",
    body: "The token, anti-PvP controller, founder vault, fair-launch factory, QuantumGuard, and public site are in the repository. GitHub Pages serves https://truce.live. This is still pre-launch.",
  },
  {
    name: "Liquidity graduation and Aerodrome classic",
    status: "In the codebase",
    body: "Fair-launch settlement now seeds a volatile pool and locks the LP tokens. The first DEX target is Aerodrome classic on Base, because Uniswap v3 does not support the fee-on-transfer exit penalty. No mainnet pool is live.",
  },
  {
    name: "Testnet",
    status: "Live on Base Sepolia",
    body: "The suite is deployed and verified on Base Sepolia, chain 84532. A test launch seeded a mock pool, locked LP for 365 days, and a sell about 2 seconds after buying paid the 25% penalty. This is TESTNET, not mainnet, and not audited. A FairLaunchFactory auction has not been run on testnet yet.",
  },
  {
    name: "Audit",
    status: "Not started",
    body: "Independent review of the token, anti-PvP controller, founder vault, fair-launch factory, LP locker, Aerodrome adapter, QuantumGuard, and AISentinelRegistry before any mainnet value moves.",
  },
  {
    name: "Mainnet fair launch",
    status: "Not started",
    body: "Open the community fair launch at one clearing price, lock liquidity, and start the decaying sell penalty. Early dumps fund conviction stakers and protocol liquidity. No token is live or for sale.",
  },
  {
    name: "Chain ID 77701",
    status: "Roadmap",
    body: "Launch the Truce L2 appchain with native TRUCE, ERC-4337 post-quantum accounts, and a NIST ML-DSA signature verification precompile at 0x0100.",
  },
];

export default function RoadmapPage() {
  return (
    <SiteShell>
      <main className="wrap page-main">
        <p className="kicker">Roadmap</p>
        <h1>Testnet, audit, fair launch, then the appchain.</h1>
        <p className="lede">
          Pre-launch. No token is live or for sale. Not financial advice. Each phase keeps the same
          rules: one founder wallet, no early vest, and penalties that do not pay the team.
        </p>
        <ol className="phase-list">
          {PHASES.map((phase, index) => (
            <li key={phase.name} className="card">
              <p className="kicker">
                Phase {index + 1} · {phase.status}
              </p>
              <h2>{phase.name}</h2>
              <p className="muted">{phase.body}</p>
            </li>
          ))}
        </ol>
      </main>
    </SiteShell>
  );
}
