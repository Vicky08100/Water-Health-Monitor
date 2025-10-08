# HydroChain: Blockchain-Based Water Quality Monitoring & Compliance System

## Overview

HydroChain is a decentralized platform built on the Stacks blockchain for transparent water quality tracking and compliance monitoring. The system integrates IoT sensor data with certified laboratory verification to ensure environmental safety standards are met and publicly verifiable.

## Core Features

### Decentralized Water Quality Monitoring
- Real-time water quality data submission from authorized IoT sensors
- Immutable recording of pH, oxygen levels, turbidity, temperature, conductivity, and TDS measurements
- Geographic tracking of monitoring sites with precise coordinate validation
- Multi-site monitoring capability with unique site identification

### Verification and Compliance
- Two-tier verification system with authorized operators and administrators
- Automated compliance checking against WHO and EPA safety standards
- Comprehensive compliance reports for regulatory purposes
- Verification audit trails with principal attribution

### Governance and Access Control
- Multi-administrator governance model with role-based permissions
- Owner-controlled platform administration
- Authorized sensor operator registry
- Certified laboratory facility database

## Architecture

### Data Structures

**Quality Readings Map**
Stores water quality measurements indexed by site ID and timestamp:
- pH value (scaled by 100, e.g., 7.50 = 750)
- Oxygen level (mg/L scaled by 100)
- Turbidity (NTU scaled by 10)
- Temperature (Celsius scaled by 100)
- Conductivity (microsiemens/cm)
- Total Dissolved Solids (ppm)
- Verification status and verifier principal

**Monitoring Sites Map**
Contains registered water monitoring locations:
- Site name and identification
- GPS coordinates (latitude/longitude scaled by 1,000,000)
- Water body type classification
- Active/inactive status

**Laboratory Facilities Map**
Registry of certified testing laboratories:
- Laboratory name and physical address
- Active certification status
- Sequential identification system

### Access Control Hierarchy

1. **Owner**: Full platform control, ownership transfer, admin management
2. **Administrators**: Site/lab management, operator authorization, data verification
3. **Sensor Operators**: Quality reading submission only
4. **Public**: Read-only access to all data

## Safety Standards

The contract enforces the following water quality thresholds:

| Parameter | Safe Range | Notes |
|-----------|------------|-------|
| pH | 6.50 - 8.50 | Standard drinking water range |
| Dissolved Oxygen | ≥ 4.0 mg/L | Minimum for aquatic life |
| Turbidity | ≤ 10 NTU | Maximum for safe drinking water |
| Temperature | ≤ 35°C | Maximum safe temperature |

## Public Functions

### Administrative Functions

**initialize-platform**
- Initializes platform settings (reserved for future upgrades)
- Access: Owner only

**grant-admin-role (new-admin principal)**
- Grants administrative privileges to a principal
- Access: Owner or existing admin
- Limit: Maximum 10 administrators

**revoke-admin-role (admin-to-remove principal)**
- Revokes administrative privileges
- Access: Owner only

**authorize-sensor-operator (operator principal)**
- Authorizes a principal to submit sensor data
- Access: Owner or admin

**revoke-sensor-operator (operator principal)**
- Revokes sensor operator authorization
- Access: Owner or admin

**register-lab-facility (lab-name string, lab-address string)**
- Registers a new certified laboratory
- Access: Owner or admin
- Returns: New lab ID

**deactivate-lab-facility (lab-id uint)**
- Deactivates a laboratory's certification
- Access: Owner or admin

**create-monitoring-site (site-name string, lat int, lon int, water-type string)**
- Creates a new water monitoring site
- Access: Owner or admin
- Returns: New site ID
- Validates: Coordinates and water type

**deactivate-monitoring-site (site-id uint)**
- Deactivates a monitoring site
- Access: Owner or admin

### Data Submission Functions

**submit-quality-reading (site-id uint, timestamp uint, ph uint, oxygen uint, turbidity uint, temp uint, conductivity uint, tds uint)**
- Submits water quality measurements from IoT sensors
- Access: Authorized sensor operators only
- Validates: Site existence, timestamp, parameter ranges
- Prevents: Duplicate readings for same site/timestamp

**verify-reading (site-id uint, timestamp uint)**
- Verifies the accuracy of a submitted reading
- Access: Owner or admin
- Records: Verifier's principal in the reading data

