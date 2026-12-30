import { TESTNET_CHAIN_HEX, TESTNET_RPC } from "./config";

export type Eip1193Provider = {
  request: (args: { method: string; params?: unknown[] }) => Promise<unknown>;
  on?: (event: string, listener: (...args: unknown[]) => void) => void;
};

export type DiscoveredWallet = {
  id: string;
  name: string;
  provider: Eip1193Provider;
};

type AnnounceDetail = {
  info: { uuid: string; name: string };
  provider: Eip1193Provider;
};

export async function discoverWallets(): Promise<DiscoveredWallet[]> {
  if (typeof window === "undefined") return [];
  const found = new Map<string, DiscoveredWallet>();

  const onAnnounce = (event: Event) => {
    const detail = (event as CustomEvent<AnnounceDetail>).detail;
    if (!detail?.provider || !detail.info?.uuid) return;
    found.set(detail.info.uuid, {
      id: detail.info.uuid,
      name: detail.info.name || "Injected wallet",
      provider: detail.provider,
    });
  };

  window.addEventListener("eip6963:announceProvider", onAnnounce);
  window.dispatchEvent(new Event("eip6963:requestProvider"));
  await new Promise((resolve) => setTimeout(resolve, 250));
  window.removeEventListener("eip6963:announceProvider", onAnnounce);

  const injected = (window as Window & { ethereum?: Eip1193Provider }).ethereum;
  if (found.size === 0 && injected) {
    found.set("injected", { id: "injected", name: "Injected wallet", provider: injected });
  }
  return [...found.values()];
}

export async function connectWallet(provider: Eip1193Provider): Promise<string> {
  const accounts = (await provider.request({ method: "eth_requestAccounts" })) as string[];
  if (!accounts?.[0]) throw new Error("No account returned by the wallet.");
  await ensureBaseSepolia(provider);
  return accounts[0];
}

export async function ensureBaseSepolia(provider: Eip1193Provider) {
  const current = (await provider.request({ method: "eth_chainId" })) as string;
  if (current?.toLowerCase() === TESTNET_CHAIN_HEX) return;
  try {
    await provider.request({
      method: "wallet_switchEthereumChain",
      params: [{ chainId: TESTNET_CHAIN_HEX }],
    });
  } catch (error) {
    const code = (error as { code?: number }).code;
    if (code !== 4902) throw error;
    await provider.request({
      method: "wallet_addEthereumChain",
      params: [
        {
          chainId: TESTNET_CHAIN_HEX,
          chainName: "Base Sepolia",
          nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
          rpcUrls: [TESTNET_RPC],
          blockExplorerUrls: ["https://base-sepolia.blockscout.com"],
        },
      ],
    });
  }
}
