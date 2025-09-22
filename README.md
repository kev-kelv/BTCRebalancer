# BTCRebalancer

**Cross-chain AMM liquidity pool for automated Bitcoin portfolio rebalancing**

BTCRebalancer is a decentralized finance (DeFi) protocol built on the Stacks blockchain that enables automated rebalancing of Bitcoin-based asset pairs. The protocol maintains target allocation ratios through intelligent liquidity pool management and automated rebalancing mechanisms.

## Features

### Core Functionality
- **Automated Portfolio Rebalancing**: Maintains target asset ratios within defined thresholds
- **AMM Liquidity Pools**: Constant product market maker with customizable target ratios
- **Multi-Asset Support**: Supports any SIP-010 compliant token pairs
- **Fee-Based Revenue Model**: 0.3% trading fees distributed to liquidity providers
- **Slippage Protection**: Built-in slippage tolerance for all operations

### Advanced Features
- **Threshold-Based Rebalancing**: Automatic rebalancing when pools deviate >5% from target ratios
- **Liquidity Provider Rewards**: Proportional share-based rewards system
- **Emergency Controls**: Owner-controlled emergency shutdown and rebalancing toggles
- **Historical Tracking**: Complete rebalancing history with timestamps and amounts
- **Real-time Analytics**: Pool ratios, TVL tracking, and rebalancing indicators

## Technical Specifications

### Blockchain
- **Network**: Stacks Blockchain
- **Language**: Clarity Smart Contract Language
- **Version**: Clarity 2.0 (Epoch 2.5)
- **Token Standard**: SIP-010 Fungible Token Interface

### Protocol Parameters
- **Precision**: 1,000,000 (6 decimal places)
- **Minimum Liquidity**: 1,000 units
- **Rebalance Threshold**: 5% (50,000/1,000,000)
- **Trading Fee**: 0.3% (3,000/1,000,000)
- **Supported Tokens**: Any SIP-010 compliant tokens

