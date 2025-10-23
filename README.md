# ModDAO

A decentralized autonomous organization (DAO) for community-driven content moderation on the Stacks blockchain. ModDAO enables communities to establish and enforce content standards through transparent voting mechanisms and reputation-based governance.

## Overview

ModDAO implements a democratic content moderation system where community members can create moderation standards, report content violations, vote on moderation decisions, and manage moderators. The system uses a reputation-based approach to ensure quality participation and prevent abuse.

## Features

- **Community Standards Management**: Create and manage content moderation standards with severity levels
- **Decentralized Reporting**: Community members can report content that violates established standards
- **Democratic Voting**: Token-weighted voting system for moderation decisions with configurable quorum
- **Reputation System**: Merit-based reputation scoring to incentivize quality participation
- **Moderator Governance**: Decentralized appointment and management of moderators
- **Transparent Actions**: All moderation actions are recorded on-chain for accountability
- **Time-locked Voting**: Configurable voting periods to ensure adequate community participation
- **Content Hash Verification**: Uses cryptographic hashes to reference content without storing it on-chain

## Technical Specifications

### Blockchain Platform
- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| MIN-REPUTATION-TO-REPORT | 10 | Minimum reputation required to report content |
| MIN-REPUTATION-TO-VOTE | 5 | Minimum reputation required to vote on reports |
| MIN-REPUTATION-TO-MODERATE | 50 | Minimum reputation required to become a moderator |
| VOTING-PERIOD | 144 blocks | Approximately 24 hours (10 min/block) |
| QUORUM-THRESHOLD | 3 | Minimum votes required to finalize a report |

### Data Structures

#### Community Standards
Stores moderation standards with the following fields:
- `standard-id`: Unique identifier
- `title`: Standard name (max 100 ASCII characters)
- `description`: Detailed description (max 500 UTF-8 characters)
- `severity`: Level (1=low, 2=medium, 3=high)
- `creator`: Principal who created the standard
- `active`: Boolean status flag
- `created-at`: Block height of creation

#### Content Reports
Tracks reported content with voting details:
- `report-id`: Unique identifier
- `content-hash`: SHA-256 hash of reported content (32 bytes)
- `reporter`: Principal who filed the report
- `standard-id`: Reference to violated standard
- `reason`: Explanation of violation (max 500 UTF-8 characters)
- `status`: Current state (pending/approved/rejected)
- `votes-for`: Count of approval votes
- `votes-against`: Count of rejection votes
- `created-at`: Block height of creation
- `voting-ends-at`: Block height when voting closes
- `resolved-at`: Optional block height of resolution

#### User Reputation
Tracks community member standing:
- `user`: Principal address
- `reputation`: Numerical score (starts at 0, increases with positive actions)

