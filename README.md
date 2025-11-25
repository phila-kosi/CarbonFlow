# CarbonFlow

A Clarity smart contract for the Stacks blockchain that enables continuous carbon credit streaming and real-time offset calculations for automated climate impact tracking.

## Overview

CarbonFlow provides a decentralized solution for managing carbon credits through time-based streaming mechanisms. Organizations can create carbon credit streams that distribute credits over time based on block height, while users can claim credits and record their carbon offsets on-chain for transparent climate impact tracking.

## Features

- **Carbon Credit Streaming**: Create time-based streams that release carbon credits at a specified rate per block
- **Precision Accounting**: Uses micro-credit units (1 credit = 1,000,000 micro-credits) for accurate fractional credit handling
- **Authorization Management**: Stream creators can authorize specific users to claim credits from their streams
- **Real-time Calculations**: Calculate available credits from active streams at any block height
- **Offset Recording**: Record carbon offset transactions with descriptions for transparency
- **Credit Transfers**: Direct peer-to-peer transfer of carbon credits between users
- **Stream Control**: Emitters can activate/deactivate streams as needed
- **Global Tracking**: Track total carbon credits offset across the entire platform

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v3
- **Contract Version**: 1.0.0
- **Epoch**: Latest
- **Precision**: 1,000,000 micro-credits per carbon credit

### Data Structures

#### Streams
Stores carbon credit stream configurations:
- `emitter`: Principal who created the stream
- `rate-per-block`: Micro-credits released per block
- `start-block`: Block height when stream begins
- `end-block`: Block height when stream ends
- `total-allocated`: Total micro-credits allocated to the stream
- `total-consumed`: Total micro-credits claimed from the stream
- `active`: Boolean status of the stream
- `metadata`: ASCII string describing the stream (max 256 chars)

#### Credit Balances
Tracks user carbon credit balances in micro-credits.

#### Offset Records
Records carbon offset transactions:
- `user`: Principal who recorded the offset
- `amount`: Micro-credits offset
- `block-height`: When the offset was recorded
- `stream-id`: Associated stream
- `description`: ASCII description of the offset (max 256 chars)