### Contract Architecture
- **Main Contract**: `BTCRebalancer.clar`
- **Token Type**: Fungible Token (SIP-010)
- **Storage**: Maps-based data structures for pools, providers, and history
- **Access Control**: Owner-based permissions for emergency functions

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0+
- [Node.js](https://nodejs.org/) v16+
- [Git](https://git-scm.com/)

### Setup Instructions

1. **Clone the Repository**
   ```bash
   git clone <repository-url>
   cd BTCRebalancer
   ```

2. **Install Dependencies**
   ```bash
   cd BTCRebalancer_contract
   npm install
   ```

3. **Initialize Clarinet**
   ```bash
   clarinet check
   ```

4. **Run Tests**
   ```bash
   npm run test
   ```

5. **Start Local Development**
   ```bash
   clarinet console
   ```

## Usage Examples

### Creating a New Pool

```clarity
;; Create a pool with 70/30 target ratio (700,000/1,000,000)
(contract-call? .BTCRebalancer create-pool
  'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5.wrapped-bitcoin  ;; token-a
  'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5.synthetic-usd     ;; token-b
  u1000000  ;; initial amount A (1 BTC)
  u3000000  ;; initial amount B (3000 USD)
  u700000   ;; target ratio (70%)
)
```

### Adding Liquidity

```clarity
;; Add liquidity to pool ID 1
(contract-call? .BTCRebalancer add-liquidity
  u1          ;; pool-id
  u500000     ;; amount-a (0.5 BTC)
  u1500000    ;; amount-b (1500 USD)
  u1000       ;; minimum shares expected
)
```

### Performing Swaps

```clarity
;; Swap 0.1 BTC for USD in pool 1
(contract-call? .BTCRebalancer swap
  u1          ;; pool-id
  'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5.wrapped-bitcoin  ;; token-in
  u100000     ;; amount-in (0.1 BTC)
  u290000     ;; minimum amount out (290 USD minimum)
)
```

### Triggering Rebalancing

```clarity
;; Rebalance pool 1 if threshold is met
(contract-call? .BTCRebalancer rebalance-pool u1)
```

### Removing Liquidity

```clarity
;; Remove liquidity from pool 1
(contract-call? .BTCRebalancer remove-liquidity
  u1       ;; pool-id
  u5000    ;; shares to remove
  u100000  ;; minimum amount A
  u300000  ;; minimum amount B
)
```

## Contract Functions Documentation

### Public Functions

#### Pool Management
- **`create-pool`**: Initialize a new liquidity pool with custom target ratios
- **`add-liquidity`**: Deposit tokens to earn LP shares and trading fees
- **`remove-liquidity`**: Withdraw tokens by burning LP shares

#### Trading Functions
- **`swap`**: Exchange tokens through AMM with 0.3% fee
- **`rebalance-pool`**: Trigger automatic rebalancing when threshold is exceeded

#### Administrative Functions
- **`set-emergency-shutdown`**: Emergency pause for all pool operations (owner only)
- **`set-rebalance-enabled`**: Toggle automated rebalancing system (owner only)

### Read-Only Functions

#### Pool Information
- **`get-pool-info`**: Retrieve complete pool data structure
- **`get-pool-ratio`**: Current asset ratio in the pool
- **`get-total-value-locked`**: Total value across all pools

#### User Data
- **`get-user-shares`**: LP shares owned by specific user in pool
- **`calculate-swap-output`**: Preview swap output before execution

#### Rebalancing Analytics
- **`needs-rebalancing`**: Check if pool exceeds rebalance threshold
- **`get-rebalance-history`**: Historical rebalancing data for analysis

### Error Codes
- **1001**: `ERR_UNAUTHORIZED` - Insufficient permissions
- **1002**: `ERR_INSUFFICIENT_BALANCE` - Insufficient token balance
- **1003**: `ERR_INVALID_AMOUNT` - Invalid amount provided
- **1004**: `ERR_POOL_NOT_FOUND` - Pool does not exist
- **1005**: `ERR_SLIPPAGE_EXCEEDED` - Slippage tolerance exceeded
- **1006**: `ERR_INSUFFICIENT_LIQUIDITY` - Pool lacks sufficient liquidity
- **1007**: `ERR_INVALID_RATIO` - Target ratio outside valid range
- **1008**: `ERR_REBALANCE_THRESHOLD_NOT_MET` - Rebalancing not needed

## Deployment Guide

### Testnet Deployment

1. **Configure Testnet Settings**
   ```bash
   # Edit settings/Testnet.toml
   clarinet deployments generate --testnet
   ```

2. **Deploy Contract**
   ```bash
   clarinet deployments apply --testnet
   ```

3. **Verify Deployment**
   ```bash
   clarinet console --testnet
   ```

### Mainnet Deployment

1. **Security Review**
   - Complete comprehensive security audit
   - Verify all test coverage passes
   - Review emergency shutdown mechanisms

2. **Configure Mainnet**
   ```bash
   # Edit settings/Mainnet.toml with production parameters
   clarinet deployments generate --mainnet
   ```

3. **Deploy to Mainnet**
   ```bash
   clarinet deployments apply --mainnet
   ```

### Post-Deployment Verification

```clarity
;; Verify contract deployment
(contract-call? .BTCRebalancer get-total-value-locked)

;; Test basic functionality
(contract-call? .BTCRebalancer create-pool ...)
```

## Security Notes

### Security Features
- **Access Controls**: Owner-only emergency functions prevent unauthorized access
- **Emergency Shutdown**: Complete protocol pause capability for critical situations
- **Slippage Protection**: All operations include slippage tolerance checks
- **Input Validation**: Comprehensive parameter validation prevents invalid states
- **Precision Handling**: Fixed-point arithmetic prevents rounding errors

### Risk Considerations
- **Smart Contract Risk**: Code bugs could lead to fund loss
- **Market Risk**: Asset price volatility affects pool values
- **Liquidity Risk**: Low liquidity can cause high slippage
- **Centralization Risk**: Owner controls emergency functions
- **Rebalancing Risk**: Automatic rebalancing may occur at unfavorable prices

### Best Practices
1. **Start Small**: Begin with minimal liquidity for testing
2. **Monitor Pools**: Regularly check pool ratios and rebalancing needs
3. **Understand Fees**: 0.3% trading fee applies to all swaps
4. **Emergency Preparedness**: Know how to use emergency shutdown if needed
5. **Keep Updated**: Monitor for contract upgrades and security updates

### Audit Status
This smart contract has not undergone professional security audit. Use at your own risk in production environments. Consider engaging security professionals before mainnet deployment.

## Development

### Running Tests
```bash
cd BTCRebalancer_contract
npm run test              # Run all tests
npm run test:report       # Run with coverage report
npm run test:watch        # Watch mode for development
```

### Project Structure
```
BTCRebalancer_contract/
├── contracts/
│   └── BTCRebalancer.clar          # Main contract
├── tests/
│   └── BTCRebalancer_test.ts       # Test suite
├── settings/
│   ├── Devnet.toml                 # Development configuration
│   ├── Testnet.toml                # Testnet configuration
│   └── Mainnet.toml                # Mainnet configuration
├── Clarinet.toml                   # Clarinet project configuration
└── package.json                    # Node.js dependencies
```

### Contributing
1. Fork the repository
2. Create feature branch
3. Add comprehensive tests
4. Ensure all tests pass
5. Submit pull request with detailed description

---

**Disclaimer**: This software is provided "as is" without warranty. Users assume all risks associated with smart contract interactions. Always verify contract addresses and test on testnets before mainnet usage.