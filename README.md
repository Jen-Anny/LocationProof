# LocationProof

A privacy-preserving location verification system built on the Stacks blockchain using Clarity smart contracts. LocationProof confirms a user is within a geographic area without revealing their precise address or location history.

## Overview

LocationProof uses zone-based verification with trusted verifiers to maintain user privacy while providing cryptographic proof of location presence. The system stores only the current location proof, preventing the accumulation of location history on-chain.

## Features

- **Privacy-Preserving Verification**: Confirms presence in geographic zones without storing exact coordinates or location history
- **Zone-Based System**: Define geographic areas (districts, postal codes, regions) rather than precise locations
- **Authorized Verifiers**: Trusted entities can validate location proofs without accessing sensitive location data
- **Time-Limited Proofs**: Location proofs expire after a configurable period (default: 24 hours)
- **Proof Hash Integrity**: Uses cryptographic hashes to verify off-chain location data integrity
- **No Location History**: Each new proof overwrites the previous one, preventing historical tracking
- **Access Control**: Contract owner manages zones and authorized verifiers
- **Zone Verification Records**: Track which users have been verified for specific zones

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v3
- **Contract Version**: 1.0.0
- **Default Proof Validity**: 144 blocks (approximately 24 hours, assuming 10 minutes per block)

### Data Structures

**Zones**
```clarity
{
  name: string-ascii 64,
  verifier: principal,
  active: bool,
  created-at: uint
}
```

**Location Proofs**
```clarity
{
  zone-id: uint,
  verified-at: uint,
  expires-at: uint,
  proof-hash: buff 32
}
```

**Zone Verifications**
```clarity
{
  verified: bool,
  last-verified: uint
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher, optional for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LocationProof
```

2. Navigate to the contract directory:
```bash
cd LocationProof_contract
```

3. Install dependencies (if using Node.js for testing):
```bash
npm install
```

4. Check the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Registering a Geographic Zone

Contract owner registers a new zone with an assigned verifier:

```clarity
(contract-call? .LocationProof register-zone "Downtown District" 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u1) - the zone-id
```

### Authorizing a Verifier

Contract owner authorizes a principal to verify location proofs:

```clarity
(contract-call? .LocationProof authorize-verifier 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok true)
```

### Submitting a Location Proof

User submits a proof that they are in a specific zone:

```clarity
(contract-call? .LocationProof submit-location-proof
  u1
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)
;; Returns: (ok true)
```

The proof-hash should be generated off-chain from signed GPS data or other location verification mechanisms.

### Verifying User Location

Authorized verifier confirms a user's location in a zone:

```clarity
(contract-call? .LocationProof verify-user-location
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  u1)
;; Returns: (ok true)
```

### Checking Valid Zone Proof

Check if a user has a valid (non-expired) proof for a specific zone:

```clarity
(contract-call? .LocationProof has-valid-zone-proof
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  u1)
;; Returns: true or false
```

### Checking General Location Verification

Check if a user has any valid location proof (without revealing which zone):

```clarity
(contract-call? .LocationProof is-location-verified
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
;; Returns: true or false
```

## Contract Functions Documentation

### Public Functions

#### register-zone
```clarity
(define-public (register-zone (name (string-ascii 64)) (verifier principal)))
```
Registers a new geographic zone. Only callable by contract owner.

**Parameters:**
- `name`: Human-readable zone name (max 64 ASCII characters)
- `verifier`: Principal authorized to verify this zone

**Returns:** `(ok zone-id)` or error

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner

---

#### authorize-verifier
```clarity
(define-public (authorize-verifier (verifier principal)))
```
Authorizes a principal to verify location proofs. Only callable by contract owner.

**Parameters:**
- `verifier`: Principal to authorize

**Returns:** `(ok true)` or error

---

#### revoke-verifier
```clarity
(define-public (revoke-verifier (verifier principal)))
```
Revokes verifier authorization. Only callable by contract owner.

**Parameters:**
- `verifier`: Principal to revoke

**Returns:** `(ok true)` or error

---

#### submit-location-proof
```clarity
(define-public (submit-location-proof (zone-id uint) (proof-hash (buff 32))))
```
Submits a location proof for a specific zone. Overwrites any existing proof to prevent location history accumulation.

**Parameters:**
- `zone-id`: ID of the zone to prove presence in
- `proof-hash`: 32-byte hash of off-chain verification data

**Returns:** `(ok true)` or error

**Errors:**
- `err-zone-not-found (u102)`: Zone doesn't exist or is inactive
- `err-not-authorized (u101)`: Zone's verifier is not authorized

---

#### verify-user-location
```clarity
(define-public (verify-user-location (user principal) (zone-id uint)))
```
Allows an authorized verifier to confirm a user's location for a zone. Only callable by the zone's designated verifier.

**Parameters:**
- `user`: Principal to verify
- `zone-id`: Zone to verify presence in

**Returns:** `(ok true)` or error

