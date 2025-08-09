# VaultLock Smart Contract

A time-locked STX vault system built on the Stacks blockchain using Clarity smart contracts. VaultLock allows users to securely deposit STX tokens for predetermined time periods, creating a decentralized time-lock mechanism with customizable metadata.

## 🔍 Overview

VaultLock is a decentralized time-lock vault system that enables users to:
- Lock STX tokens for specific time periods
- Earn discipline in holding assets
- Create custom vault metadata
- Track multiple vaults per user
- Ensure secure, automated unlocking

The contract is built with security-first principles and follows Clarity best practices for the Stacks blockchain.

## ✨ Features

### Core Features
- **Time-Locked Deposits**: Lock STX tokens for 1 day to 1 year
- **Custom Metadata**: Add names and descriptions to vaults
- **Multi-Vault Support**: Create multiple vaults per user
- **Automated Unlocking**: Vaults automatically become withdrawable after lock period
- **Emergency Controls**: Contract owner emergency withdrawal capability

### Technical Features
- **Gas Optimized**: Efficient data structures and minimal computational overhead
- **Comprehensive Error Handling**: Clear error messages for all failure cases
- **Read-Only Analytics**: Detailed vault and contract statistics
- **User-Friendly Queries**: Easy vault discovery and time tracking

## 🚀 Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) for local development
- [Stacks CLI](https://github.com/hirosystems/stacks.js) for deployment
- Node.js and npm (for testing utilities)

### Setup
```bash
# Clone the repository
git clone https://github.com/your-username/vaultlock
cd vaultlock

# Initialize Clarinet project
clarinet new vaultlock-project
cd vaultlock-project

# Copy the contract
cp ../vaultlock.clar contracts/

# Update Clarinet.toml
```

Add to your `Clarinet.toml`:
```toml
[contracts.vaultlock]
path = "contracts/vaultlock.clar"
```

## 📖 Usage

### Creating a Vault

```clarity
;; Create a vault with 1000 microSTX for 30 days
(contract-call? .vaultlock create-vault 
  u1000000
  u4320  ;; 30 days in blocks (144 blocks/day * 30)
  "My Savings Vault"
  "Long-term savings for future goals")
```

### Checking Vault Status

```clarity
;; Get vault information
(contract-call? .vaultlock get-vault-info u0)

;; Check if vault is unlocked
(contract-call? .vaultlock is-vault-unlocked u0)

;; Get time remaining (in blocks)
(contract-call? .vaultlock get-time-remaining u0)
```

### Withdrawing from Vault

```clarity
;; Withdraw from vault (only after unlock time)
(contract-call? .vaultlock withdraw-vault u0)
```

### Querying User Data

```clarity
;; Get all vaults for a user
(contract-call? .vaultlock get-user-vaults 'SP1ABCD...)

;; Get user's vault count
(contract-call? .vaultlock get-user-vault-count 'SP1ABCD...)
```

## 🔧 Contract Functions

### Public Functions

#### `create-vault`
Creates a new time-locked vault.
```clarity
(create-vault (amount uint) (lock-duration uint) (name (string-ascii 64)) (description (string-ascii 256)))
```
- **Parameters**:
  - `amount`: STX amount in microSTX (1 STX = 1,000,000 microSTX)
  - `lock-duration`: Lock period in blocks (144 blocks ≈ 1 day)
  - `name`: Vault name (max 64 characters)
  - `description`: Vault description (max 256 characters)
- **Returns**: `(ok vault-id)` on success
- **Requirements**: 
  - Amount > 0
  - Duration between 144 and 52,560 blocks
  - Sufficient STX balance

#### `withdraw-vault`
Withdraws STX from an unlocked vault.
```clarity
(withdraw-vault (vault-id uint))
```
- **Parameters**: `vault-id`: ID of the vault to withdraw from
- **Returns**: `(ok amount)` on success
- **Requirements**: 
  - Must be vault owner
  - Vault must be unlocked
  - Vault must be active

#### `emergency-withdraw`
Emergency withdrawal function (contract owner only).
```clarity
(emergency-withdraw (vault-id uint))
```
- **Parameters**: `vault-id`: ID of the vault
- **Returns**: `(ok amount)` on success
- **Requirements**: Must be contract owner

### Read-Only Functions

#### `get-vault-info`
Retrieves complete vault information.
```clarity
(get-vault-info (vault-id uint))
```
- **Returns**: Vault data including owner, amount, lock/unlock heights, and status

#### `get-vault-metadata`
Gets vault name and description.
```clarity
(get-vault-metadata (vault-id uint))
```
- **Returns**: Vault metadata (name and description)

#### `get-user-vaults`
Lists all vault IDs for a user.
```clarity
(get-user-vaults (user principal))
```
- **Returns**: List of vault IDs owned by the user

#### `is-vault-unlocked`
Checks if a vault is ready for withdrawal.
```clarity
(is-vault-unlocked (vault-id uint))
```
- **Returns**: `true` if vault is unlocked, `false` otherwise

#### `get-time-remaining`
Calculates blocks remaining until unlock.
```clarity
(get-time-remaining (vault-id uint))
```
- **Returns**: Number of blocks until vault unlocks (0 if already unlocked)

#### `get-contract-stats`
Provides contract-wide statistics.
```clarity
(get-contract-stats)
```
- **Returns**: Total vaults, total locked STX, and contract balance

## ❌ Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `ERR-NOT-AUTHORIZED` | User not authorized for this action |
| 101 | `ERR-VAULT-NOT-FOUND` | Vault ID does not exist |
| 102 | `ERR-VAULT-STILL-LOCKED` | Vault is still within lock period |
| 103 | `ERR-INSUFFICIENT-BALANCE` | User has insufficient STX balance |
| 104 | `ERR-INVALID-DURATION` | Lock duration outside valid range |
| 105 | `ERR-VAULT-ALREADY-EXISTS` | Vault with this ID already exists |
| 106 | `ERR-ZERO-AMOUNT` | Cannot create vault with zero amount |

## 🔒 Security Considerations

### Access Control
- Vault ownership is strictly enforced
- Only vault owners can withdraw their funds
- Emergency functions restricted to contract owner

### Time Lock Security
- Lock periods are immutable once set
- Minimum lock period prevents spam attacks
- Maximum lock period prevents indefinite locks

### Financial Security
- STX transfers use native Stacks functions
- Balance checks prevent overdrafts
- Contract holds funds securely during lock period

### Best Practices
- Always verify vault ownership before operations
- Check unlock status before attempting withdrawals
- Use appropriate lock durations for your use case
- Keep track of vault IDs for future reference

## 🧪 Testing

### Unit Tests

Create test files in `tests/` directory:

```typescript
// tests/vaultlock_test.ts
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Can create a vault successfully",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        
        let block = chain.mineBlock([
            Tx.contractCall('vaultlock', 'create-vault', [
                types.uint(1000000),
                types.uint(144),
                types.ascii("Test Vault"),
                types.ascii("A test vault")
            ], deployer.address)
        ]);
        
        assertEquals(block.receipts.length, 1);
        assertEquals(block.receipts[0].result.expectOk(), types.uint(0));
    },
});
```

### Running Tests
```bash
clarinet test
```

### Integration Testing
```bash
# Start local devnet
clarinet integrate

# Deploy and test contract interactions
# Use Stacks CLI or web interface for manual testing
```

## 🚀 Deployment

### Testnet Deployment
```bash
# Configure your Stacks CLI
stx make_keychain -t

# Deploy to testnet
stx deploy_contract vaultlock vaultlock.clar --testnet
```

### Mainnet Deployment
```bash
# Deploy to mainnet (ensure thorough testing first)
stx deploy_contract vaultlock vaultlock.clar --mainnet
```

### Post-Deployment Verification
1. Verify contract deployment on Stacks Explorer
2. Test basic functions with small amounts
3. Monitor contract events and transactions
4. Set up monitoring for contract health

## 🤝 Contributing

We welcome contributions! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass (`clarinet test`)
6. Update documentation as needed
7. Commit your changes (`git commit -m 'Add amazing feature'`)
8. Push to the branch (`git push origin feature/amazing-feature`)
9. Open a Pull Request

### Development Guidelines
- Follow Clarity coding standards
- Write comprehensive tests
- Update documentation for new features
- Use clear, descriptive commit messages
- Ensure backward compatibility when possible