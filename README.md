
FranSafe is a transparent blockchain-based escrow system designed for franchise operations. It automates royalty payments, manages franchise agreements, and ensures transparent financial transactions between franchisors and franchisees.

## Features

### Core Functionality
- **Franchise Registration**: Secure registration of franchise agreements
- **Escrow Management**: Automated holding and release of funds
- **Royalty Payments**: Transparent percentage-based royalty calculations
- **Payment Tracking**: Complete transaction history and audit trails
- **Agreement Management**: Digital franchise agreement storage and validation

### Key Benefits
- **Transparency**: All transactions recorded on blockchain
- **Automation**: Reduces manual intervention in royalty payments
- **Security**: Funds held in secure escrow until conditions are met
- **Trust**: Immutable records prevent disputes
- **Efficiency**: Streamlined franchise payment processes

## Smart Contract Architecture

### Main Contract: `franchise-escrow.clar`
The core contract manages:
- Franchise agreement creation and storage
- Escrow fund management
- Royalty payment calculations
- Payment release mechanisms
- Agreement status tracking

## Data Structures

### Franchise Agreement
```clarity
{
  franchisor: principal,
  franchisee: principal, 
  royalty-rate: uint,
  escrow-amount: uint,
  agreement-status: uint,
  creation-block: uint
}
```

### Payment Record
```clarity
{
  franchise-id: uint,
  amount: uint,
  payment-type: uint,
  timestamp: uint,
  status: uint
}
```

## Usage

### For Franchisors
1. Register franchise agreement with terms
2. Set royalty rates and escrow requirements
3. Monitor franchisee payments
4. Release funds upon agreement fulfillment

### For Franchisees
1. Accept franchise agreements
2. Deposit escrow funds
3. Make regular royalty payments
4. Track payment history

## Installation & Setup

1. Clone the project
2. Install Clarinet: `npm install -g @hirosystems/clarinet`
3. Navigate to project directory: `cd fransafe`
4. Check contracts: `clarinet check`
5. Run tests: `clarinet test`

## Contract Functions

### Public Functions
- `create-franchise-agreement`: Create new franchise agreement
- `deposit-escrow`: Deposit funds to escrow
- `make-royalty-payment`: Process royalty payment
- `release-escrow`: Release escrowed funds
- `update-agreement-status`: Modify agreement status

### Read-Only Functions
- `get-franchise-details`: Retrieve franchise information
- `get-payment-history`: View payment records
- `calculate-royalty`: Compute royalty amount
- `get-escrow-balance`: Check escrow balance

## Error Codes

- `u100`: Unauthorized access
- `u101`: Invalid franchise ID
- `u102`: Insufficient funds
- `u103`: Agreement not active
- `u104`: Invalid royalty rate
- `u105`: Escrow already released

## Security Features

- Principal-based access control
- Input validation for all parameters
- Safe arithmetic operations
- State consistency checks
- Reentrancy protection

## Testing

Run the test suite:
```bash
clarinet test
```

## Development

Check contract syntax:
```bash
clarinet check
```

## License

MIT License - See LICENSE file for details

## Contributing

1. Fork the repository
2. Create feature branch
3. Make changes and test
4. Submit pull request

## Support

For support and questions, please open an issue in the repository.