export const FOUNDER = "0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6";
export const DISCORD_URL = "https://discord.gg/JRpGhKEEu2";
export const X_URL = "https://x.com/Trucechain";
export const X_HANDLE = "@Trucechain";
export const BLUESKY_URL = "https://bsky.app/profile/trucechain.bsky.social";
export const SITE_URL = "https://truce.live";
export const SITE_HOST = "truce.live";
export const CHAIN_ID = 77701;
export const TESTNET_CHAIN_ID = 84532;
export const BLOCKSCOUT = "https://base-sepolia.blockscout.com";

export const TESTNET = {
  token: "0x6CAD9864d25DA072729f5d7AEab67a6A5BFD4Dd3",
  founderLock: "0x83EDdE76daFE75D24AA26a3D65879B7C67bC5134",
  staking: "0x270256E9FE216717E40c71276B94EA8285dcd243",
  pol: "0xCC29101dc846c83241817FD81c697Bc440a4D8bc",
  treasury: "0x3cDf3d2Fe3c740a6cFF479FD5C91324fD7223dc4",
  controller: "0x2133A821ae7C59d41Ba64badb3279E55716298dE",
  adapter: "0x7d9C782149908f001Bf8c63eCa5d493bCb405558",
  locker: "0xB16d10eE66Cfc4f8b702a149b43FF42d1b60Aafc",
  quantum: "0xE40Dee0eE8C72FF925bDF59DEF684305C411532e",
  sentinel: "0x5f08a3e7887bF334EE42F45EcBb4eB7a5242A23D",
  factory: "0x5997D97cc99c31c703a6080d42Aa90c951D05E95",
  pool: "0x55a9E95AEbB8e83ad4367B57C20317bd126e7d7a",
  buyTx: "0xed9b77338e34abc10c8dd7f21fad3d15684b78a5a9800de02fd4b3c4536e5008",
  sellTx: "0xff32fd32e150a80839ce341dbe465863b58e5ebdfa17902e6a708f970776624b",
} as const;

export function blockscoutAddress(address: string): string {
  return `${BLOCKSCOUT}/address/${address}`;
}

export function blockscoutTx(hash: string): string {
  return `${BLOCKSCOUT}/tx/${hash}`;
}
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
