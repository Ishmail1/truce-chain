import { http, createPublicClient, parseAbi } from "viem";
import { baseSepolia } from "viem/chains";

export const TESTNET_RPC = "https://sepolia.base.org";
export const TESTNET_CHAIN_ID = 84532;
export const TESTNET_CHAIN_HEX = "0x14a34";
export const FACTORY_DEPLOY_BLOCK = 78537336n;
export const BLOCKSCOUT = "https://base-sepolia.blockscout.com";

export const ADDR = {
  token: "0x6CAD9864d25DA072729f5d7AEab67a6A5BFD4Dd3",
  controller: "0x2133A821ae7C59d41Ba64badb3279E55716298dE",
  staking: "0x270256E9FE216717E40c71276B94EA8285dcd243",
  pol: "0xCC29101dc846c83241817FD81c697Bc440a4D8bc",
  locker: "0xB16d10eE66Cfc4f8b702a149b43FF42d1b60Aafc",
  adapter: "0x7d9C782149908f001Bf8c63eCa5d493bCb405558",
  factory: "0x5997D97cc99c31c703a6080d42Aa90c951D05E95",
  founderLock: "0x83EDdE76daFE75D24AA26a3D65879B7C67bC5134",
  treasury: "0x3cDf3d2Fe3c740a6cFF479FD5C91324fD7223dc4",
  founder: "0xeC51eEd323B0424505201Fb8Ac35dD9294E586F6",
} as const;

export const publicClient = createPublicClient({
  chain: baseSepolia,
  transport: http(TESTNET_RPC),
});

export const factoryAbi = parseAbi([
  "event AuctionCreated(address indexed auction, address indexed creator, address saleToken, uint256 feeBps)",
  "function auctionCount() view returns (uint256)",
  "function auctions(uint256) view returns (address)",
]);

export const auctionAbi = parseAbi([
  "event Deposited(address indexed account, uint256 amount, uint256 totalRaised)",
  "event Claimed(address indexed account, uint256 tokensOut, uint256 deposit)",
  "function saleToken() view returns (address)",
  "function creator() view returns (address)",
  "function funded() view returns (bool)",
  "function settled() view returns (bool)",
  "function cancelled() view returns (bool)",
  "function totalRaised() view returns (uint256)",
  "function depositStart() view returns (uint256)",
  "function depositEnd() view returns (uint256)",
  "function saleAmount() view returns (uint256)",
  "function clearingPriceWad() view returns (uint256)",
  "function deposits(address) view returns (uint256)",
  "function claimed(address) view returns (bool)",
  "function previewClaim(address) view returns (uint256)",
  "function deposit() payable",
  "function settle()",
  "function claim()",
]);

export const tokenAbi = parseAbi([
  "function totalSupply() view returns (uint256)",
  "function balanceOf(address) view returns (uint256)",
  "function holdDuration(address) view returns (uint256)",
  "function approve(address,uint256) returns (bool)",
  "function allowance(address,address) view returns (uint256)",
]);

export const controllerAbi = parseAbi([
  "function feeBpsFor(address) view returns (uint256)",
  "function feeBpsForDuration(uint256) view returns (uint256)",
  "function isExempt(address) view returns (bool)",
  "function tradingOpen() view returns (bool)",
]);

export const stakingAbi = parseAbi([
  "function totalStaked() view returns (uint256)",
  "function pendingRewards(address) view returns (uint256)",
  "function positions(address) view returns (uint256 amount, uint256 acquisitionTime, uint256 stakedAt, uint256 weight, uint256 rewardDebt, uint256 accrued)",
  "function stake(uint256)",
  "function unstake(uint256)",
  "function claim()",
]);

export const lockerAbi = parseAbi([
  "function lockedLp(address) view returns (uint256)",
  "function unlockTime(address) view returns (uint256)",
  "function graduations(address) view returns (address pool, address lpToken, uint256 lpAmount, uint256 tokenUsed, uint256 ethUsed, uint256 graduatedAt, uint256 unlockAt, bool graduated)",
]);

export const founderAbi = parseAbi([
  "function vestedAmount() view returns (uint256)",
  "function releasable() view returns (uint256)",
  "function released() view returns (uint256)",
  "function cliffEnd() view returns (uint256)",
  "function vestingEnd() view returns (uint256)",
  "function beneficiary() view returns (address)",
]);

export const airdropAbi = parseAbi([
  "function claim(uint256 amount, bytes32[] proof)",
  "function claimed(address) view returns (bool)",
  "function deadline() view returns (uint256)",
]);

export function explorerAddress(address: string) {
  return `${BLOCKSCOUT}/address/${address}`;
}

export function formatUnits(value: bigint, digits = 8) {
  const neg = value < 0n;
  const n = neg ? -value : value;
  const whole = n / 10n ** 18n;
  const frac = (n % 10n ** 18n).toString().padStart(18, "0").slice(0, digits).replace(/0+$/, "");
  return `${neg ? "-" : ""}${whole.toString()}${frac ? `.${frac}` : ""}`;
}

export function shortAddr(address: string) {
  return `${address.slice(0, 6)}…${address.slice(-4)}`;
}
