# Decentralized Lottery Smart Contract

A fully-featured, secure, and transparent lottery system built on the Stacks blockchain using Clarity smart contracts. This project implements a decentralized lottery with multiple randomness sources, configurable fees, charity donations, and robust security features.

## 🎯 Features

### Core Functionality
- **Multi-ticket purchases** - Buy multiple tickets in a single transaction
- **Dual randomness sources** - Support for both commit-reveal and oracle-based randomness
- **Automatic prize distribution** - Winner claims with configurable deadlines
- **Charity integration** - Optional charity fee distribution
- **Rollover mechanism** - Unclaimed prizes roll over to next draw
- **Pause functionality** - Emergency contract pause capability

### Security Features
- **Owner-only admin functions** - Secure administrative controls
- **Input validation** - Comprehensive parameter checking
- **Fee limits** - Maximum 50% total fees protection
- **Principal validation** - Standard address verification
- **Reentrancy protection** - Safe state management
- **Emergency withdraw** - Owner emergency fund recovery

### Transparency
- **Event logging** - All major actions are logged
- **Public state queries** - Read-only functions for all data
- **Winner verification** - Public winner checking functions
- **Contract configuration** - Complete config visibility

## 🏗️ Architecture

### Smart Contract Structure

```
decen-lottery.clar
├── Constants & Error Codes
├── State Variables
├── Data Maps
│   ├── draws (draw information)
│   ├── tickets (individual ticket ownership)
│   └── buyer-tickets (ticket ranges per buyer)
├── Event Logging Functions
├── Security Functions
├── Core Functions
│   ├── buy-tickets
│   ├── start-draw
│   ├── commit-reveal-submit
│   ├── reveal
│   ├── receive-randomness
│   └── claim-prize
├── Admin Functions
└── Read-only Query Functions
```

### Draw Lifecycle

```mermaid
graph TD
    A[Inactive] --> B[Admin starts draw]
    B --> C[Active - Tickets can be bought]
    C --> D{Randomness Method}
    D -->|Commit-Reveal| E[Committed - Hash submitted]
    D -->|Oracle| F[Finalized - Oracle provides randomness]
    E --> G[Admin reveals value]
    G --> F
    F --> H[Winner can claim prize]
    H --> I[Prize claimed - Draw complete]
    H -->|7 days pass| J[Prize expires - Rollover to next draw]
```

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/ejirocastro/decentralized_lottery.git
   cd decentralized_lottery
   ```

2. **Install dependencies**
   ```bash
   cd decen_lottery
   npm install
   ```

3. **Initialize Clarinet (if needed)**
   ```bash
   clarinet new . --overwrite
   ```

### Project Structure

```
decentralized_lottery/
├── README.md
└── decen_lottery/
    ├── Clarinet.toml           # Clarinet configuration
    ├── package.json            # Node.js dependencies
    ├── tsconfig.json           # TypeScript configuration
    ├── vitest.config.js        # Testing configuration
    ├── contracts/
    │   └── decen-lottery.clar  # Main smart contract
    ├── settings/
    │   ├── Devnet.toml         # Local development settings
    │   ├── Mainnet.toml        # Mainnet deployment settings
    │   └── Testnet.toml        # Testnet deployment settings
    └── tests/
        └── decen-lottery.test.ts # Contract tests
