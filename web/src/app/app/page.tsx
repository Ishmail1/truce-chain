import type { Metadata } from "next";
import { TestnetApp } from "@/components/dapp/TestnetApp";

export const metadata: Metadata = {
  title: "Truce testnet app",
  description: "Base Sepolia testnet app for Truce. Not mainnet. Not audited.",
  alternates: { canonical: "https://truce.live/app/" },
  openGraph: { url: "https://truce.live/app/" },
};

export default function AppPage() {
  return <TestnetApp />;
}
