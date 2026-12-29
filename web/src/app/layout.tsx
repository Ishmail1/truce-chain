import type { Metadata } from "next";
import { Geist_Mono, Newsreader, Sora } from "next/font/google";
import "./globals.css";

const sora = Sora({
  variable: "--font-sora",
  subsets: ["latin"],
});

const newsreader = Newsreader({
  variable: "--font-newsreader",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  metadataBase: new URL("https://truce.live"),
  title: "Truce ($TRUCE) — End the PvP Trench",
  description:
    "An anti-PvP crypto chain and fair-launch protocol. Batch clearing, immutable founder vesting, and early-dump penalties that fund long-term holders.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <head>
        <meta property="og:title" content="Truce" />
        <meta property="og:url" content="https://truce.live" />
        <link rel="canonical" href="https://truce.live" />
        <meta property="og:image" content="/og.jpg" />
        <meta property="og:image:type" content="image/jpeg" />
        <meta property="og:image:width" content="1200" />
        <meta property="og:image:height" content="630" />
        <meta name="twitter:card" content="summary_large_image" />
      </head>
      <body className={`${sora.variable} ${newsreader.variable} ${geistMono.variable} antialiased`}>
        {children}
      </body>
    </html>
  );
}
