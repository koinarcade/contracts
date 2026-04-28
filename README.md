# KoinArcade Contracts

Public smart contract repository for KoinArcade's on-chain vault infrastructure on BNB Smart Chain.

KoinArcade is a browser-based skill competition platform where players can enter tournaments, compete in skill-based games, and withdraw winnings. This repository contains the core vault contracts used for supported token deposits and admin-managed payout flows.

This repository is intentionally limited to on-chain code and deployment metadata.
The production monorepo API, anti-abuse systems, and operational backend remain private.

## Live Deployments

### BNB Smart Chain Mainnet

- Network: BNB Smart Chain
- Chain ID: 56
- Vault Proxy: `0xa57eBCDb0a28007B36C58890B6c498fDbAC6a413`
- Vault Implementation: `0x945C166E29b23DBd2ad41722325dfE7706605BB9`
- Supported tokens:
  - USDC: `0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d`
  - USDT: `0x55d398326f99059fF775485246999027B3197955`

### Ethereum Sepolia Testnet

- Network: Sepolia
- Chain ID: 11155111
- Vault Proxy: `0x67469dEf8a965fF5fC4B0a0b5CdeC49300C9E78B`
- Supported tokens:
  - USDC: `0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238`
  - USDT: `0xaA8E23Fb1079EA71e0a56F48a2aA51851D8433D0`
  - EURC: `0x08210F9170F89Ab7658F0B5E3fF39b0E03C594D4`

Additional deployment metadata is available in [deployments/bsc-mainnet.json](deployments/bsc-mainnet.json) and [deployments/sepolia.json](deployments/sepolia.json).

## Repository Scope

This repository includes:

- upgradeable vault contracts
- deployment configuration for public networks
- deployment metadata for live contracts
- minimal scripts for deployment

This repository does not include:

- KoinArcade backend/API
- operational tooling
- production infrastructure
- internal balance accounting logic

## Contracts

- [contracts/KoinArcadeVault.sol](contracts/KoinArcadeVault.sol): main arcade custody vault
- [contracts/base/BaseVault.sol](contracts/base/BaseVault.sol): shared whitelist, pause, emergency, and upgrade logic
- [contracts/mocks/MockToken.sol](contracts/mocks/MockToken.sol): local testing token

## How The Vault Works

The vault contract is a minimal on-chain custody layer.

- Users deposit supported ERC-20 tokens into the vault.
- Off-chain product logic tracks arcade balances, tournament entry consumption, and internal winnings.
- Admin-managed withdrawals send supported tokens from the vault to player wallets.
- Supported token management, pause controls, and upgrades are owner-gated.

## Local Setup

### Install

```bash
yarn install
```

### Compile

```bash
yarn compile
```

### Test

```bash
yarn test
```

### Deploy To BNB Smart Chain

1. Copy `.env.example` to `.env`
2. Set `DEPLOYER_PRIVATE_KEY`
3. Optionally set `BSC_RPC_URL` and `BSCSCAN_API_KEY`
4. Run:

```bash
yarn deploy:bsc
```

## Environment Variables

See [.env.example](.env.example).

Key variables:

- `DEPLOYER_PRIVATE_KEY`
- `BSC_RPC_URL`
- `SEPOLIA_RPC_URL`
- `BSCSCAN_API_KEY`

## Project Links

- Website: `https://koinarcade.com`

## License

MIT