#### Stream Authorizations
Maps stream IDs and users to authorization status.

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- Node.js (v14 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CarbonFlow
```

2. Navigate to the contract directory:
```bash
cd CarbonFlow_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet --version
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Carbon Credit Stream

```clarity
;; Create a stream that releases 100 micro-credits per block
;; Duration: 1000 blocks
;; Total allocation: 50 carbon credits (50,000,000 micro-credits)
(contract-call? .CarbonFlow create-stream
    u100
    u1000
    u50
    "Renewable energy project Q1 2024")
```

### Authorizing Users

```clarity
;; Authorize a user to claim from stream #0
(contract-call? .CarbonFlow authorize-user
    u0
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Claiming Credits

```clarity
;; Claim 5,000 micro-credits from stream #0
(contract-call? .CarbonFlow claim-stream-credits
    u0
    u5000)
```

### Recording an Offset

```clarity
;; Record an offset of 10,000 micro-credits
(contract-call? .CarbonFlow record-offset
    u10000
    u0
    "Electric vehicle charging for 100 km")
```

### Transferring Credits

```clarity
;; Transfer 2,000 micro-credits to another user
(contract-call? .CarbonFlow transfer-credits
    u2000
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Checking Stream Status

```clarity
;; Get stream details
(contract-call? .CarbonFlow get-stream u0)

;; Calculate available credits
(contract-call? .CarbonFlow calculate-stream-credits u0)
```

### Checking Balances

```clarity
;; Get user's credit balance
(contract-call? .CarbonFlow get-balance tx-sender)

;; Get total global offsets
(contract-call? .CarbonFlow get-total-offsets)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-stream (stream-id uint)`
Retrieves stream configuration details for a given stream ID.

**Returns**: Optional stream data structure or none

#### `get-balance (user principal)`
Gets the carbon credit balance for a specific user.

**Returns**: Balance record with micro-credit amount

#### `calculate-stream-credits (stream-id uint)`
Calculates the currently available credits from a stream based on elapsed blocks.

**Returns**: `(ok uint)` with available micro-credits or error

#### `get-total-offsets ()`
Returns the total amount of carbon credits offset globally.

**Returns**: `(ok uint)` with total micro-credits offset

#### `get-offset-record (offset-id uint)`
Retrieves details of a specific offset transaction.

**Returns**: Optional offset record or none

#### `is-authorized (stream-id uint) (user principal)`
Checks if a user is authorized to claim from a specific stream.

**Returns**: Authorization record with boolean status

#### `micro-to-credits (micro-amount uint)`
Converts micro-credits to full credits for display purposes.

**Returns**: `(ok uint)` with credit amount

### Public Functions

#### `create-stream (rate-per-block uint) (duration-blocks uint) (total-credits uint) (metadata string-ascii)`
Creates a new carbon credit stream.

**Parameters**:
- `rate-per-block`: Micro-credits released per block
- `duration-blocks`: Stream duration in blocks
- `total-credits`: Total credits to allocate (will be converted to micro-credits)
- `metadata`: Description of the stream

**Returns**: `(ok uint)` with new stream-id or error

**Errors**:
- `err-invalid-parameters (u105)`: Invalid input parameters

#### `authorize-user (stream-id uint) (user principal)`
Authorizes a user to claim credits from a stream. Only callable by stream emitter.

**Returns**: `(ok true)` or error

**Errors**:
- `err-stream-not-found (u102)`: Stream doesn't exist
- `err-not-authorized (u101)`: Caller is not the stream emitter

#### `revoke-authorization (stream-id uint) (user principal)`
Revokes a user's authorization to claim from a stream. Only callable by stream emitter.

**Returns**: `(ok true)` or error

**Errors**:
- `err-stream-not-found (u102)`: Stream doesn't exist
- `err-not-authorized (u101)`: Caller is not the stream emitter

#### `claim-stream-credits (stream-id uint) (amount uint)`
Claims credits from a stream. Caller must be authorized or be the stream emitter.

**Parameters**:
- `stream-id`: ID of the stream to claim from
- `amount`: Micro-credits to claim

**Returns**: `(ok uint)` with claimed amount or error

**Errors**:
- `err-stream-not-found (u102)`: Stream doesn't exist
- `err-stream-inactive (u106)`: Stream is not active
- `err-not-authorized (u101)`: User not authorized to claim
- `err-insufficient-credits (u103)`: Not enough credits available

#### `record-offset (amount uint) (stream-id uint) (description string-ascii)`
Records a carbon offset transaction, consuming credits from the user's balance.

**Parameters**:
- `amount`: Micro-credits to offset
- `stream-id`: Associated stream ID
- `description`: Description of the offset activity

**Returns**: `(ok uint)` with offset-id or error

**Errors**:
- `err-stream-not-found (u102)`: Stream doesn't exist
- `err-insufficient-credits (u103)`: User doesn't have enough credits

#### `toggle-stream-status (stream-id uint)`
Toggles a stream's active status. Only callable by stream emitter.

**Returns**: `(ok true)` or error

**Errors**:
- `err-stream-not-found (u102)`: Stream doesn't exist
- `err-not-authorized (u101)`: Caller is not the stream emitter

#### `transfer-credits (amount uint) (recipient principal)`
Transfers credits directly from one user to another.

**Parameters**:
- `amount`: Micro-credits to transfer
- `recipient`: Recipient's principal address

**Returns**: `(ok true)` or error

**Errors**:
- `err-insufficient-credits (u103)`: Sender doesn't have enough credits
- `err-invalid-parameters (u105)`: Invalid amount (zero or negative)

## Error Codes

- `u100`: `err-owner-only` - Operation requires contract owner
- `u101`: `err-not-authorized` - Caller not authorized for this operation
- `u102`: `err-stream-not-found` - Stream ID does not exist
- `u103`: `err-insufficient-credits` - Not enough credits available
- `u104`: `err-stream-already-exists` - Stream ID already in use
- `u105`: `err-invalid-parameters` - Invalid function parameters
- `u106`: `err-stream-inactive` - Stream is not currently active

## Deployment Guide

### Local Deployment (Devnet)

1. Start the local development environment:
```bash
cd CarbonFlow_contract
clarinet integrate
```

2. The contract will be automatically deployed to the local devnet at startup.

3. Access the console for testing:
```bash
clarinet console
```

### Testnet Deployment

1. Configure your testnet settings in `CarbonFlow_contract/settings/Testnet.toml`

2. Ensure you have testnet STX in your deployer wallet

3. Deploy to testnet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply -p <deployment-plan> --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `CarbonFlow_contract/settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Generate deployment plan:
```bash
clarinet deployment generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployment apply -p <deployment-plan> --mainnet
```

### Post-Deployment

After deployment, note the contract address for integration:
```
<deployer-address>.CarbonFlow
```

## Security Notes

### Access Control
- **Stream Creation**: Any principal can create streams, becoming the emitter
- **Authorization Management**: Only stream emitters can authorize/revoke users
- **Stream Control**: Only stream emitters can toggle stream active status
- **Credit Claims**: Only authorized users or stream emitters can claim from a stream
- **Transfers**: Users can only transfer their own credits

### Critical Considerations

1. **Precision**: All credit amounts are stored in micro-credits (10^6 precision). Always convert user-facing values appropriately.

2. **Stream Calculations**: Available credits are calculated based on block height. Ensure clients properly handle block progression.

3. **Authorization**: Stream emitters have perpetual access to claim from their own streams regardless of authorization settings.

4. **Irreversible Offsets**: Offset records are permanent and cannot be reversed. Ensure accuracy before recording.

5. **No Credit Burning**: Credits are not destroyed when offset; they're transferred from user balance to the global offset counter.

6. **Stream Immutability**: Stream parameters (rate, duration, allocation) cannot be changed after creation. Only the active status can be toggled.

7. **Balance Checks**: All functions that consume credits include balance checks to prevent negative balances.

8. **Integer Overflow**: Clarity provides built-in overflow protection for arithmetic operations.

### Best Practices

- Always validate stream parameters before creation
- Authorize users explicitly; authorization is not granted by default
- Monitor stream consumption to ensure credits last the intended duration
- Use descriptive metadata for streams and offsets for transparency
- Convert micro-credits to full credits for user interfaces to improve readability
- Implement frontend validation to prevent invalid transactions
- Consider gas costs when performing bulk operations

### Audit Status

This contract has not undergone a formal security audit. Users should conduct their own security review before deploying to mainnet or handling significant value.

## License

This project is provided as-is for educational and development purposes.

## Contributing

Contributions are welcome. Please ensure all tests pass before submitting pull requests.

## Support

For issues, questions, or contributions, please open an issue in the repository.
