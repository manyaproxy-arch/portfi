
PortFi is a blockchain-based emission credits system designed to incentivize and reward clean transport methods at ports. The system tracks transport activities, calculates emission reductions, issues carbon credits, and enables their transfer and redemption.

## Core Features

### 1. Transport Registration
- Register transport vessels with emission profiles
- Track clean vs traditional transport methods
- Maintain vessel ownership and operational data

### 2. Emission Credits Issuance
- Calculate emission reductions based on transport method
- Issue carbon credits proportional to emission savings
- Track total credits issued per vessel and globally

### 3. Credit Management
- Transfer credits between addresses
- Redeem credits for verification purposes
- Query credit balances and transaction history

### 4. Port Authority Controls
- Administrative functions for system management
- Verification of transport activities
- Emission baseline management

## Smart Contract Architecture

The system is built on a single Clarity smart contract (`port-emission-credits.clar`) that handles:

- Transport vessel registration and tracking
- Emission credit calculation and issuance
- Credit transfers and redemptions
- Port authority administrative functions
- Data queries and analytics

## Transport Types

- **Electric Vessels**: 90% emission reduction
- **Hybrid Vessels**: 60% emission reduction
- **LNG Vessels**: 40% emission reduction
- **Conventional Vessels**: 0% emission reduction (baseline)

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
cd portfi
npm install
```

### Development

Check contract syntax:
```bash
clarinet check
```

Run tests:
```bash
npm test
```

### Contract Deployment

Deploy to testnet or mainnet using Clarinet deployment plans.

## Usage Examples

### Register a Transport Vessel
```clarity
(contract-call? .port-emission-credits register-transport 
  "vessel-001" 
  "electric" 
  u1000)
```

### Issue Emission Credits
```clarity
(contract-call? .port-emission-credits issue-credits 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM 
  u500)
```

### Transfer Credits
```clarity
(contract-call? .port-emission-credits transfer-credits 
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG 
  u100)
```

## Data Structures

- **Transports**: Vessel registration and emission data
- **Credits**: Credit balances per address
- **Activity Log**: Historical transport activity records
- **System Stats**: Global emission tracking and credit issuance

## Security Features

- Port authority role-based access control
- Owner-only transport management
- Credit balance validation
- Activity verification requirements

## License

MIT

## Contributing

Contributions welcome. Please ensure all tests pass before submitting PRs.
