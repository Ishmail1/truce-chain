import Link from "next/link";
import { Logo } from "@/components/Logo";
import { BLUESKY_URL, DISCORD_URL, FOUNDER, SITE_HOST, SITE_URL, X_URL } from "@/lib/protocol";

const NAV = [
  { href: "/#testnet", label: "Testnet" },
  { href: "/#manifesto", label: "Manifesto" },
  { href: "/#simulator", label: "Simulator" },
  { href: "/#vault", label: "Vault" },
  { href: "/launchpad/", label: "Launchpad" },
  { href: "/app/", label: "Launch app" },
  { href: "/airdrop/", label: "Airdrop" },
  { href: "/#quantum", label: "Quantum" },
  { href: "/#sentinel", label: "Sentinel" },
  { href: "/roadmap/", label: "Roadmap" },
  { href: "/faq/", label: "FAQ" },
  { href: "/#litepaper", label: "Litepaper" },
];

export function SiteShell({ children }: { children: React.ReactNode }) {
  return (
    <>
      <header className="nav">
        <div className="wrap nav-inner">
          <Link href="/" aria-label="Truce home">
            <Logo compact />
          </Link>
          <nav className="nav-links">
            {NAV.map((item) => (
              <a key={item.href} href={item.href}>
                {item.label}
              </a>
            ))}
            <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              Discord
            </a>
            <a href={X_URL} target="_blank" rel="noopener noreferrer">
              X
            </a>
            <a href={BLUESKY_URL} target="_blank" rel="noopener noreferrer">
              Bluesky
            </a>
            <a href={SITE_URL}>{SITE_HOST}</a>
          </nav>
        </div>
      </header>
      {children}
      <footer className="footer">
        <div className="wrap">
          <Logo compact />
          <p>
            Pre-launch protocol demo for Truce ($TRUCE). Base Sepolia testnet only. Not mainnet. Not audited. No token is for sale. Not financial advice.
            Official site <a href={SITE_URL}>{SITE_URL}</a>. Founder vault beneficiary{" "}
            <span className="mono">{FOUNDER}</span>.
          </p>
          <p className="footer-links">
            <a href="/launchpad/">Launchpad demo</a>
            <a href="/roadmap/">Roadmap</a>
            <a href="/faq/">FAQ</a>
            <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              Discord
            </a>
            <a href={X_URL} target="_blank" rel="noopener noreferrer">
              X
            </a>
            <a href={BLUESKY_URL} target="_blank" rel="noopener noreferrer">
              Bluesky
            </a>
          </p>
          <p>
            <a className="btn" href={DISCORD_URL} target="_blank" rel="noopener noreferrer">
              Join the official Discord
            </a>
          </p>
        </div>
      </footer>
    </>
  );
}
