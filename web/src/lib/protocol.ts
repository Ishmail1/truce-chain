export const FOUNDER = "0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6";
export const DISCORD_URL = "https://discord.gg/JRpGhKEEu2";
export const SITE_URL = "https://truce.live";
export const SITE_HOST = "truce.live";
export const CHAIN_ID = 77701;
export const LAUNCH_FEE_BPS = 150;
export const LAUNCH_FEE_CAP_BPS = 200;

export const ALLOCATIONS = [
  { label: "Community & Fair Launch Pool", pct: 45, amount: "450,000,000" },
  { label: "Liquidity & Ecosystem", pct: 20, amount: "200,000,000" },
  { label: "Founder Time-Lock Vault", pct: 15, amount: "150,000,000" },
  { label: "Conviction Staking Rewards", pct: 10, amount: "100,000,000" },
  { label: "Public Goods & Grants", pct: 10, amount: "100,000,000" },
] as const;

export function feeBpsForHours(hours: number): number {
  if (hours < 24) return 2500;
  if (hours < 24 * 7) return 1500;
  if (hours < 24 * 30) return 500;
  return 0;
}

export function formatTruce(n: number): string {
  return new Intl.NumberFormat("en-US", { maximumFractionDigits: 2 }).format(n);
}

export function formatPct(bps: number): string {
  return `${(bps / 100).toFixed(bps % 100 === 0 ? 0 : 1)}%`;
}

export function vestedFounder(day: number): number {
  const allocation = 150_000_000;
  if (day < 180) return 0;
  if (day >= 180 + 730) return allocation;
  return (allocation * (day - 180)) / 730;
}
