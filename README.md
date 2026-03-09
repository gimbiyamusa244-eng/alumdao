
AlumDAO is a decentralized autonomous organization (DAO) designed to govern alumni contributions through blockchain technology. This smart contract enables alumni communities to collectively make decisions, manage contributions, vote on proposals, and maintain transparent governance.

## Features

- **Member Management**: Register alumni members with contribution tracking
- **Proposal System**: Create and vote on governance proposals
- **Voting Mechanisms**: Democratic voting with quorum requirements
- **Contribution Tracking**: Record and verify alumni contributions
- **Treasury Management**: Transparent fund allocation through proposals
- **Role-Based Access**: Admin controls for core operations

## Contract Functions

### Administrative Functions
- `initialize`: Set up the DAO with initial parameters
- `add-member`: Register new alumni members
- `remove-member`: Remove members from the DAO

### Member Functions
- `submit-contribution`: Record alumni contributions
- `create-proposal`: Submit new governance proposals
- `vote-on-proposal`: Cast votes on active proposals
- `execute-proposal`: Execute approved proposals

### Read-Only Functions
- `get-member-info`: Retrieve member details
- `get-proposal-details`: View proposal information
- `get-voting-power`: Check member voting power
- `is-proposal-active`: Check proposal status

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed

### Installation

```bash
cd alumdao
clarinet check
```

### Running Tests

```bash
clarinet test
```

## Project Structure

```
alumdao/
├── contracts/
│   └── alumdao.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Governance Model

1. **Membership**: Alumni register and build voting power through contributions
2. **Proposals**: Members create proposals for community decisions
3. **Voting**: Members vote proportionally to their contribution history
4. **Execution**: Proposals passing quorum are executed automatically

## License

MIT
