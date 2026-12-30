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
    name: "Testnet",
    body: "Deploy the contract suite to Base Sepolia, open the public demo on truce.live, and keep founder vesting, the launch-fee cap, and the penalty split unchanged.",
  },
  {
    name: "Audit",
    body: "Independent review of the token, anti-PvP controller, founder vault, fair-launch factory, QuantumGuard, and AISentinelRegistry before any mainnet value moves.",
  },
  {
    name: "Mainnet fair launch",
    body: "Open the community fair launch at one clearing price, lock liquidity, and start the decaying sell penalty. Early dumps fund conviction stakers and protocol liquidity.",
  },
  {
    name: "Chain ID 77701",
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
          Each phase keeps the same rules: one founder wallet, no early vest, and penalties that do
          not pay the team.
        </p>
        <ol className="phase-list">
          {PHASES.map((phase, index) => (
            <li key={phase.name} className="card">
              <p className="kicker">Phase {index + 1}</p>
              <h2>{phase.name}</h2>
              <p className="muted">{phase.body}</p>
            </li>
          ))}
        </ol>
      </main>
    </SiteShell>
  );
}
