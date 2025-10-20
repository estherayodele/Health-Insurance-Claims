# Health Insurance Claims Smart Contract

A robust Clarity smart contract for processing and managing health insurance claims on the Stacks blockchain.

## Overview

This smart contract implements a decentralized health insurance claim processing system with role-based access control, claim tracking, and fund management. It enables patients to submit claims, insurers to approve/reject them, and maintains a transparent audit trail of all transactions.

## Features

- **Claim Submission** - Patients submit claims with medical provider details and evidence
- **Claim Approval/Rejection** - Insurers review and process claims with customizable amounts
- **Fund Management** - Track insurer balances and ensure sufficient funds for payouts
- **Claim Status Tracking** - Real-time status updates (pending → approved → paid)
- **Evidence Storage** - Immutable record of claim evidence via hash storage
- **Patient History** - Complete claim history for each patient
- **Role-Based Access** - Owner, insurer, and patient permissions

## Data Structures

### Claims Map
\`\`\`
claim-id → {
  patient: principal,
  provider: principal,
  amount: uint,
  status: string,
  evidence-hash: buffer,
  created-at: uint,
  processed-at: uint
}
\`\`\`

### Insurer Balances Map
\`\`\`
insurer → balance: uint
\`\`\`

### Patient Claims Map
\`\`\`
patient → [claim-id1, claim-id2, ...]
\`\`\`

## Public Functions

### Admin Functions

**`register-insurer(insurer: principal, initial-balance: uint)`**
- Register a new insurer with initial fund balance
- Only callable by contract owner
- Validates insurer principal and balance > 0

**`update-insurer-balance(insurer: principal, new-balance: uint)`**
- Update insurer's available balance
- Only callable by contract owner
- Ensures balance is non-negative

### Patient Functions

**`submit-claim(provider: principal, amount: uint, evidence-hash: (buff 32))`**
- Submit a new insurance claim
- Caller becomes the patient
- Returns claim-id on success
- Validates provider principal and amount > 0

### Insurer Functions

**`approve-claim(claim-id: uint, approved-amount: uint)`**
- Approve a pending claim with specified amount
- Only callable by registered insurer
- Validates claim exists and is pending
- Checks insurer has sufficient balance

**`reject-claim(claim-id: uint)`**
- Reject a pending claim
- Only callable by registered insurer
- Marks claim as rejected

**`pay-claim(claim-id: uint)`**
- Process payment for approved claim
- Only callable by registered insurer
- Deducts amount from insurer balance
- Marks claim as paid

### Read-Only Functions

**`get-claim(claim-id: uint)`**
- Retrieve claim details
- Returns claim tuple or error

**`get-insurer-balance(insurer: principal)`**
- Check insurer's available balance
- Returns uint balance

**`get-patient-claims(patient: principal)`**
- Get all claim IDs for a patient
- Returns list of claim IDs

**`get-claim-status(claim-id: uint)`**
- Get current status of a claim
- Returns status string

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| 1 | ERR-UNAUTHORIZED | Caller lacks required permissions |
| 2 | ERR-INVALID-CLAIM | Claim data is invalid |
| 3 | ERR-CLAIM-NOT-FOUND | Claim ID does not exist |
| 4 | ERR-INSUFFICIENT-BALANCE | Insurer has insufficient funds |
| 5 | ERR-CLAIM-ALREADY-PROCESSED | Claim has already been processed |
| 6 | ERR-INVALID-PRINCIPAL | Principal address is invalid |

## Usage Example

```clarity
;; Register an insurer with 1,000,000 microSTX
(contract-call? .health-insurance-claims register-insurer
  'SP2PABAF9FTAJYNFZH93XENAJ8FVY6CJYPP27S55LJ
  u1000000)

;; Submit a claim for 50,000 microSTX
(contract-call? .health-insurance-claims submit-claim
  'SP3QSGJFJC78SZ3WS6BRUC835J7YV4ZCVVS7R0EP7
  u50000
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)

;; Approve the claim for 45,000 microSTX
(contract-call? .health-insurance-claims approve-claim
  u1
  u45000)

;; Pay the approved claim
(contract-call? .health-insurance-claims pay-claim u1)

;; Check claim status
(contract-call? .health-insurance-claims get-claim-status u1)
