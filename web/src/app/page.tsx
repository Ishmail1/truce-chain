import { readFileSync } from "fs";
import { join } from "path";
import type { Metadata } from "next";
import { Home } from "@/components/Home";

export const metadata: Metadata = {
  alternates: { canonical: "https://truce.live/" },
  openGraph: { url: "https://truce.live/" },
};

const FILES = [
  "TruceToken.sol",
  "AntiPvPController.sol",
  "FounderTimeLock.sol",
  "FairLaunchAuction.sol",
  "ConvictionStaking.sol",
  "ProtocolTreasury.sol",
  "QuantumGuard.sol",
  "AISentinelRegistry.sol",
];

export default function Page() {
  const contracts: Record<string, string> = {};
  for (const file of FILES) {
    contracts[file] = readFileSync(join(process.cwd(), "src/content/contracts", file), "utf8");
  }
  return <Home contracts={contracts} />;
}
