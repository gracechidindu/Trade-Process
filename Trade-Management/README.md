# Fair Trade Product Certification Platform

A blockchain-based smart contract system for transparent management of fair trade certifications. This platform enables product registration, certification issuance, compliance auditing, and renewal workflows with full traceability and decentralized verification.

## Overview

This smart contract provides a complete certification management system built on the Stacks blockchain using Clarity. It facilitates the entire lifecycle of fair trade product certifications, from initial registration through renewal, with built-in compliance auditing and multi-tier certification levels.

## Key Features

- **Product Registration**: Producers can register their products with detailed metadata
- **Multi-Tier Certification**: Three certification levels (Basic, Premium, Gold)
- **Authorization Management**: Admin-controlled certification body authorization
- **Compliance Auditing**: Independent audit trails with findings and recommendations
- **Renewal Workflow**: Time-based renewal system with grace periods
- **Status Management**: Suspension and reinstatement capabilities
- **Document Verification**: Hash-based certification document authenticity checking
- **Full Traceability**: Complete audit trail of all certification activities

## Architecture

### Access Control

- **Contract Administrator**: Full system privileges including certifier authorization
- **Authorized Certifiers**: Can review applications, conduct audits, and manage certifications
- **Producers**: Can register products and submit certification applications

### Certification Lifecycle

1. **Pending**: Initial application state awaiting review
2. **Approved**: Active certification with expiration date
3. **Rejected**: Application denied by certifier
4. **Expired**: Certification has passed expiration block height
5. **Suspended**: Temporarily revoked due to compliance issues

### Certification Levels

- **Level 1 (Basic)**: Entry-level fair trade certification
- **Level 2 (Premium)**: Enhanced certification with stricter requirements
- **Level 3 (Gold)**: Highest tier certification for exemplary compliance

## Technical Specifications

### Time Parameters

- **Certification Validity Period**: 52,560 blocks (approximately 1 year at 10 minutes per block)
- **Renewal Window**: 5,256 blocks (approximately 36.5 days before expiration)

### Input Validation Constraints

- Product ID: 1-64 characters
- Product Name: 1-128 characters
- Category: 1-64 characters
- Country: 1-32 characters
- Organization Name: 1-128 characters
- Accreditation ID: 1-64 characters
- Document Hash: 1-128 characters
- Certifier Notes: Up to 256 characters
- Audit Findings: Up to 512 characters
- Recommendations: Up to 512 characters

### Compliance Scoring

All compliance scores must be between 0 and 100, representing percentage-based compliance ratings.

## Core Functions

### Administrative Functions

#### add-certification-body
Authorizes a new certification organization.

**Parameters:**
- `certifier-address`: Principal address of the certifier
- `organization-name`: Name of the certification organization
- `accreditation-number`: Official accreditation identifier

**Access**: Contract administrator only

**Returns**: Success or error code

#### remove-certification-body
Deactivates an authorized certification body.

**Parameters:**
- `certifier-address`: Principal address of the certifier to deactivate

**Access**: Contract administrator only

**Returns**: Success or error code

### Producer Functions

#### register-new-product
Registers a new product in the certification system.

**Parameters:**
- `product-id`: Unique product identifier
- `product-name`: Name of the product
- `product-category`: Product category classification
- `origin-country`: Country of origin

**Access**: Any user (becomes product producer)

**Returns**: Success or error code

#### apply-for-certification
Submits a certification application for a registered product.

**Parameters:**
- `product-id`: Product to certify
- `certification-level`: Desired certification tier (1, 2, or 3)
- `documentation-hash`: Hash of supporting documentation

**Access**: Product producer only

**Returns**: Success or error code

#### request-renewal
Initiates renewal process for an expiring certification.

**Parameters:**
- `product-id`: Product with expiring certification
- `new-documentation-hash`: Hash of updated documentation

**Access**: Product producer only

**Requirements**: Must be within renewal window

**Returns**: Success or error code

### Certifier Functions

#### review-certification-application
Reviews and approves or rejects a pending certification application.

**Parameters:**
- `product-id`: Product under review
- `approve`: Boolean approval decision
- `compliance-score`: Score from 0-100
- `certifier-notes`: Review comments and notes

**Access**: Authorized certifiers only

