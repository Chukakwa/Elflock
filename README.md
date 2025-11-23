# Elflock - Community-Based Health Insurance Pool

A decentralized health insurance protocol built on the Stacks blockchain that enables transparent, community-governed health coverage with automated claims processing.

## Overview

Elflock revolutionizes health insurance by removing traditional intermediaries and creating a trustless, transparent system where community members pool resources, vote on claims, and receive coverage based on tiered membership levels. The protocol leverages blockchain technology to ensure fairness, transparency, and democratic governance.

## Key Features

### Multi-Tier Membership System
- **Basic Tier**: 1 STX/month premium, up to 50 STX coverage
- **Standard Tier**: 2 STX/month premium, up to 100 STX coverage  
- **Premium Tier**: 5 STX/month premium, up to 250 STX coverage

### Transparent Claims Processing
- Submit claims with cryptographic evidence (IPFS/Arweave hashes)
- 7-day community voting period
- Weighted voting based on member tenure and contribution history
- Automatic approval when reaching 60% approval rate with 30% quorum

### Validator Network
- Trusted validators verify medical documentation
- Independent verification layer adds credibility to claims
- Track validator performance and verification history

### Security & Anti-Fraud Measures
- 1-day cooling period before members can submit claims
- 2-day grace period for late premium payments
- Coverage limits based on membership tier
- Vote tracking prevents double-voting
- Active membership validation for all operations

## Architecture

### Smart Contract Structure

```
Elflock Contract
├── Membership Management
│   ├── Join pool
│   ├── Pay premiums
│   └── Upgrade tiers
├── Claims Processing
│   ├── Submit claims
│   ├── Community voting
│   └── Automatic finalization
├── Validator System
│   ├── Add validators
│   └── Verify claims
└── Administrative Functions
    └── Emergency controls
```

### Data Models

**Members**
- Tier level and premium history
- Join date and contribution tracking
- Claims count and total claimed amounts
- Active status monitoring

**Claims**
- Claimant information and amount
- Evidence hash for verification
- Voting period and deadline
- Vote tallies (for/against)
- Status tracking (pending/approved/rejected)

**Validators**
- Approval timestamp
- Verification count
- Active status

## Usage Guide

### For Members

#### Joining the Pool

```clarity
(contract-call? .elflock join-pool u1) ;; Join with Basic tier
(contract-call? .elflock join-pool u2) ;; Join with Standard tier
(contract-call? .elflock join-pool u3) ;; Join with Premium tier
```

#### Paying Monthly Premiums

```clarity
(contract-call? .elflock pay-premium)
```

Premiums are due every 30 days (4,320 blocks). The contract provides a 2-day grace period before coverage expires.

#### Upgrading Membership Tier

```clarity
(contract-call? .elflock upgrade-tier u3) ;; Upgrade to Premium tier
```

Pay the difference in premium amounts to instantly upgrade your coverage level.

#### Submitting a Claim

```clarity
(contract-call? .elflock submit-claim 
  u10000000                                           ;; Amount (10 STX)
  "Emergency surgery - Hospital ABC"                  ;; Reason
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef12) ;; Evidence hash
```

Claims require:
- Active membership
- Completion of 1-day cooling period
- Amount within tier coverage limit
- Evidence hash (store documents on IPFS/Arweave)

#### Voting on Claims

```clarity
(contract-call? .elflock vote-on-claim u1 true)  ;; Approve claim #1
(contract-call? .elflock vote-on-claim u2 false) ;; Reject claim #2
```

Voting power is weighted based on:
- Member tenure (blocks since joining)
- Total contribution to pool

### For Validators

#### Verifying Claims

```clarity
(contract-call? .elflock verify-claim 
  u1                                    ;; Claim ID
  true                                  ;; Is valid
  "Medical documentation verified")     ;; Notes
```

Validators review off-chain evidence and provide verification to inform community voting.

### Reading Contract State

#### Check Pool Balance

```clarity
(contract-call? .elflock get-pool-balance)
```

#### View Member Information

