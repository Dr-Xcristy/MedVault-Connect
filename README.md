# MedVault Records

A decentralized medical records management system built on the Stacks blockchain using Clarity smart contracts. MedVault enables patients to maintain complete control over their medical data while providing secure, permission-based access to healthcare providers.

## Overview

MedVault Records implements a privacy-first approach to medical data management where:
- **Patients own their data**: Complete control over who can access medical records
- **Off-chain storage**: Sensitive medical data is stored encrypted on IPFS/Arweave
- **On-chain access control**: Smart contract manages permissions and access grants
- **Provider workflow**: Healthcare providers can request access, which patients can approve or deny

## Architecture

The system uses a hybrid approach:
- **Smart Contract**: Manages access control, permissions, and metadata
- **Off-chain Storage**: Encrypted medical data stored on IPFS/Arweave
- **Access Control**: Granular permissions with optional expiration dates

## Features

### Core Functionality
- ✅ Create and manage medical records
- ✅ Request-based access control system
- ✅ Time-based access expiration
- ✅ Granular permission management
- ✅ Comprehensive input validation
- ✅ Anti-fraud protections

### Access Control Flow
1. **Record Creation**: Patients create records with encrypted off-chain data
2. **Access Request**: Healthcare providers request access to specific records
3. **Grant/Deny**: Patients approve or deny access requests
4. **Time-limited Access**: Optional expiration dates for granted permissions
5. **Revocation**: Patients can revoke access at any time

## Contract Functions

### Public Functions

#### `create-record`
Creates a new medical record entry.
```clarity
(create-record (ipfs-hash (string-ascii 256)) (current-timestamp uint))
```
- **Parameters**: IPFS hash of encrypted data, current timestamp
- **Returns**: New record ID
- **Access**: Any user (becomes record owner)

#### `update-record-ipfs-hash`
Updates the IPFS hash for an existing record.
```clarity
(update-record-ipfs-hash (record-id uint) (new-ipfs-hash (string-ascii 256)) (current-timestamp uint))
```
- **Parameters**: Record ID, new IPFS hash, current timestamp
- **Returns**: Success boolean
- **Access**: Record owner only

#### `request-access`
Requests access to a patient's medical record.
```clarity
(request-access (record-id uint) (message (string-ascii 256)) (current-timestamp uint))
```
- **Parameters**: Record ID, optional message to patient, current timestamp
- **Returns**: Success boolean
- **Access**: Any user except record owner

#### `grant-access`
Grants access to a healthcare provider (requires pending request).
```clarity
(grant-access (record-id uint) (provider-address principal) (access-type uint) (expiration-date uint) (current-timestamp uint))
```
- **Parameters**: Record ID, provider address, access type, expiration date (0 = indefinite), current timestamp
- **Returns**: Success boolean
- **Access**: Record owner only

#### `revoke-access`
Revokes previously granted access.
```clarity
(revoke-access (record-id uint) (provider-address principal))
```
- **Parameters**: Record ID, provider address
- **Returns**: Success boolean
- **Access**: Record owner only

#### `deny-access-request`
Denies a pending access request.
```clarity
(deny-access-request (record-id uint) (provider-address principal))
```
- **Parameters**: Record ID, provider address
- **Returns**: Success boolean
- **Access**: Record owner only

### Read-Only Functions

#### `get-record`
Retrieves record information.
```clarity
(get-record (record-id uint))
```

#### `check-access`
Checks if a provider has valid (non-expired) access.
```clarity
(check-access (record-id uint) (provider-address principal) (current-timestamp uint))
```

#### `check-pending-request`
Checks for pending access requests.
```clarity
(check-pending-request (record-id uint) (provider-address principal))
```

#### `has-valid-access`
Utility function to check if access is currently valid.
```clarity
(has-valid-access (record-id uint) (provider-address principal) (current-timestamp uint))
```

## Constants

### Access Types
- `ACCESS-TYPE-READ-ONLY` (1): Read-only access to medical records
- `ACCESS-TYPE-FULL-ACCESS` (2): Full access (placeholder for future extension)

### Error Codes
- `ERR-NOT-AUTHORIZED` (1001): Unauthorized operation
- `ERR-RECORD-NOT-FOUND` (1002): Record does not exist
- `ERR-ALREADY-GRANTED` (1003): Access already granted
- `ERR-NO-PENDING-ACCESS` (1004): No pending access request
- `ERR-NOT-RECORD-OWNER` (1005): Not the record owner
- `ERR-NO-ACTIVE-ACCESS` (1006): No active access to revoke
- `ERR-INVALID-RECORD-ID` (1007): Invalid record identifier
- `ERR-PENDING-ACCESS-EXISTS` (1008): Pending request already exists
- `ERR-INVALID-PROVIDER-ADDRESS` (1009): Invalid provider address
- `ERR-SELF-GRANT` (1010): Cannot grant access to self
- `ERR-INVALID-IPFS-HASH` (1011): Invalid IPFS hash format
- `ERR-ACCESS-EXPIRED` (1012): Access permission has expired

## Data Structures

