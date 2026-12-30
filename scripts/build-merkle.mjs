#!/usr/bin/env node
/**
 * Build a Merkle root and proofs JSON from a CSV of address,amount.
 *
 * Amounts are TRUCE units unless they end with "wei".
 * Leaf format matches MerkleAirdrop.leafOf:
 *   keccak256(bytes.concat(keccak256(abi.encode(account, amount))))
 *
 * Usage:
 *   node scripts/build-merkle.mjs path/to/claims.csv path/to/proofs.json
 */
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const require = createRequire(join(dirname(fileURLToPath(import.meta.url)), "../web/package.json"));
const { keccak_256 } = require("js-sha3");

function keccak(bytes) {
  return Buffer.from(keccak_256.arrayBuffer(bytes));
}

function encodeClaim(address, amount) {
  const addr = Buffer.alloc(32);
  Buffer.from(address.toLowerCase().replace(/^0x/, ""), "hex").copy(addr, 12);
  const amt = Buffer.alloc(32);
  let value = amount;
  for (let i = 31; i >= 0; i--) {
    amt[i] = Number(value & 0xffn);
    value >>= 8n;
  }
  return Buffer.concat([addr, amt]);
}

function leafOf(address, amount) {
  return keccak(keccak(encodeClaim(address, amount)));
}

function hashPair(a, b) {
  return Buffer.compare(a, b) < 0 ? keccak(Buffer.concat([a, b])) : keccak(Buffer.concat([b, a]));
}

function parseAmount(raw) {
  const text = raw.trim();
  if (text.endsWith("wei")) return BigInt(text.slice(0, -3));
  if (!/^\d+(\.\d+)?$/.test(text)) throw new Error(`bad amount: ${raw}`);
  const [whole, frac = ""] = text.split(".");
  const fracPadded = (frac + "0".repeat(18)).slice(0, 18);
  return BigInt(whole) * 10n ** 18n + BigInt(fracPadded || "0");
}

function parseCsv(text) {
  const rows = [];
  for (const line of text.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#") || trimmed.toLowerCase().startsWith("address")) continue;
    const [address, amount] = trimmed.split(",").map((part) => part.trim());
    if (!/^0x[0-9a-fA-F]{40}$/.test(address)) throw new Error(`bad address: ${address}`);
    rows.push({ address: address.toLowerCase(), amount: parseAmount(amount) });
  }
  if (rows.length === 0) throw new Error("CSV has no claims");
  const seen = new Set();
  for (const row of rows) {
    if (seen.has(row.address)) throw new Error(`duplicate address: ${row.address}`);
    seen.add(row.address);
  }
  return rows;
}

function buildTree(leaves) {
  const layers = [leaves];
  while (layers[layers.length - 1].length > 1) {
    const current = layers[layers.length - 1];
    const next = [];
    for (let i = 0; i < current.length; i += 2) {
      next.push(i + 1 < current.length ? hashPair(current[i], current[i + 1]) : current[i]);
    }
    layers.push(next);
  }
  return layers;
}

function proofFor(layers, index) {
  const proof = [];
  let idx = index;
  for (let layer = 0; layer < layers.length - 1; layer++) {
    const nodes = layers[layer];
    const pair = idx ^ 1;
    if (pair < nodes.length) proof.push("0x" + nodes[pair].toString("hex"));
    idx = Math.floor(idx / 2);
  }
  return proof;
}

const csvPath = process.argv[2];
const outPath = process.argv[3] || "proofs.json";
if (!csvPath) {
  console.error("usage: node scripts/build-merkle.mjs <claims.csv> [proofs.json]");
  process.exit(1);
}

const rows = parseCsv(readFileSync(csvPath, "utf8"));
const entries = rows
  .map((row) => ({ ...row, leaf: leafOf(row.address, row.amount) }))
  .sort((a, b) => Buffer.compare(a.leaf, b.leaf));
const layers = buildTree(entries.map((entry) => entry.leaf));
const root = "0x" + layers[layers.length - 1][0].toString("hex");

const claims = {};
entries.forEach((entry, index) => {
  claims[entry.address] = {
    amount: entry.amount.toString(),
    proof: proofFor(layers, index),
  };
});

const output = { root, claims };
writeFileSync(outPath, JSON.stringify(output, null, 2) + "\n");
console.log(`root ${root}`);
console.log(`wrote ${entries.length} proofs to ${outPath}`);