**Returns**: Success or error code

#### perform-compliance-audit
Conducts and records a compliance audit.

**Parameters:**
- `product-id`: Product being audited
- `compliance-score`: Audit score from 0-100
- `findings`: Detailed audit findings
- `recommendations`: Compliance recommendations

**Access**: Authorized certifiers only

**Returns**: Audit ID or error code

#### process-renewal-request
Reviews and processes a pending renewal request.

**Parameters:**
- `product-id`: Product requesting renewal
- `approve`: Boolean renewal decision
- `new-compliance-score`: Updated compliance score

**Access**: Authorized certifiers only

**Returns**: Approval status or error code

#### suspend-product-certification
Suspends an active certification due to compliance violations.

**Parameters:**
- `product-id`: Product to suspend

**Access**: Authorized certifiers only

**Returns**: Success or error code

#### reinstate-product-certification
Reinstates a suspended certification after compliance restoration.

**Parameters:**
- `product-id`: Product to reinstate

**Access**: Authorized certifiers only

**Requirements**: Certification must not be expired

**Returns**: Success or error code

## Read-Only Functions

### get-product-details
Retrieves complete product registration information.

**Parameters:**
- `product-id`: Product identifier

**Returns**: Product data or none

### get-certification-details
Retrieves certification information for a product.

**Parameters:**
- `product-id`: Product identifier

**Returns**: Certification data or none

### check-certification-status
Verifies if a product currently holds a valid certification.

**Parameters:**
- `product-id`: Product identifier

**Returns**: Boolean status

### get-certifier-details
Retrieves information about a certification body.

**Parameters:**
- `certifier-address`: Certifier principal address

**Returns**: Certifier data or none

### get-audit-details
Retrieves a specific audit record.

**Parameters:**
- `audit-id`: Audit identifier

**Returns**: Audit data or none

### get-renewal-details
Retrieves renewal request information.

**Parameters:**
- `product-id`: Product identifier

**Returns**: Renewal data or none

### verify-certification-document
Verifies certification authenticity by document hash comparison.

**Parameters:**
- `product-id`: Product identifier
- `expected-hash`: Document hash to verify

**Returns**: Boolean verification result

### get-expiration-details
Calculates and returns certification expiration information.

**Parameters:**
- `product-id`: Product identifier

**Returns**: Expiration details including blocks remaining and renewal eligibility

### get-platform-statistics
Provides system-wide statistics and configuration parameters.

**Returns**: Platform statistics including block height and audit count

## Error Codes

- `u400`: Invalid parameters
- `u401`: Unauthorized access
- `u403`: Certifier not authorized
- `u404`: Product not found
- `u409`: Product already exists
- `u410`: Certification expired
- `u422`: Insufficient documentation
- `u423`: Verification failed
- `u424`: Product not certified
- `u425`: Renewal too early
- `u426`: Invalid certification level
- `u427`: Invalid input length
- `u428`: Invalid principal address

## Security Features

- Principal validation prevents burn address usage
- Comprehensive input validation on all parameters
- Role-based access control throughout
- Immutable audit trail
- Time-locked renewal windows
- Document hash verification for authenticity

## Deployment

1. Deploy the contract to Stacks blockchain
2. Contract deployer automatically becomes administrator
3. Administrator adds authorized certification bodies
4. Certification bodies can begin reviewing applications
5. Producers can register products and apply for certifications

## Usage Example

```clarity
;; Administrator adds a certification body
(contract-call? .fair-trade-cert add-certification-body
  'SP1234...
  "Global Fair Trade Organization"
  "GFTO-2024-001")

;; Producer registers a product
(contract-call? .fair-trade-cert register-new-product
  "COFFEE-ETH-001"
  "Ethiopian Arabica Coffee"
  "Coffee"
  "Ethiopia")

;; Producer applies for certification
(contract-call? .fair-trade-cert apply-for-certification
  "COFFEE-ETH-001"
  u2
  "QmX7s9...hash")

;; Certifier reviews application
(contract-call? .fair-trade-cert review-certification-application
  "COFFEE-ETH-001"
  true
  u95
  "Excellent compliance with fair trade standards")

;; Check certification status
(contract-call? .fair-trade-cert check-certification-status
  "COFFEE-ETH-001")
```