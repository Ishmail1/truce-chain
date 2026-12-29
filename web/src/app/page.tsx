import { readFileSync } from "fs";
import { join } from "path";
import { Home } from "@/components/Home";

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
