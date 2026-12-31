"use client";

import { useState } from "react";
import { FOUNDER } from "@/lib/protocol";

export function SupportBuild() {
  const [copied, setCopied] = useState(false);

  async function copyAddress() {
    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(FOUNDER);
      } else {
        const field = document.createElement("textarea");
        field.value = FOUNDER;
        field.setAttribute("readonly", "");
        field.style.position = "fixed";
        field.style.left = "-9999px";
        document.body.appendChild(field);
        field.select();
        document.execCommand("copy");
        document.body.removeChild(field);
      }
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopied(false);
    }
  }

  return (
    <section className="section support-build" id="support" aria-labelledby="support-heading">
      <div className="wrap">
        <div className="card support-card">
          <h2 id="support-heading">Support the build</h2>
          <p className="muted">
            Truce is built independently. If you would like to help cover deployment gas on Base, you
            can send a little ETH.
          </p>
          <div className="support-address">
            <code className="mono">{FOUNDER}</code>
            <button
              type="button"
              className="secondary"
              onClick={copyAddress}
              aria-label={copied ? "Address copied" : "Copy support address"}
            >
              {copied ? "Copied" : "Copy"}
            </button>
          </div>
          <p className="support-network">Base network only.</p>
          <p className="support-note">
            This is a voluntary tip. It buys nothing and gives no tokens, allocation, or rights. It is
            not an investment. Crypto assets are volatile, and you may lose what you send.
          </p>
          <span className="sr-only" aria-live="polite">
            {copied ? "Support address copied to clipboard." : ""}
          </span>
        </div>
      </div>
    </section>
  );
}