```

## 📖 Usage Guide

### For Players

#### Buying Tickets
```clarity
;; Buy 5 tickets for the current draw
(contract-call? .decen-lottery buy-tickets u5)
```

#### Checking if You Won
```clarity
;; Check if address won draw #1
(contract-call? .decen-lottery is-winner u1 'SP1ABC...)
```

#### Claiming Prizes
```clarity
;; Claim prize for draw #1 (only winner can call)
(contract-call? .decen-lottery claim-prize u1)
```

### For Administrators

#### Starting a New Draw
```clarity
;; Start a new lottery draw
(contract-call? .decen-lottery start-draw)
```

#### Setting Ticket Price
```clarity
;; Set ticket price to 2 STX (2000000 microSTX)
(contract-call? .decen-lottery set-ticket-price u2000000)
```

#### Configuring Fees
```clarity
;; Set owner fee to 10%
(contract-call? .decen-lottery set-owner-fee-percent u10)

;; Set charity fee to 5%
(contract-call? .decen-lottery set-charity-fee-percent u5)
```

#### Setting Addresses
```clarity
;; Set charity address
(contract-call? .decen-lottery set-charity-address 'SP1CHARITY...)

;; Set oracle address
(contract-call? .decen-lottery set-oracle-address 'SP1ORACLE...)
```

### Randomness Methods

#### Method 1: Commit-Reveal
```clarity
;; Step 1: Submit hash commitment
(contract-call? .decen-lottery commit-reveal-submit 0x1234...)

;; Step 2: Reveal the value within 24 hours
(contract-call? .decen-lottery reveal u12345)
```

#### Method 2: Oracle Randomness
```clarity
;; Oracle submits randomness directly
(contract-call? .decen-lottery receive-randomness u98765)
```

## 🔧 Configuration

### Default Settings
- **Ticket Price**: 1 STX (1,000,000 microSTX)
- **Owner Fee**: 5%
- **Charity Fee**: 5%
- **Minimum Tickets**: 1 (configurable)
- **Claim Period**: 7 days (1,008 blocks)
- **Reveal Period**: 24 hours (144 blocks)

### Configurable Parameters
| Parameter | Function | Range | Description |
|-----------|----------|--------|-------------|
| Ticket Price | `set-ticket-price` | > 0 | Price per ticket in microSTX |
| Owner Fee | `set-owner-fee-percent` | 0-100% | Owner commission percentage |
| Charity Fee | `set-charity-fee-percent` | 0-100% | Charity donation percentage |
| Min Tickets | `set-min-tickets-for-draw` | > 0 | Minimum tickets to finalize draw |
| Contract Paused | `set-contract-paused` | true/false | Emergency pause state |

**Note**: Total fees (Owner + Charity) cannot exceed 50%

## 📊 API Reference

### Public Functions

#### Core Functions

##### `buy-tickets (ticket-count uint)`
Purchase lottery tickets for the current active draw.
- **Parameters**: `ticket-count` - Number of tickets to buy
- **Requirements**: Draw must be active, contract not paused
- **Returns**: `(response bool uint)`

##### `claim-prize (draw-id uint)`
Claim prize for a won lottery draw.
- **Parameters**: `draw-id` - ID of the draw to claim
- **Requirements**: Must be the winner, within claim deadline
- **Returns**: `(response bool uint)`

##### `start-draw ()`
Start a new lottery draw (admin only).
- **Requirements**: Admin privileges, no active draw
- **Returns**: `(response bool uint)`

#### Admin Functions

##### `set-ticket-price (new-price uint)`
Set the price per lottery ticket.
- **Access**: Admin only
- **Parameters**: `new-price` - New price in microSTX

##### `set-owner-fee-percent (new-percent uint)`
Set the owner fee percentage.
- **Access**: Admin only
- **Parameters**: `new-percent` - Fee percentage (0-100)
- **Constraint**: Total fees ≤ 50%

##### `set-charity-fee-percent (new-percent uint)`
Set the charity fee percentage.
- **Access**: Admin only
- **Parameters**: `new-percent` - Fee percentage (0-100)
- **Constraint**: Total fees ≤ 50%

##### `emergency-withdraw ()`
Emergency withdrawal of all contract funds.
- **Access**: Admin only
- **Use**: Emergency situations only

### Read-Only Functions

#### State Queries

##### `get-current-draw ()`
Get information about the current draw.
- **Returns**: Draw info tuple with all current draw data

##### `get-draw-info (draw-id uint)`
Get information about a specific draw.
- **Parameters**: `draw-id` - Draw ID to query
- **Returns**: `(optional draw-info)`

##### `get-contract-config ()`
Get all contract configuration parameters.
- **Returns**: Configuration tuple with all settings

##### `is-winner (draw-id uint) (address principal)`
Check if an address won a specific draw.
- **Parameters**: `draw-id`, `address` - Draw ID and address to check
- **Returns**: `bool`

##### `get-contract-balance ()`
Get the current contract STX balance.
- **Returns**: `uint` - Balance in microSTX

#### Ticket Queries

##### `get-buyer-tickets (draw-id uint) (buyer principal)`
Get ticket information for a specific buyer in a draw.
- **Parameters**: `draw-id`, `buyer` - Draw ID and buyer address
- **Returns**: `(optional {start-index: uint, count: uint})`

##### `get-ticket-owner (draw-id uint) (ticket-index uint)`
Get the owner of a specific ticket.
- **Parameters**: `draw-id`, `ticket-index` - Draw ID and ticket index
- **Returns**: `(optional principal)`

## 🧪 Testing

### Running Tests

```bash
# Run all tests
npm test

# Run tests with coverage
npm run test:coverage

# Run tests in watch mode
npm run test:watch
```

### Test Categories

1. **Basic Functionality Tests**
   - Ticket purchasing
   - Draw management
   - Prize claiming

2. **Security Tests**
   - Access control
   - Input validation
   - Edge cases

3. **Integration Tests**
   - Complete draw lifecycle
   - Rollover scenarios
   - Fee distribution

### Sample Test

```typescript
import { describe, it, expect } from 'vitest';

describe('Decentralized Lottery', () => {
  it('should allow users to buy tickets', () => {
    // Test implementation
  });
  
  it('should prevent non-admin from starting draws', () => {
    // Test implementation
  });
});
```

## 🚀 Deployment

### Local Development

1. **Start Clarinet console**
   ```bash
   clarinet console
   ```

2. **Deploy contract**
   ```clarity
   ::deploy_contract decen-lottery contracts/decen-lottery.clar
   ```

### Testnet Deployment

1. **Configure testnet settings**
   ```toml
   # settings/Testnet.toml
   [accounts.deployer]
   mnemonic = "your testnet mnemonic here"
   ```

2. **Deploy to testnet**
   ```bash
   clarinet deployments apply --testnet
   ```

### Mainnet Deployment

1. **Configure mainnet settings**
   ```toml
   # settings/Mainnet.toml
   [accounts.deployer]
   mnemonic = "your mainnet mnemonic here"
   ```

2. **Deploy to mainnet**
   ```bash
   clarinet deployments apply --mainnet
   ```

## 🛡️ Security Considerations

### Best Practices Implemented

1. **Access Control**: All admin functions restricted to contract owner
2. **Input Validation**: Comprehensive parameter checking
3. **Fee Protection**: Maximum 50% total fees limit
4. **Reentrancy Protection**: Safe state updates
5. **Emergency Controls**: Pause and emergency withdraw functions
6. **Principal Validation**: Address verification for external accounts

### Security Recommendations

1. **Use Multi-sig**: Deploy with multi-signature wallet for admin functions
2. **Oracle Security**: Use trusted, decentralized oracle for randomness
3. **Gradual Rollout**: Start with small ticket prices and low stakes
4. **Regular Audits**: Conduct periodic security reviews
5. **Monitor Events**: Watch for suspicious activity in logs

## 📋 Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Caller not authorized for this action |
| 101 | ERR-INVALID-AMOUNT | Invalid amount provided |
| 102 | ERR-DRAW-NOT-ACTIVE | Draw is not in active state |
| 103 | ERR-DRAW-ACTIVE | Draw is already active |
| 104 | ERR-NO-TICKETS | No tickets sold for draw |
| 105 | ERR-ALREADY-REVEALED | Draw already revealed |
| 106 | ERR-INVALID-REVEAL | Invalid reveal value |
| 107 | ERR-CONTRACT-PAUSED | Contract is paused |
| 108 | ERR-TRANSFER-FAILED | STX transfer failed |
| 109 | ERR-CLAIM-EXPIRED | Prize claim period expired |
| 110 | ERR-NO-WINNER | No winner found |
| 111 | ERR-ALREADY-CLAIMED | Prize already claimed |
| 112 | ERR-INVALID-FEE | Invalid fee configuration |

## 🎉 Events

The contract emits events for all major actions:

```clarity
{event: "TicketBought", draw-id: u1, buyer: 'SP1...', ticket-count: u5, amount: u5000000}
{event: "DrawStarted", draw-id: u2}
{event: "DrawFinalized", draw-id: u1, winner: 'SP1...', prize: u9000000}
{event: "CharityPaid", amount: u500000, recipient: 'SP1CHARITY...'}
{event: "OwnerFeeCollected", amount: u500000}
{event: "Rollover", from-draw: u1, to-draw: u2, amount: u9000000}
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Guidelines

- Follow Clarity best practices
- Add tests for new features
- Update documentation
- Maintain backwards compatibility
- Follow semantic versioning

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- [Stacks Foundation](https://www.stacks.org/) for the Clarity language
- [Clarinet](https://github.com/hirosystems/clarinet) development tools
- The Stacks community for feedback and support

## 📞 Support

- **GitHub Issues**: [Report bugs or request features](https://github.com/ejirocastro/decentralized_lottery/issues)
- **Discord**: Join the Stacks community Discord
- **Documentation**: [Clarity Documentation](https://docs.stacks.co/clarity/)

## 🚦 Status

- ✅ Smart Contract Complete
- ✅ Unit Tests
- ✅ Documentation
- 🚧 Frontend Interface (Coming Soon)
- 🚧 Oracle Integration (Coming Soon)

---

**⚠️ Disclaimer**: This is experimental software. Use at your own risk. Always test thoroughly before deploying to mainnet with real funds.
