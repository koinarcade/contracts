import { ethers, network, upgrades } from "hardhat";

const NETWORK_TOKEN_CONFIG = {
  bsc: {
    USDC: { address: "0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d", decimals: 18 },
    USDT: { address: "0x55d398326f99059fF775485246999027B3197955", decimals: 18 }
  },
  sepolia: {
    USDC: { address: "0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238", decimals: 6 },
    USDT: { address: "0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0", decimals: 6 },
    EURC: { address: "0x08210F9170F89Ab7658F0B5E3fF39b0E03C594D4", decimals: 6 }
  }
} as const;

async function main() {
  const [deployer] = await ethers.getSigners();
  if (!deployer) {
    throw new Error("No deployer account found. Set DEPLOYER_PRIVATE_KEY in .env.");
  }

  const networkName = network.name as keyof typeof NETWORK_TOKEN_CONFIG;
  const tokenConfig = NETWORK_TOKEN_CONFIG[networkName];
  if (!tokenConfig) {
    throw new Error(`Unsupported deployment network: ${network.name}`);
  }

  console.log(`Deploying KoinArcadeVault to ${network.name} with ${deployer.address}...`);

  const KoinArcadeVaultFactory = await ethers.getContractFactory("KoinArcadeVault");
  const arcadeVault = await upgrades.deployProxy(KoinArcadeVaultFactory, [deployer.address], {
    kind: "uups"
  });

  await arcadeVault.waitForDeployment();
  const proxyAddress = await arcadeVault.getAddress();
  const implAddress = await upgrades.erc1967.getImplementationAddress(proxyAddress);

  console.log("Vault proxy deployed to:", proxyAddress);
  console.log("Vault implementation deployed to:", implAddress);

  for (const [symbol, token] of Object.entries(tokenConfig)) {
    const isSupported = await arcadeVault.isSupportedToken(token.address);
    if (isSupported) {
      console.log(`${symbol} already supported: ${token.address}`);
      continue;
    }

    console.log(`Adding ${symbol} support: ${token.address}`);
    await (await arcadeVault.addSupportedToken(token.address)).wait();
  }

  console.log("Deployment complete.");
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});