### Patient Records
```clarity
{
  owner: principal,           // Record owner (patient)
  ipfs-hash: (string-ascii 256), // IPFS hash of encrypted data
  creation-date: uint,        // Record creation timestamp
  last-update-date: uint      // Last update timestamp
}
```

### Granted Access
```clarity
{
  granted-by: principal,      // Who granted the access
  access-type: uint,          // Type of access granted
  grant-date: uint,           // When access was granted
  expiration-date: uint       // Access expiration (0 = indefinite)
}
```

### Pending Requests
```clarity
{
  request-date: uint,         // When request was made
  message: (string-ascii 256) // Optional message from provider
}
```

## Security Features

### Input Validation
- ✅ IPFS hash format validation
- ✅ Timestamp range validation (2022-2106)
- ✅ Access type validation against defined constants
- ✅ Principal address validation
- ✅ Message length validation
- ✅ Expiration date future validation

### Access Controls
- ✅ Owner-only record management
- ✅ Self-grant prevention
- ✅ Duplicate request prevention
- ✅ Time-based access expiration
- ✅ Request-approve workflow enforcement

## Usage Example

### 1. Create a Medical Record
```clarity
(contract-call? .medvault-records create-record "QmHash123..." u1672531200)
;; Returns: (ok u1) - Record ID 1 created
```

### 2. Provider Requests Access
```clarity
(contract-call? .medvault-records request-access u1 "Emergency treatment required" u1672531200)
;; Returns: (ok true) - Request submitted
```

### 3. Patient Grants Access
```clarity
(contract-call? .medvault-records grant-access u1 'SP1PROVIDER... u1 u1672617600 u1672531200)
;; Returns: (ok true) - Read-only access granted until Jan 2, 2023
```

### 4. Check Access Status
```clarity
(contract-call? .medvault-records check-access u1 'SP1PROVIDER... u1672531200)
;; Returns: (ok (some {granted-by: 'SP1PATIENT..., access-type: u1, ...}))
```

## Development Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/clarinet)

### Installation
```bash
# Clone the repository
git clone <repository-url>
cd medvault-records

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Generate deployment plans
clarinet deployments generate --testnet
```

### Testing
```bash
# Run all tests
clarinet test

# Check contract without running tests
clarinet check

# Interactive console for testing
clarinet console
```

## Deployment

### Testnet Deployment
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment
```bash
clarinet deployments apply --mainnet
```

## Privacy Considerations

### Off-chain Data Storage
- Medical data is **never** stored on-blockchain
- All sensitive information is encrypted before IPFS/Arweave storage
- Only IPFS hashes and access permissions are stored on-chain
- Patients control encryption keys

### Access Patterns
- Zero-knowledge proof integration possible for advanced privacy
- Minimal metadata exposure
- Patient-controlled data sharing
- Audit trail for all access grants/revocations

## Integration Guide

### Frontend Integration
```javascript
// Example using Stacks.js
import { openContractCall } from '@stacks/connect';

const requestAccess = async (recordId, message) => {
  await openContractCall({
    contractAddress: 'SP...',
    contractName: 'medvault-records',
    functionName: 'request-access',
    functionArgs: [
      uintCV(recordId),
      stringAsciiCV(message),
      uintCV(Math.floor(Date.now() / 1000))
    ]
  });
};
```

### IPFS Integration
```javascript
// Example IPFS data upload
const uploadMedicalData = async (encryptedData) => {
  const ipfs = create({ host: 'ipfs.infura.io', port: 5001, protocol: 'https' });
  const result = await ipfs.add(encryptedData);
  return result.path; // Use this hash in create-record
};
```

## Roadmap

### Phase 1 (Current)
- ✅ Basic access control system
- ✅ Request/approve workflow
- ✅ Time-based expiration
- ✅ Comprehensive input validation

### Phase 2 (Planned)
- 🔄 Emergency access protocols
- 🔄 Multi-signature approvals for sensitive data
- 🔄 Integration with healthcare provider verification
- 🔄 Audit trail enhancements

### Phase 3 (Future)
- 🔄 Zero-knowledge proof integration
- 🔄 Cross-chain compatibility
- 🔄 AI-powered access recommendations
- 🔄 Regulatory compliance modules

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Guidelines
- Follow Clarity best practices
- Add comprehensive tests for new features
- Update documentation for API changes
- Ensure `clarinet check` passes without warnings

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Security

### Reporting Vulnerabilities
Please report security vulnerabilities to [security@medvault.com](mailto:security@medvault.com).

### Audit Status
- ⏳ **Pending**: Professional security audit
- ✅ **Completed**: Internal code review
- ✅ **Completed**: Input validation assessment

## Support

- **Documentation**: [docs.medvault.com](https://docs.medvault.com)
- **Community**: [Discord](https://discord.gg/medvault)
- **Issues**: [GitHub Issues](https://github.com/medvault/records/issues)

---

**Disclaimer**: This software is provided as-is for educational and development purposes. Ensure compliance with relevant healthcare regulations (HIPAA, GDPR, etc.) in your jurisdiction before production use.