```clarity
(contract-call? .elflock get-member-info 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Returns member tier, join date, premium payment history, and claim statistics.

#### Get Claim Details

```clarity
(contract-call? .elflock get-claim-info u1)
```

View complete claim information including votes, status, and voting deadline.

#### Check Premium Due

```clarity
(contract-call? .elflock get-premium-due 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Returns the premium amount if payment is due, or none if paid up.

#### Verify Coverage Status

```clarity
(contract-call? .elflock is-coverage-active 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Check if a member has active coverage.

## Governance Model

### Voting Mechanism

Claims are approved through community consensus:

1. **Submission**: Member submits claim with evidence
2. **Voting Period**: 7 days for community to vote
3. **Weighted Votes**: Power based on tenure + contributions
4. **Thresholds**: 
   - 60% approval rate required
   - 30% member participation (quorum)
5. **Finalization**: Automatic payout if thresholds met

### Voting Power Calculation

```
voting_power = (tenure_in_blocks / 100) + (total_contributed / 1,000,000)
```

This rewards both long-term membership and higher contribution levels.

## Economic Model

### Pool Mechanics

The pool balance grows through:
- Monthly premium payments from all members
- Tier upgrade payments

The pool decreases through:
- Approved claim payouts

### Sustainability Features

- Tiered pricing aligns premiums with coverage
- Cooling period prevents immediate fraud
- Community voting filters fraudulent claims
- Coverage limits prevent pool depletion
- Grace period encourages payment continuity

## Time Constants

All timing in the contract is based on Stacks block time (~10 minutes):

- **Monthly Period**: 4,320 blocks (~30 days)
- **Cooling Period**: 144 blocks (~1 day)
- **Voting Period**: 1,008 blocks (~7 days)
- **Grace Period**: 288 blocks (~2 days)

## Security Features

### Access Control
- Member-only operations require active membership
- Validator operations require validator status
- Administrative functions restricted to contract owner

### Anti-Fraud Mechanisms
- Cooling period prevents immediate claims after joining
- Voting deadlines prevent rushed decisions
- Coverage limits prevent excessive claims
- Double-vote prevention
- Historical tracking of all transactions

### Emergency Controls
- Contract owner can perform emergency withdrawals
- Used only in critical situations
- Maintains pool security

## Contract Constants

### Error Codes
- `ERR-NOT-AUTHORIZED (u100)`: Unauthorized operation
- `ERR-ALREADY-MEMBER (u101)`: Already registered
- `ERR-NOT-MEMBER (u102)`: Not a pool member
- `ERR-INSUFFICIENT-BALANCE (u103)`: Pool lacks funds
- `ERR-INVALID-AMOUNT (u104)`: Invalid claim amount
- `ERR-CLAIM-NOT-FOUND (u105)`: Claim doesn't exist
- `ERR-CLAIM-ALREADY-PROCESSED (u106)`: Claim finalized
- `ERR-VOTING-ENDED (u107)`: Voting period closed
- `ERR-VOTING-NOT-ENDED (u108)`: Voting still active
- `ERR-ALREADY-VOTED (u109)`: Already cast vote
- `ERR-INVALID-TIER (u110)`: Invalid tier selection
- `ERR-COOLING-PERIOD (u111)`: Cooling period not met
- `ERR-PREMIUM-NOT-DUE (u112)`: Premium not yet due
- `ERR-PREMIUM-OVERDUE (u113)`: Premium payment overdue
- `ERR-COVERAGE-EXPIRED (u114)`: Coverage inactive
- `ERR-CLAIM-LIMIT-EXCEEDED (u115)`: Exceeds tier limit
- `ERR-INVALID-VALIDATOR (u116)`: Not approved validator

## Deployment

### Testnet Deployment

```bash
clarinet contract deploy elflock --testnet
```

### Mainnet Deployment

```bash
clarinet contract deploy elflock --mainnet
```

### Post-Deployment Setup

1. Add initial validators:
```clarity
(contract-call? .elflock add-validator 'SP...)
```

2. First members can join the pool
3. Pool begins accumulating funds
4. Members can submit and vote on claims

## Use Cases

### Individual Health Coverage
- Freelancers and self-employed individuals
- People in regions with limited insurance access
- Those seeking transparent, fair coverage

### Community Health Programs
- Local community health initiatives
- Cooperative health coverage groups
- Mutual aid organizations

### Supplementary Insurance
- Additional coverage beyond traditional insurance
- Specific procedure or treatment coverage
- Emergency fund for medical expenses

## Future Enhancements

### Planned Features
- Multi-signature validator requirements
- Reputation system for members
- Automated premium payments via subscriptions
- Integration with oracle services for medical pricing
- Reinsurance pool for catastrophic claims
- NFT-based membership cards
- Mobile app integration

### Governance Upgrades
- On-chain proposals for parameter changes
- Tiered governance rights
- Validator election system
- Dynamic premium adjustments based on utilization

### Technical Improvements
- Gas optimization for large-scale operations
- Batch claim processing
- Advanced fraud detection algorithms
- Integration with medical data providers (HIPAA-compliant)
