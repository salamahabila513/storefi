
StoreFi is a decentralized warehouse space rental platform built on the Stacks blockchain using Clarity smart contracts. The system tokenizes warehouse storage space, enabling transparent, immutable, and automated leasing of physical storage units.

## Core Features

### Warehouse Management
- Create and register warehouse spaces with detailed specifications
- Define capacity, location, pricing, and availability
- Set minimum and maximum lease durations
- Track warehouse status (active/inactive)

### Space Tokenization
- Each warehouse space is represented as a unique on-chain asset
- Immutable property records (size, location, specifications)
- Transparent ownership and availability tracking
- Automated pricing calculation

### Lease Management
- Rent warehouse spaces for specified durations
- Automatic deposit calculations based on duration and rate
- Lease renewal capabilities
- Early termination with partial refunds
- Security deposit management

### Payment System
- STX-based payment processing
- Automatic deposit calculations
- Owner withdrawal functionality
- Refund mechanisms for early termination
- Transparent payment tracking

## Smart Contract Architecture

The StoreFi contract implements:
- Warehouse registration and metadata storage
- Lease creation and lifecycle management
- Payment collection and distribution
- Security deposit handling
- Ownership verification
- Access control mechanisms

## Key Functions

### Warehouse Operations
- `register-warehouse` - Create new warehouse listings
- `update-warehouse-status` - Activate/deactivate warehouses
- `update-warehouse-pricing` - Modify rental rates

### Leasing Operations
- `create-lease` - Rent warehouse space
- `renew-lease` - Extend existing lease
- `terminate-lease` - End lease early
- `complete-lease` - Mark lease as fulfilled

### Financial Operations
- `withdraw-earnings` - Owners collect rental payments
- `calculate-deposit` - Compute required payment amounts

### Query Functions
- `get-warehouse` - Retrieve warehouse details
- `get-lease` - Fetch lease information
- `get-owner-earnings` - Check available withdrawals

## Usage Flow

1. **Warehouse Owner**: Register warehouse space with specifications
2. **Renter**: Browse available warehouses and create lease
3. **System**: Automatically calculate and collect deposit
4. **Active Lease**: Track lease duration and status
5. **Completion**: Release deposits or process refunds
6. **Owner**: Withdraw accumulated earnings

## Technical Details

- **Language**: Clarity
- **Blockchain**: Stacks
- **Currency**: STX (microstacks)
- **Standards**: SIP-009 compatible patterns

## Security Features

- Ownership verification on all privileged operations
- Deposit requirements to prevent spam
- Immutable warehouse records
- Transparent lease tracking
- Protected withdrawal mechanisms

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation
```bash
clarinet check
clarinet test
```

### Development
```bash
clarinet console
clarinet integrate
```

## Project Structure

```
storefi/
├── contracts/
│   └── storefi.clar          # Main contract
├── tests/
│   └── storefi_test.ts       # Test suite
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-title.txt
│   ├── pr-description.md
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT

## Contact

For questions and support, please open an issue on GitHub.
