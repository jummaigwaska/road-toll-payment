## Overview

The Road Toll Payment System eliminates manual toll booth interactions by providing a decentralized payment infrastructure. Vehicle owners can prepay toll credits, and toll operators can charge registered vehicles automatically as they pass through designated toll points.

## Key Features

### Vehicle Management
- Register vehicles with unique identification numbers
- Link blockchain wallets to vehicle registrations
- Track vehicle status and toll payment history
- Maintain prepaid balance for each registered vehicle

### Toll Operations
- Configure multiple toll points with custom pricing
- Process automatic toll deductions for registered vehicles
- Real-time balance updates with on-chain confirmation
- Transparent fee structure and transaction history

### Account System
- Top-up vehicle balances using STX tokens
- Withdraw excess funds back to wallet
- Query current balance and transaction records
- Low balance notifications and alerts

### Administrative Controls
- Toll operator registration and management
- Configure toll point rates and locations
- Emergency pause functionality
- Revenue collection and distribution

## Technical Architecture

Built entirely in Clarity smart contract language, the system uses:
- Map-based data structures for vehicle and toll point storage
- Principal-based authentication for secure access
- Event emission for transaction tracking
- Error handling with descriptive response codes

## Contract Functions

### Public Functions
- `register-vehicle`: Associate a vehicle with a wallet address
- `add-funds`: Deposit STX tokens to vehicle balance
- `withdraw-funds`: Remove funds from vehicle account
- `process-toll`: Charge toll fee for vehicle passage
- `create-toll-point`: Set up new toll collection location
- `update-toll-rate`: Modify pricing for existing toll point

### Read-Only Functions
- `get-vehicle-info`: Retrieve complete vehicle registration data
- `get-balance`: Check current prepaid balance
- `get-toll-point`: Query toll point configuration
- `get-toll-history`: View transaction records
- `check-vehicle-status`: Verify registration status

## Usage Workflow

1. **Vehicle Registration**: Owner registers vehicle with unique ID and initial deposit
2. **Balance Top-Up**: Add funds to vehicle account as needed
3. **Toll Processing**: Automated charge when vehicle passes toll point
4. **Balance Monitoring**: Check remaining balance and transaction history
5. **Fund Withdrawal**: Remove unused funds when needed

## Security Features

- Only vehicle owners can manage their registrations
- Authorized toll operators can process charges
- Balance verification before toll deduction
- Atomic transactions prevent double-spending
- Comprehensive error handling and validation

## Error Codes

- `u100`: Unauthorized access attempt
- `u101`: Vehicle not found in registry
- `u102`: Insufficient balance for toll payment
- `u103`: Toll point does not exist
- `u104`: Vehicle already registered
- `u105`: Invalid amount specified
- `u106`: Transfer failed
- `u107`: Toll point already exists
- `u108`: Vehicle inactive or suspended

## Development Setup

```bash
# Check contract syntax
clarinet check

# Run test suite
clarinet test

# Deploy to testnet
clarinet deploy
```

## License

MIT License - Open source blockchain infrastructure for public roads
