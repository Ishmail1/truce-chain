import type { Metadata } from "next";
import { LaunchpadDemo } from "@/components/LaunchpadDemo";
import { SiteShell } from "@/components/SiteShell";

export const metadata: Metadata = {
  title: "Launchpad demo — Truce ($TRUCE)",
  description: "Client-side Truce launchpad demo. No real funds.",
  alternates: { canonical: "https://truce.live/launchpad/" },
  openGraph: { url: "https://truce.live/launchpad/" },
};

export default function LaunchpadPage() {
  return (
    <SiteShell>
      <LaunchpadDemo />
    </SiteShell>
  );
}