#### Moderators
Manages moderator privileges:
- `moderator`: Principal address
- `approved-by`: Principal who granted moderator status
- `approved-at`: Block height of approval
- `active`: Boolean status flag

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks CLI](https://docs.stacks.co/build-apps/references/stacks-cli) (optional, for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ModDAO
```

2. Navigate to the contract directory:
```bash
cd ModDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the installation:
```bash
clarinet --version
```

5. Run contract checks:
```bash
clarinet check
```

## Usage Examples

### Initialize the Contract

```clarity
;; Must be called by contract owner after deployment
(contract-call? .ModDAO initialize)
```

### Create a Community Standard

```clarity
;; Create a standard for spam content
(contract-call? .ModDAO create-standard
    "No Spam"
    u"Content must not contain unsolicited advertising or repetitive messages"
    u2) ;; Medium severity
```

### Report Content

```clarity
;; Report content that violates a standard
(contract-call? .ModDAO report-content
    0x1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6b7c8d9e0f1a2b ;; Content hash
    u1 ;; Standard ID
    u"This content contains spam advertising")
```

### Vote on a Report

```clarity
;; Vote to approve a moderation report
(contract-call? .ModDAO vote-on-report u1 true)

;; Vote to reject a moderation report
(contract-call? .ModDAO vote-on-report u1 false)
```

### Finalize a Report

```clarity
;; Finalize after voting period ends
(contract-call? .ModDAO finalize-report u1)
```

### Assign a Moderator

```clarity
;; Contract owner or existing moderator can assign new moderator
(contract-call? .ModDAO assign-moderator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Query Functions

```clarity
;; Get standard details
(contract-call? .ModDAO get-standard u1)

;; Get report details
(contract-call? .ModDAO get-report u1)

;; Check user reputation
(contract-call? .ModDAO get-user-reputation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check if user is a moderator
(contract-call? .ModDAO is-moderator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Get total counts
(contract-call? .ModDAO get-standards-count)
(contract-call? .ModDAO get-reports-count)
```

## Contract Functions Documentation

### Public Functions

#### `initialize()`
Initializes the contract and grants initial reputation to the contract owner.
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success
- **Errors**: `ERR-NOT-AUTHORIZED` if called by non-owner

#### `create-standard(title, description, severity)`
Creates a new community moderation standard.
- **Parameters**:
  - `title`: String (max 100 ASCII chars)
  - `description`: String (max 500 UTF-8 chars)
  - `severity`: uint (1-3)
- **Reputation**: Requires 10, awards 5
- **Returns**: Standard ID
- **Errors**: `ERR-INSUFFICIENT-REPUTATION`, `ERR-INVALID-PARAMS`

#### `report-content(content-hash, standard-id, reason)`
Reports content for community review.
- **Parameters**:
  - `content-hash`: 32-byte buffer (SHA-256)
  - `standard-id`: uint (existing standard)
  - `reason`: String (max 500 UTF-8 chars)
- **Reputation**: Requires 10, awards 2
- **Returns**: Report ID
- **Errors**: `ERR-INSUFFICIENT-REPUTATION`, `ERR-NOT-FOUND`, `ERR-INVALID-PARAMS`

#### `vote-on-report(report-id, approve)`
Casts a vote on a pending report.
- **Parameters**:
  - `report-id`: uint
  - `approve`: bool (true=approve, false=reject)
- **Reputation**: Requires 5, awards 1
- **Returns**: `(ok true)` on success
- **Errors**: `ERR-INSUFFICIENT-REPUTATION`, `ERR-NOT-FOUND`, `ERR-ALREADY-VOTED`, `ERR-VOTING-CLOSED`

#### `finalize-report(report-id)`
Finalizes a report after the voting period ends.
- **Parameters**:
  - `report-id`: uint
- **Access**: Anyone (after voting period)
- **Effects**: Awards 5 reputation to reporter if approved, deducts 3 if rejected
- **Returns**: "approved" or "rejected"
- **Errors**: `ERR-NOT-FOUND`, `ERR-VOTING-CLOSED`, `ERR-INVALID-PARAMS`

#### `assign-moderator(new-moderator)`
Grants moderator privileges to a user.
- **Parameters**:
  - `new-moderator`: principal
- **Access**: Contract owner or existing moderators
- **Requirements**: Candidate must have 50+ reputation
- **Returns**: `(ok true)` on success
- **Errors**: `ERR-NOT-AUTHORIZED`, `ERR-ALREADY-MODERATOR`, `ERR-INSUFFICIENT-REPUTATION`

#### `remove-moderator(moderator-to-remove)`
Revokes moderator privileges.
- **Parameters**:
  - `moderator-to-remove`: principal
- **Access**: Contract owner only
- **Returns**: `(ok true)` on success
- **Errors**: `ERR-NOT-AUTHORIZED`, `ERR-NOT-MODERATOR`

#### `toggle-standard(standard-id)`
Activates or deactivates a standard.
- **Parameters**:
  - `standard-id`: uint
- **Access**: Standard creator or moderators
- **Returns**: `(ok true)` on success
- **Errors**: `ERR-NOT-FOUND`, `ERR-NOT-AUTHORIZED`

### Read-Only Functions

#### `get-standard(standard-id)`
Returns standard details or none.

#### `get-report(report-id)`
Returns report details or none.

#### `get-user-reputation(user)`
Returns reputation score (defaults to 0).

#### `get-vote(report-id, voter)`
Returns vote record or none.

#### `is-moderator(user)`
Returns true if user is an active moderator.

#### `get-moderator-info(moderator)`
Returns moderator details or none.

#### `get-standards-count()`
Returns total number of standards created.

#### `get-reports-count()`
Returns total number of reports filed.

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and initialize:
```clarity
(contract-call? .ModDAO initialize)
```

### Testnet Deployment

1. Configure settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Initialize the contract:
```bash
clarinet contract-call ModDAO initialize --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Perform security audit (recommended)

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Initialize the contract:
```bash
clarinet contract-call ModDAO initialize --mainnet
```

5. Verify deployment:
```bash
clarinet contract-check ModDAO --mainnet
```

## Security Considerations

### Access Control
- **Contract Owner**: Has exclusive rights to initialize contract and remove moderators
- **Moderators**: Can assign new moderators and toggle standards (along with creators)
- **Reputation Gates**: Prevent spam by requiring minimum reputation for key actions

### Reputation System Security
- Reputation cannot go below zero (prevents negative reputation exploits)
- Reputation is awarded for positive actions (creating standards, reporting, voting)
- False reports result in reputation deduction when rejected
- High reputation threshold (50) required for moderator status

### Voting Integrity
- One vote per user per report (prevents double-voting)
- Time-locked voting periods (prevents rushed decisions)
- Quorum requirements (ensures adequate participation)
- Immutable vote records (transparency and accountability)

### Data Integrity
- Content referenced by cryptographic hash (prevents on-chain storage of inappropriate content)
- All actions timestamped with block height
- Status transitions are strictly enforced (pending -> approved/rejected only)
- Cannot vote after voting period ends

### Potential Considerations

1. **Sybil Attacks**: The reputation system provides some resistance, but consider implementing additional identity verification for high-stakes decisions.

2. **Reputation Manipulation**: Monitor for coordinated voting patterns that artificially inflate reputation scores.

3. **Moderator Collusion**: Contract owner has significant power. Consider implementing time-locks or multi-sig for sensitive operations in production.

4. **Content Hash Collisions**: While SHA-256 collisions are computationally infeasible, ensure proper hash generation in the application layer.

5. **Voting Period**: The 24-hour voting period may be too short for global communities. Consider making this configurable per standard.

6. **Quorum Threshold**: The low quorum (3 votes) may be insufficient for larger communities. Consider dynamic quorum based on community size.

7. **Finalization**: Any user can finalize a report. Consider restricting this to moderators or implementing automatic finalization.

## Testing

Run the test suite:
```bash
clarinet test
```

Run specific tests:
```bash
clarinet test --filter <test-name>
```

## Project Structure

```
ModDAO/
├── ModDAO_contract/
│   ├── contracts/
│   │   └── ModDAO.clar          # Main smart contract
│   ├── settings/
│   │   ├── Devnet.toml          # Local development config
│   │   ├── Testnet.toml         # Testnet deployment config
│   │   └── Mainnet.toml         # Mainnet deployment config
│   ├── tests/                   # Test files
│   ├── Clarinet.toml            # Clarinet project configuration
│   └── package.json             # Node.js dependencies
└── README.md                    # This file
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| 101 | ERR-ALREADY-EXISTS | Resource already exists |
| 102 | ERR-NOT-FOUND | Resource does not exist |
| 103 | ERR-INVALID-PARAMS | Invalid function parameters |
| 104 | ERR-ALREADY-VOTED | User has already voted on this report |
| 105 | ERR-VOTING-CLOSED | Voting period has ended or report is finalized |
| 106 | ERR-INSUFFICIENT-REPUTATION | User lacks required reputation |
| 107 | ERR-ALREADY-MODERATOR | User is already a moderator |
| 108 | ERR-NOT-MODERATOR | User is not a moderator |

## Reputation Economy

### Earning Reputation
- Create a standard: +5 reputation
- Report content: +2 reputation
- Vote on report: +1 reputation
- Report approved by community: +5 reputation (bonus)

### Losing Reputation
- Report rejected by community: -3 reputation

### Reputation Thresholds
- Report content or create standards: 10 reputation
- Vote on reports: 5 reputation
- Become a moderator: 50 reputation

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Run `clarinet check` to verify contract syntax
6. Submit a pull request with a clear description

## License

This project is open source. Please add appropriate license information before production use.

## Support

For questions, issues, or contributions:
- Open an issue in the repository
- Review the Clarity documentation: https://docs.stacks.co/clarity
- Join the Stacks community: https://stacks.chat

## Roadmap

Future enhancements under consideration:
- Multi-tier reputation system with exponential rewards
- Delegated voting mechanism
- Appeal process for rejected reports
- Integration with decentralized storage (IPFS, Gaia)
- Moderator performance metrics and accountability
- Standard categories and tagging system
- Time-weighted voting power
- Automatic finalization with Clarity timers
- Gas fee subsidies for high-reputation users

## Version History

### v1.0.0
- Initial release
- Core moderation functionality
- Reputation system
- Democratic voting mechanism
- Moderator management