**unverify-reading (site-id uint, timestamp uint)**
- Revokes verification status from a reading
- Access: Owner only

### Ownership Functions

**transfer-ownership (new-owner principal)**
- Transfers contract ownership to a new principal
- Access: Owner only

**transfer-to-admin**
- Transfers ownership to the first administrator in the list
- Access: Owner only

## Read-Only Functions

### Access Verification
- **is-admin (user principal)**: Check if user is an administrator
- **is-owner (user principal)**: Check if user is the contract owner
- **has-admin-rights (user principal)**: Check if user has admin privileges
- **is-sensor-operator (operator principal)**: Check if user can submit data

### Data Retrieval
- **get-quality-reading (site-id uint, timestamp uint)**: Retrieve specific measurement
- **get-site-details (site-id uint)**: Retrieve monitoring site information
- **get-lab-details (lab-id uint)**: Retrieve laboratory information
- **get-admin-list**: Get list of all administrators
- **get-owner**: Get contract owner principal

### Compliance Analysis
- **is-water-safe (site-id uint, timestamp uint)**: Boolean check if water meets all safety standards
- **get-compliance-report (site-id uint, timestamp uint)**: Detailed compliance breakdown for each parameter
- **get-platform-stats**: Platform-wide statistics (total sites, labs, admins)

## Water Type Classifications

Supported water body types:
- river
- lake
- ocean
- reservoir
- groundwater
- stream
- wetland
- estuary
- spring
- pond

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u1 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required permissions |
| u2 | ERR-INVALID-DATA-FORMAT | Data format validation failed |
| u3 | ERR-RECORD-NOT-FOUND | Requested record does not exist |
| u4 | ERR-ALREADY-VERIFIED | Reading already verified |
| u5 | ERR-VALUE-OUT-OF-RANGE | Parameter outside valid range |
| u6 | ERR-INVALID-PARAMETERS | Invalid function parameters |
| u7 | ERR-DUPLICATE-RECORD | Record already exists |
| u8 | ERR-CAPACITY-EXCEEDED | Maximum capacity reached |

## Measurement Scaling

All measurements use integer scaling to avoid floating-point precision issues:

- **pH**: Multiply by 100 (7.50 becomes 750)
- **Oxygen**: Multiply by 100 (5.20 mg/L becomes 520)
- **Turbidity**: Multiply by 10 (8.5 NTU becomes 85)
- **Temperature**: Multiply by 100 (25.5°C becomes 2550)
- **Coordinates**: Multiply by 1,000,000 (40.7128° becomes 40712800)

## Usage Example

### Setting Up a Monitoring Site

1. Owner grants admin role to environmental agency
2. Admin creates monitoring site with GPS coordinates
3. Admin authorizes IoT sensor operator
4. Sensor operator submits regular quality readings
5. Admin verifies readings after laboratory confirmation
6. Public accesses compliance reports for transparency

### Checking Water Safety

```clarity
(contract-call? .hydrochain is-water-safe u1 u1634567890)
;; Returns true if all parameters meet safety standards and reading is verified
```

### Generating Compliance Report

```clarity
(contract-call? .hydrochain get-compliance-report u1 u1634567890)
;; Returns detailed breakdown of each parameter's compliance status
```

## Security Considerations

- All critical functions require appropriate authorization
- Duplicate readings prevented by composite key indexing
- Geographic coordinates validated against Earth's boundaries
- Parameter ranges validated before storage
- Verification cannot be performed by data submitter
- Ownership transfer requires explicit confirmation

## Integration Guidelines

### IoT Sensor Integration
1. Register sensor operator principal with platform administrators
2. Configure sensor to format readings according to scaling requirements
3. Implement timestamp generation in Unix epoch format
4. Submit readings via submit-quality-reading function
5. Monitor transaction confirmations for data integrity

### Laboratory Integration
1. Register laboratory facility with administrators
2. Coordinate verification process with platform administrators
3. Use verify-reading function after manual confirmation
4. Maintain audit trail of verification decisions

## Deployment

The contract is written in Clarity for the Stacks blockchain and requires:
- Stacks 2.0 or higher
- Deployment via Stacks wallet or CLI
- Initial owner principal specified at deployment