# Supplier Quality Verification Smart Contract V2

## Overview

The Supplier Quality Verification Smart Contract is a comprehensive blockchain-based solution for managing supplier registration, quality assessments, and certification processes. Built on the Stacks blockchain using Clarity, this contract provides a transparent and immutable system for tracking supplier performance and maintaining quality standards.

## Features

### Core Functionality
- **Supplier Registration**: Register new suppliers with contact information and metadata
- **Quality Assessments**: Submit and track quality assessments by authorized assessors
- **Certification Management**: Issue, track, and revoke supplier certifications
- **Access Control**: Manage authorized assessors and contract ownership
- **Status Management**: Track supplier status (active, suspended, inactive)
- **Performance Tracking**: Calculate and maintain supplier performance metrics

### Key Benefits
- Immutable record keeping
- Transparent assessment process
- Automated score calculation
- Certification validity tracking
- Multi-dimensional quality scoring

## Contract Structure

### Data Variables
- `next-supplier-id`: Tracks the next available supplier ID
- `next-assessment-id`: Tracks the next available assessment ID
- `min-score-for-certification`: Minimum score required for certification (default: 80)
- `certification-validity-period`: Certification validity in blocks (default: 8760 blocks ~6 months)

### Data Maps
- `suppliers`: Core supplier information and statistics
- `supplier-by-name`: Name-to-ID mapping for supplier lookup
- `quality-assessments`: Detailed assessment records
- `supplier-assessments`: Links suppliers to their assessment IDs
- `authorized-assessors`: Manages assessor authorization
- `certifications`: Certification records and status

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR_UNAUTHORIZED | Unauthorized access attempt |
| 101 | ERR_SUPPLIER_NOT_FOUND | Supplier does not exist |
| 102 | ERR_SUPPLIER_ALREADY_EXISTS | Supplier name already registered |
| 103 | ERR_INVALID_SCORE | Score outside valid range (0-100) |
| 104 | ERR_ASSESSMENT_NOT_FOUND | Assessment record not found |
| 105 | ERR_SUPPLIER_SUSPENDED | Operation not allowed on suspended supplier |
| 106 | ERR_INVALID_STATUS | Invalid status value |
| 107 | ERR_INSUFFICIENT_ASSESSMENTS | Not enough assessments for certification |
| 108 | ERR_CERTIFICATION_EXPIRED | Certification has expired |
| 109 | ERR_INVALID_INPUT | Invalid input parameter |
| 110 | ERR_INVALID_PRINCIPAL | Invalid principal address |

## Public Functions

### Contract Management

#### `authorize-assessor`
```clarity
(authorize-assessor (assessor principal))
```
Authorizes a principal to submit quality assessments. Only contract owner can call this function.

#### `revoke-assessor`
```clarity
(revoke-assessor (assessor principal))
```
Revokes assessor authorization. Only contract owner can call this function.

#### `set-min-certification-score`
```clarity
(set-min-certification-score (score uint))
```
Sets the minimum score required for certification. Only contract owner can call this function.

### Supplier Management

#### `register-supplier`
```clarity
(register-supplier (name (string-ascii 100)) (contact-info (string-ascii 200)))
```
Registers a new supplier with the given name and contact information. Returns the assigned supplier ID.

**Requirements:**
- Unique supplier name
- Valid name (1-100 characters)
- Valid contact info (1-200 characters)

#### `update-supplier-status`
```clarity
(update-supplier-status (supplier-id uint) (new-status (string-ascii 20)))
```
Updates supplier status. Only contract owner can call this function.

**Valid statuses:** "active", "suspended", "inactive"

### Quality Assessment

#### `submit-assessment`
```clarity
(submit-assessment (supplier-id uint) (quality-score uint) (compliance-score uint) (delivery-score uint) (comments (string-ascii 500)))
```
Submits a quality assessment for a supplier. Only authorized assessors can call this function.

**Requirements:**
- Caller must be authorized assessor
- Supplier must exist and be active
- All scores must be 0-100
- Comments must be 1-500 characters

**Assessment Components:**
- Quality Score: Product/service quality rating
- Compliance Score: Regulatory and standard compliance
- Delivery Score: Delivery performance and reliability
- Overall Score: Automatically calculated average

### Certification Management

#### `issue-certification`
```clarity
(issue-certification (supplier-id uint) (certification-type (string-ascii 50)))
```
Issues a certification to a supplier. Only contract owner can call this function.

**Requirements:**
- Supplier must be active
- Minimum 3 assessments required
- Average score must meet minimum certification score
- Certification type must be 1-50 characters

#### `revoke-certification`
```clarity
(revoke-certification (supplier-id uint) (certification-type (string-ascii 50)))
```
Revokes a supplier certification. Only contract owner can call this function.

### Emergency Functions

#### `emergency-suspend-supplier`
```clarity
(emergency-suspend-supplier (supplier-id uint))
```
Immediately suspends a supplier. Only contract owner can call this function.

## Read-Only Functions

### Data Retrieval

#### `get-supplier`
```clarity
(get-supplier (supplier-id uint))
```
Returns complete supplier information for the given ID.

#### `get-supplier-by-name`
```clarity
(get-supplier-by-name (name (string-ascii 100)))
```
Returns supplier information by name lookup.

#### `get-assessment`
```clarity
(get-assessment (assessment-id uint))
```
Returns detailed assessment information.

#### `get-supplier-assessments`
```clarity
(get-supplier-assessments (supplier-id uint))
```
Returns list of assessment IDs for a supplier.

### Verification Functions

#### `is-supplier-certified`
```clarity
(is-supplier-certified (supplier-id uint) (certification-type (string-ascii 50)))
```
Checks if a supplier has a valid (non-expired) certification.

#### `get-certification-info`
```clarity
(get-certification-info (supplier-id uint) (certification-type (string-ascii 50)))
```
Returns detailed certification information.

#### `is-assessor-authorized`
```clarity
(is-assessor-authorized (assessor principal))
```
Checks if a principal is authorized to submit assessments.

#### `verify-supplier-quality`
```clarity
(verify-supplier-quality (supplier-id uint) (min-score uint))
```
Verifies if a supplier meets quality requirements.

### Summary Functions

#### `get-supplier-quality-summary`
```clarity
(get-supplier-quality-summary (supplier-id uint))
```
Returns a summary of supplier quality metrics.

#### `get-contract-info`
```clarity
(get-contract-info)
```
Returns contract configuration and state information.

## Security Considerations

### Access Control
- Contract owner has administrative privileges
- Assessor authorization is required for assessments
- Supplier operations are restricted based on status

### Data Validation
- All inputs are validated for type and range
- String lengths are enforced
- Score ranges are validated (0-100)
- Principal addresses are validated

### Business Logic Protection
- Suppliers cannot be assessed while suspended
- Certifications require minimum assessments
- Score thresholds are enforced for certification
- Certification expiry is automatically tracked

## Best Practices

### For Contract Owners
- Regularly review and manage assessor authorizations
- Monitor certification validity periods
- Use emergency suspension carefully
- Keep minimum certification scores updated

### For Assessors
- Provide detailed, accurate comments
- Ensure fair and consistent scoring
- Only assess suppliers you have direct knowledge of
- Submit assessments promptly after evaluation

### For Integration
- Always check supplier status before business operations
- Verify certifications before relying on them
- Monitor assessment history for trends
- Use quality summaries for decision making

## Version History

**V2 Features:**
- Enhanced validation and error handling
- Improved certification management
- Better access control
- Emergency functions
- Comprehensive read-only functions
- Performance optimizations