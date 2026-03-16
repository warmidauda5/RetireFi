
## Overview

RetireFi is a smart contract-based pension system that allows users to:

- **Create Pension Plans**: Set up personalized retirement savings with custom vesting periods
- **Secure Deposits**: Lock funds in smart contracts with time-based release mechanisms
- **Automatic Vesting**: Funds become available based on predefined schedules
- **Emergency Withdrawals**: Access funds early with penalty mechanisms
- **Beneficiary Management**: Designate beneficiaries for inheritance planning

## Features

### Core Functionality
- **Deposit Management**: Users can deposit STX tokens into their pension vault
- **Vesting Schedules**: Configurable vesting periods (minimum 1 year, maximum 40 years)
- **Partial Withdrawals**: Withdraw vested amounts without penalties
- **Emergency Access**: Early withdrawal with configurable penalty rates
- **Beneficiary System**: Assign and update beneficiaries for fund inheritance

### Security Features
- **Time-locked Funds**: Smart contract enforces vesting schedules
- **Owner-only Access**: Only the vault owner can withdraw their funds
- **Beneficiary Inheritance**: Secure transfer to designated beneficiaries
- **Penalty Mechanisms**: Discourages early withdrawals while allowing emergency access

## Smart Contract Architecture

The RetireFi system consists of a single main contract:

- **pension-vault.clar**: Main contract handling all pension vault operations

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) for testing environment

### Installation

```bash
# Clone the repository
git clone <your-repo-url>
cd RetireFi

# Install dependencies
npm install

# Check contract syntax
clarinet check
```

### Testing

```bash
# Run all tests
npm test

# Run specific test file
npm test -- pension-vault
```

## Usage

### Creating a Pension Vault

```clarity
;; Create a new pension vault with 5-year vesting period
(contract-call? .pension-vault create-vault u60 principal-beneficiary)
```

### Making Deposits

```clarity
;; Deposit 1000 STX into your vault
(contract-call? .pension-vault deposit u1000000000)
```

### Checking Vault Status

```clarity
;; Get your vault information
(contract-call? .pension-vault get-vault-info)
```

### Withdrawing Funds

```clarity
;; Withdraw 500 STX (if vested)
(contract-call? .pension-vault withdraw u500000000)
```

## Contract Functions

### Public Functions

- `create-vault(vesting-months, beneficiary)` - Create a new pension vault
- `deposit(amount)` - Add funds to your vault
- `withdraw(amount)` - Withdraw vested funds
- `emergency-withdraw(amount)` - Early withdrawal with penalty
- `update-beneficiary(new-beneficiary)` - Change vault beneficiary
- `claim-inheritance(vault-owner)` - Beneficiary claims inherited funds

### Read-only Functions

- `get-vault-info()` - Get your vault details
- `get-vested-amount()` - Check how much you can withdraw
- `calculate-penalty(amount)` - Calculate emergency withdrawal penalty

## Configuration

Key parameters can be configured:

- **Minimum Vesting Period**: 12 months
- **Maximum Vesting Period**: 480 months (40 years)
- **Emergency Withdrawal Penalty**: 15%
- **Minimum Deposit**: 1 STX

## Security Considerations

- Funds are locked in smart contracts and cannot be accessed by external parties
- Only the vault owner can withdraw their funds
- Beneficiaries can only claim funds after owner's account becomes inactive
- All operations are logged and verifiable on the blockchain

## Development

### Project Structure

```
RetireFi/
├── contracts/
│   └── pension-vault.clar
├── tests/
│   └── pension-vault_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

### Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `clarinet check && npm test`
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Disclaimer

This is experimental software. Use at your own risk. Always test thoroughly before deploying to mainnet.

---

Built with ❤️ on Stacks blockchain