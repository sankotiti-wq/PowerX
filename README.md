
## Overview

PowerX is a blockchain-based peer-to-peer energy trading platform built on the Stacks blockchain using Clarity smart contracts. The platform enables energy producers and consumers to trade power directly without intermediaries, creating an efficient and transparent energy marketplace.

## Core Features

### Energy Listing Management
- Energy producers can list available power units with pricing and availability windows
- Dynamic pricing based on supply and demand
- Time-based energy availability tracking
- Automatic listing expiration management

### Peer-to-Peer Trading
- Direct energy purchase between users
- Secure escrow mechanism for transactions
- Instant settlement upon delivery confirmation
- Transaction history and auditing

### Producer & Consumer Profiles
- Registration system for energy producers and consumers
- Reputation scoring based on transaction history
- Energy production and consumption tracking
- Verified capacity ratings

### Market Analytics
- Real-time price discovery
- Volume tracking per producer
- Platform-wide statistics
- Historical price data

### Energy Credits System
- Tokenized energy units
- Transferable energy credits
- Balance management
- Credit expiration handling

## Smart Contract Architecture

The platform is implemented as a single, comprehensive smart contract (`power-trading.clar`) that manages:
- User registrations and profiles
- Energy listings and marketplace operations
- Trading and settlement logic
- Credit and balance management
- Platform governance and fee collection

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest + Clarinet SDK

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js (for testing)

### Installation

```bash
# Clone the repository
cd PowerX

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage

### For Energy Producers

1. Register as a producer with verified capacity
2. List available energy units with pricing
3. Receive payments automatically when energy is purchased
4. Build reputation through successful deliveries

### For Energy Consumers

1. Register as a consumer
2. Browse available energy listings
3. Purchase energy credits at market rates
4. Confirm delivery and release escrowed payments

### Platform Operations

- Energy units are measured in kilowatt-hours (kWh)
- Prices are denominated in STX microunits
- Platform collects a small fee on each transaction
- All transactions are transparent and auditable on-chain

## Security Features

- Authorization checks on all critical functions
- Escrow protection for buyers
- Producer verification requirements
- Automatic refund mechanisms for failed deliveries
- Immutable transaction records

## Contract Functions

### Public Functions
- `register-producer`: Register as energy producer
- `register-consumer`: Register as energy consumer
- `list-energy`: Create new energy listing
- `purchase-energy`: Buy available energy
- `confirm-delivery`: Confirm energy delivery
- `cancel-listing`: Remove active listing
- `update-price`: Modify listing price
- `transfer-credits`: Transfer energy credits

### Read-Only Functions
- `get-producer-info`: Retrieve producer details
- `get-consumer-info`: Retrieve consumer details
- `get-listing`: Get specific listing information
- `get-market-stats`: Platform statistics
- `get-user-balance`: Check energy credit balance
- `get-active-listings`: Browse available listings

## Economic Model

- Dynamic pricing based on market conditions
- Platform fee: 1-2% per transaction
- Producer incentives for reliable delivery
- Consumer protections through escrow

## Future Enhancements

- Renewable energy certification tracking
- Grid balancing incentives
- Advanced order types (limit orders, recurring purchases)
- Integration with IoT smart meters
- Carbon credit tracking

## Contributing

Contributions are welcome! Please ensure all contracts pass `clarinet check` before submitting.

## License

MIT License

## Support

For questions and support, please open an issue in the repository.
