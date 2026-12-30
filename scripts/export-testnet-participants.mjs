#!/usr/bin/env node
/**
 * Export Base Sepolia testnet participant addresses from FairLaunchFactory
 * and auction events. Uses Blockscout because the public RPC limits eth_getLogs
 * to a 200-block range.
 *
 * Usage:
 *   node scripts/export-testnet-participants.mjs [out.csv]
 */
import { writeFileSync } from "node:fs";

const EXPLORER = "https://base-sepolia.blockscout.com";
const FACTORY = "0x5997D97cc99c31c703a6080d42Aa90c951D05E95";

async function getJson(url) {
  const response = await fetch(url, { headers: { "user-agent": "truce-export" } });
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return response.json();
}

async function allLogs(address) {
  const logs = [];
  let params = "";
  for (;;) {
    const url = `${EXPLORER}/api/v2/addresses/${address}/logs${params}`;
    const body = await getJson(url);
    logs.push(...(body.items || []));
    if (!body.next_page_params) break;
    const query = new URLSearchParams(body.next_page_params).toString();
    params = `?${query}`;
  }
  return logs;
}

const TOPICS = {
  auctionCreated: "0xaab8be1e353a93a6790aab2ee44552cf23d58c28a829c5a00becfdcf5bebef1c",
  deposited: "0x73a19dd210f1a7f902193214c0ee91dd35ee5b4d920cba8d519eca65a7b488ca",
  claimed: "0x987d620f307ff6b94d58743cb7a7509f24071586a77759b77c2d4e29f75a2f9a",
};

function topicAddress(topic) {
  if (!topic) return "";
  return "0x" + topic.slice(26);
}

const participants = new Map();

function note(address, field, auction) {
  if (!address) return;
  const key = address.toLowerCase();
  const row = participants.get(key) || {
    address: key,
    creator: false,
    deposited: false,
    claimed: false,
    auctions: new Set(),
  };
  row[field] = true;
  if (auction) row.auctions.add(auction.toLowerCase());
  participants.set(key, row);
}

const created = await allLogs(FACTORY);
for (const log of created) {
  if ((log.topics?.[0] || "").toLowerCase() !== TOPICS.auctionCreated) continue;
  const auction = topicAddress(log.topics[1]);
  const creator = topicAddress(log.topics[2]);
  if (!auction) continue;
  note(creator, "creator", auction);

  const auctionLogs = await allLogs(auction);
  for (const event of auctionLogs) {
    const topic0 = (event.topics?.[0] || "").toLowerCase();
    if (topic0 === TOPICS.deposited) note(topicAddress(event.topics[1]), "deposited", auction);
    if (topic0 === TOPICS.claimed) note(topicAddress(event.topics[1]), "claimed", auction);
  }
}

const outPath = process.argv[2] || "testnet-participants.csv";
const lines = ["address,creator,deposited,claimed,auctions"];
for (const row of [...participants.values()].sort((a, b) => a.address.localeCompare(b.address))) {
  lines.push([row.address, row.creator, row.deposited, row.claimed, [...row.auctions].join("|")].join(","));
}
writeFileSync(outPath, lines.join("\n") + "\n");
console.log(`wrote ${participants.size} addresses to ${outPath}`);
