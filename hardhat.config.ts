import type { HardhatUserConfig } from "hardhat/config";
import "@nomicfoundation/hardhat-chai-matchers";
import "@nomicfoundation/hardhat-ethers";
import "@nomicfoundation/hardhat-verify";
import "@openzeppelin/hardhat-upgrades";
import "@typechain/hardhat";
import * as dotenv from "dotenv";
import { extendProvider } from "hardhat/config";

dotenv.config();

extendProvider(async provider => {
  const original = provider.request.bind(provider);
  provider.request = async (args: { method: string; params?: unknown[] }) => {
    const result = await original(args);
    if (
      (args.method === "eth_getTransactionByHash" || args.method === "eth_getTransactionReceipt") &&
      result != null &&
      typeof result === "object" &&
      (result as Record<string, unknown>).to === ""
    ) {
      (result as Record<string, unknown>).to = null;
    }
    return result;
  };
  return provider;
});

const PRIVATE_KEY = process.env.DEPLOYER_PRIVATE_KEY ?? "";

function resolveAccounts() {
  if (!PRIVATE_KEY) return undefined;
  const normalized = PRIVATE_KEY.startsWith("0x") ? PRIVATE_KEY.slice(2) : PRIVATE_KEY;
  if (normalized.length !== 64) return undefined;
  return [PRIVATE_KEY];
}

const config: HardhatUserConfig = {
  solidity: {
    version: "0.8.28",
    settings: {
      optimizer: {
        enabled: true,
        runs: 200
      }
    }
  },
  networks: {
    hardhat: {},
    localhost: {
      url: "http://127.0.0.1:8545"
    },
    sepolia: {
      url: process.env.SEPOLIA_RPC_URL || "https://ethereum-sepolia-rpc.publicnode.com/",
      accounts: resolveAccounts(),
      chainId: 11155111
    },
    bsc: {
      url: process.env.BSC_RPC_URL || "https://bsc-dataseed1.binance.org",
      accounts: resolveAccounts(),
      chainId: 56
    }
  },
  etherscan: {
    apiKey: {
      bsc: process.env.BSCSCAN_API_KEY ?? "",
      sepolia: process.env.ETHERSCAN_API_KEY ?? ""
    }
  }
};

export default config;