**Errors:**
- `err-zone-not-found (u102)`: Zone doesn't exist
- `err-not-authorized (u101)`: Caller is not the zone's verifier or not authorized

---

#### deactivate-zone
```clarity
(define-public (deactivate-zone (zone-id uint)))
```
Deactivates a zone, preventing new proofs. Only callable by contract owner.

**Parameters:**
- `zone-id`: ID of zone to deactivate

**Returns:** `(ok true)` or error

---

#### set-proof-validity-period
```clarity
(define-public (set-proof-validity-period (blocks uint)))
```
Updates the proof validity period. Only callable by contract owner.

**Parameters:**
- `blocks`: Number of blocks a proof remains valid

**Returns:** `(ok true)` or error

---

### Read-Only Functions

#### has-valid-zone-proof
```clarity
(define-read-only (has-valid-zone-proof (user principal) (zone-id uint)))
```
Checks if a user has a valid, non-expired proof for a specific zone.

**Returns:** `true` if valid proof exists, `false` otherwise

---

#### is-location-verified
```clarity
(define-read-only (is-location-verified (user principal)))
```
Checks if a user has any valid location proof without revealing which zone.

**Returns:** `true` if any valid proof exists, `false` otherwise

---

#### get-zone-info
```clarity
(define-read-only (get-zone-info (zone-id uint)))
```
Retrieves zone information.

**Returns:** Zone data or `none`

---

#### check-zone-verification
```clarity
(define-read-only (check-zone-verification (user principal) (zone-id uint)))
```
Checks verification status for a user in a specific zone.

**Returns:** `{verified: bool, last-verified: uint}`

---

#### get-proof-validity-period
```clarity
(define-read-only (get-proof-validity-period))
```
Gets the current proof validity period in blocks.

**Returns:** `(ok blocks)`

---

#### is-authorized-verifier
```clarity
(define-read-only (is-authorized-verifier (verifier principal)))
```
Checks if a principal is an authorized verifier.

**Returns:** `true` if authorized, `false` otherwise

---

#### get-user-proof
```clarity
(define-read-only (get-user-proof (user principal)))
```
Retrieves a user's current location proof.

**Returns:** Proof data or `none`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL:
```clarity
(contract-call? .LocationProof register-zone "Test Zone" tx-sender)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Review contract thoroughly and ensure all security considerations are addressed

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

4. Verify the contract on a Stacks explorer

## Security Notes

### Privacy Considerations

- **No Location History**: The contract intentionally overwrites previous proofs to prevent on-chain location tracking
- **Zone-Based Verification**: Only zone-level information is stored, not precise coordinates
- **Proof Hash**: Actual location data remains off-chain; only a cryptographic hash is stored
- **Temporal Limitation**: Proofs expire, limiting the temporal scope of location claims

### Access Control

- **Contract Owner Privileges**: The deployer has exclusive rights to:
  - Register new zones
  - Authorize/revoke verifiers
  - Deactivate zones
  - Modify proof validity periods

- **Verifier Responsibilities**: Authorized verifiers must:
  - Implement secure off-chain verification mechanisms
  - Validate location data before approving proofs
  - Protect user privacy during verification process

### Smart Contract Security

- **Input Validation**: All public functions validate inputs and check authorization
- **Error Handling**: Comprehensive error codes for debugging and security
- **Immutable Owner**: The contract owner is set at deployment and cannot be changed
- **No Reentrancy**: Clarity's design prevents reentrancy attacks
- **Type Safety**: Clarity's strong typing prevents many common vulnerabilities

### Operational Security

- **Verifier Trust Model**: The system relies on authorized verifiers acting honestly. Choose verifiers carefully
- **Off-Chain Dependencies**: Location verification happens off-chain. Ensure secure channels for proof generation
- **Proof Hash Integrity**: Use cryptographically secure hash functions for proof-hash generation
- **Time Synchronization**: Proof expiration depends on block height, not wall-clock time
- **Zone Deactivation**: Deactivate compromised zones immediately to prevent abuse

### Recommendations

1. **Multi-Signature Owner**: Consider using a multi-sig wallet for contract owner operations
2. **Verifier Rotation**: Periodically review and rotate authorized verifiers
3. **Audit Trail**: Monitor contract events for suspicious activity
4. **Proof Validity**: Choose appropriate proof validity periods based on use case requirements
5. **Off-Chain Security**: Implement secure GPS spoofing detection in off-chain verification
6. **Zone Design**: Define zones at appropriate granularity for your privacy requirements

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation requires contract owner privileges |
| u101 | err-not-authorized | Caller is not authorized for this operation |
| u102 | err-zone-not-found | Zone does not exist or is inactive |
| u103 | err-invalid-proof | Proof validation failed |
| u104 | err-proof-expired | Location proof has expired |
| u105 | err-already-verified | User already has verification for this zone |

## License

Please refer to the LICENSE file in the repository.

## Contributing

Contributions are welcome. Please ensure all changes include appropriate tests and documentation updates.

## Support

For issues, questions, or contributions, please open an issue on the project repository.
