"use client";

import { useId } from "react";

export function LogoMark({ size = 36 }: { size?: number }) {
  const uid = useId().replace(/:/g, "");
  const grad = `truce-grad-${uid}`;
  const glow = `truce-glow-${uid}`;

  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 64 64"
      aria-hidden="true"
      className="logo-mark"
    >
      <defs>
        <linearGradient id={grad} gradientUnits="userSpaceOnUse" x1="8" y1="8" x2="56" y2="56">
          <stop offset="0%" stopColor="#C4B5FD" />
          <stop offset="45%" stopColor="#8B5CF6" />
          <stop offset="100%" stopColor="#3B82F6" />
        </linearGradient>
        <filter id={glow} x="-60%" y="-60%" width="220%" height="220%">
          <feGaussianBlur stdDeviation="1.8" result="blur" />
          <feMerge>
            <feMergeNode in="blur" />
            <feMergeNode in="SourceGraphic" />
          </feMerge>
        </filter>
      </defs>
      <rect x="2" y="2" width="60" height="60" rx="16" fill="#08090F" stroke="#8B5CF6" strokeOpacity="0.7" />
      <g filter={`url(#${glow})`} fill={`url(#${grad})`}>
        <rect x="13" y="15" width="38" height="8" rx="2" />
        <rect x="28" y="15" width="8" height="34" rx="2" />
      </g>
    </svg>
  );
}

export function Logo({ compact = false }: { compact?: boolean }) {
  return (
    <span className="logo-lockup">
      <LogoMark size={compact ? 32 : 40} />
      <span className="logo-word">
        TRUCE
        <span className="logo-ticker">$TRUCE</span>
      </span>
    </span>
  );
}
