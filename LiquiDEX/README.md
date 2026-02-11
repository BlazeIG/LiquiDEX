# LiquiDEX

A Bitcoin-secured decentralized exchange protocol built on the Stacks blockchain. LiquiDEX implements an automated market maker (AMM) model for trustless token swaps with constant product pricing.

## Overview

LiquiDEX enables users to:
- Create trading pools for token pairs
- Provide liquidity and earn trading fees
- Execute token swaps with minimal slippage
- Remove liquidity and claim proportional pool shares

All operations are secured by Bitcoin's proof-of-work through Stacks' unique consensus mechanism.

## Features

### Trading Pools
- **Permissionless Creation**: Anyone can initialize a new trading pool for any token pair
- **Constant Product Formula**: Uses the x*y=k pricing model for predictable swap rates
- **0.3% Trading Fee**: Competitive fee structure that accrues to liquidity providers

### Liquidity Management
- **Add Liquidity**: Deposit token pairs to earn liquidity provider (LP) tokens
- **Remove Liquidity**: Burn LP tokens to withdraw proportional pool shares
- **Slippage Protection**: Minimum output parameters prevent unfavorable trades

### Swap Functions
- **Bidirectional Swaps**: Trade either asset-x for asset-y or vice versa
- **Quote System**: Preview swap outputs before execution
- **MEV Protection**: Slippage limits guard against front-running

## Architecture

### Core Components

#### State Variables
- `pool-counter`: Tracks total number of pools created

#### Data Maps
- `trading-pools`: Stores pool metadata and balances
- `provider-stakes`: Tracks liquidity provider positions
- `pool-registry`: Maps token pairs to pool IDs

### Key Functions

#### Read-Only
- `get-pool-data`: Retrieve pool information
- `get-stake-amount`: Check LP token balance
- `lookup-pool`: Find pool ID by token pair
- `compute-output-amount`: Calculate swap output with fees
- `quote-swap`: Preview swap results

#### Public
- `initialize-pool`: Create new trading pool
- `add-liquidity`: Deposit assets and mint LP tokens
- `withdraw-liquidity`: Burn LP tokens and withdraw assets
- `swap-x-for-y`: Execute asset-x to asset-y swap
- `swap-y-for-x`: Execute asset-y to asset-x swap

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u300 | err-unauthorized | Caller lacks required permissions |
| u301 | err-paused | Contract operations are paused |
| u302 | err-insufficient-liquidity | Pool lacks sufficient reserves |
| u303 | err-invalid-value | Invalid calculation result |
| u304 | err-slippage-exceeded | Output below minimum threshold |
| u305 | err-zero-amount | Zero amount provided |
| u306 | err-pool-exists | Pool already exists for token pair |
| u307 | err-pool-not-found | Pool does not exist |
| u308 | err-insufficient-balance | Insufficient LP token balance |

## Usage Examples

### Creating a Pool
```clarity
(contract-call? .liquidex initialize-pool 
  'SP2..token-a 
  'SP2..token-b 
  u1000000 
  u1000000)
```

### Adding Liquidity
```clarity
(contract-call? .liquidex add-liquidity 
  u0           ;; pool-id
  u500000      ;; deposit-x
  u500000      ;; deposit-y
  u1000)       ;; min-liquidity
```

### Swapping Tokens
```clarity
(contract-call? .liquidex swap-x-for-y 
  u0           ;; pool-id
  u10000       ;; amount-in
  u9500)       ;; min-amount-out
```

### Removing Liquidity
```clarity
(contract-call? .liquidex withdraw-liquidity 
  u0           ;; pool-id
  u5000        ;; liquidity-burned
  u4900        ;; min-x
  u4900)       ;; min-y
```

## Security Considerations

- **Slippage Protection**: Always use minimum output parameters
- **Pool Verification**: Verify pool data before large trades
- **Price Impact**: Large swaps may experience significant slippage
- **Liquidity Risk**: Providers may face impermanent loss

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Security**: Bitcoin-anchored
- **Fee Structure**: 0.3% per swap to LPs
- **Pricing Model**: Constant product (x*y=k)

## Development

### Prerequisites
- Clarinet CLI
- Stacks wallet
- Node.js (for testing)

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```

## Contributing

Contributions are welcome! Please open an issue or submit a pull request.