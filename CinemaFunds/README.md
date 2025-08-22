# CinemaFunds 🎬

A decentralized film production funding platform built on the Stacks blockchain that enables directors to pitch film projects, secure funding through investor consensus, and manage episode-based production releases.

## Overview

CinemaFunds revolutionizes film financing by providing a transparent, decentralized platform where:
- Directors can pitch multi-episode film projects
- Investors contribute STX tokens and vote on project approval
- Funding is released episodically as production milestones are met
- All decisions are governed by smart contract logic and investor consensus

## Key Features

### 🎭 **Project Pitching**
- Directors submit film synopses and treatment outlines
- Set total budget and episode count (max 8 episodes)
- Time-limited pitch window (~15 days) for investor consideration

### 💰 **Decentralized Funding**
- Minimum investment threshold of 500 STX
- Proportional voting power based on contribution amount
- 75% investor majority required for project approval

### 📺 **Episode-Based Production**
- Break large projects into manageable episodes
- Fund release tied to episode completion
- Director delivers footage before payment approval

### 🗳️ **Investor Governance**
- Vote to greenlight or shelve projects
- Transparent tallying of all investor decisions
- Protection against duplicate voting

## Smart Contract Architecture

### Core Data Structures

#### FilmProductions
Stores comprehensive project information:
```clarity
{
  director: principal,
  synopsis-title: (string-ascii 100),
  treatment-outline: (string-ascii 500),
  total-budget: uint,
  episode-count: uint,
  current-episode: uint,
  pitch-burn-block: uint,
  pitch-deadline: uint,
  status: (string-ascii 20),
  total-greenlit: uint,
  total-rejected: uint,
  total-investor-weight: uint
}
```

#### ProductionEpisodes
Manages individual episode details:
```clarity
{
  episode-budget: uint,
  episode-script: (string-ascii 200),
  status: (string-ascii 20),
  footage-link: (optional (string-ascii 200))
}
```

#### InvestorDecisions
Records investor voting and contribution:
```clarity
{
  contribution-amount: uint,
  greenlights-production: bool,
  committed-amount: uint
}
```

## Public Functions

### `pitch-production`
**Purpose**: Submit a new film project for investor consideration

**Parameters**:
- `synopsis-title` (string-ascii 100): Project title and brief synopsis
- `treatment-outline` (string-ascii 500): Detailed treatment description
- `total-budget` (uint): Total project budget in STX
- `episode-count` (uint): Number of episodes (1-8)

**Validation**:
- Synopsis minimum 15 characters
- Treatment minimum 40 characters
- Budget between 1 and 1,200,000,000 STX
- Episode count 1-8

### `script-episode`
**Purpose**: Director submits script and budget for specific episode

**Parameters**:
- `production-id` (uint): Project identifier
- `episode-id` (uint): Episode number
- `episode-budget` (uint): Budget for this episode
- `episode-script` (string-ascii 200): Episode script content

**Requirements**:
- Only project director can call
- Valid production and episode IDs
- Script minimum 40 characters

### `cast-investor-vote`
**Purpose**: Investors contribute funds and vote on project approval

**Parameters**:
- `production-id` (uint): Project to invest in
- `greenlight` (bool): Approval decision
- `contribution-amount` (uint): STX amount to contribute

**Process**:
1. Validates contribution amount (minimum 500 STX)
2. Transfers STX to contract
3. Records vote and updates project tallies
4. Calculates voting power proportionally

### `deliver-footage`
**Purpose**: Director submits completed episode footage

**Parameters**:
- `production-id` (uint): Project identifier
- `episode-id` (uint): Episode number
- `footage` (string-ascii 200): Link to completed footage

**Requirements**:
- Only director can submit
- Must be current episode in production

### `approve-episode-payment`
**Purpose**: Executive producer releases payment for completed episode

**Parameters**:
- `production-id` (uint): Project identifier
- `episode-id` (uint): Episode to approve payment for

**Process**:
1. Validates episode completion
2. Transfers episode budget to director
3. Updates episode status to "COMPLETED"
4. Advances project to next episode or "WRAPPED"

## Read-Only Functions

### `get-production-verdict`
Returns current project status based on investor voting:
- `"PITCH_ACTIVE"`: Still accepting votes
- `"GREENLIT"`: Approved by 75%+ of investor voting power
- `"SHELVED"`: Rejected or insufficient support

### `get-production`
Retrieves complete project information

### `get-episode`
Returns episode details including script and status

### `get-investor-decision`
Shows specific investor's vote and contribution

### `get-investor-portfolio`
Returns investor's total committed funds across all projects

## Project Lifecycle

```mermaid
graph TD
    A[Director Pitches Project] --> B[Pitch Window Open ~15 days]
    B --> C[Investors Vote & Contribute]
    C --> D{75% Approval?}
    D -->|Yes| E[Project Greenlit]
    D -->|No| F[Project Shelved]
    E --> G[Director Scripts Episodes]
    G --> H[Director Delivers Footage]
    H --> I[Executive Producer Approves Payment]
    I --> J{More Episodes?}
    J -->|Yes| G
    J -->|No| K[Project Wrapped]
```

## Episode Status Flow

1. **PRE_PRODUCTION**: Episode scripted, awaiting production
2. **POST_PRODUCTION**: Footage delivered, awaiting approval
3. **COMPLETED**: Payment approved, episode finished

## Project Status Types

- **PITCHING**: Accepting investor votes
- **PRODUCTION**: Actively producing episodes
- **WRAPPED**: All episodes completed

## Constants & Limits

| Parameter | Value | Description |
|-----------|-------|-------------|
| `MIN_INVESTOR_CONTRIBUTION` | 500 STX | Minimum investment amount |
| `PITCH_WINDOW` | 1440 blocks | ~15 days voting period |
| `INVESTOR_MAJORITY` | 75% | Required approval threshold |
| `MAX_PRODUCTION_BUDGET` | 1,200,000,000 STX | Maximum project budget |
| `MIN_SYNOPSIS_LENGTH` | 15 characters | Minimum synopsis length |
| `MIN_TREATMENT_LENGTH` | 40 characters | Minimum treatment length |

## Error Codes

| Code | Description |
|------|-------------|
| `ERR_PRODUCER_ONLY` (600) | Function restricted to producer/director |
| `ERR_INVALID_PRODUCTION` (601) | Invalid or non-existent project |
| `ERR_DUPLICATE_INVESTMENT` (602) | Investor already voted on project |
| `ERR_INSUFFICIENT_CONTRIBUTION` (603) | Below minimum investment amount |
| `ERR_PITCH_EXPIRED` (604) | Voting period has ended |
| `ERR_EPISODE_INVALID` (605) | Invalid episode ID or status |
| `ERR_PRODUCTION_NOT_GREENLIT` (606) | Project not approved by investors |
| `ERR_INVALID_BUDGET` (607) | Budget outside acceptable range |
| `ERR_INVALID_EPISODE_COUNT` (608) | Episode count not 1-8 |
| `ERR_INVALID_SYNOPSIS` (609) | Synopsis too short |
| `ERR_INVALID_TREATMENT` (610) | Treatment outline too short |

## Security Features

### Access Controls
- **Directors**: Can only modify their own projects
- **Executive Producer**: Special role for payment approval
- **Investors**: One vote per project, proportional influence

### Validation
- All inputs validated before state changes
- STX transfers occur before state updates
- Duplicate voting prevented
- Time-bound voting windows

### Fund Management
- Investor contributions held in contract
- Episodic release prevents complete fund loss
- Director payments require executive approval

## Getting Started

### For Directors
1. Call `pitch-production` with your project details
2. Wait for investor voting period
3. If greenlit, use `script-episode` for each episode
4. Submit footage with `deliver-footage`
5. Receive payments as episodes are approved

### For Investors
1. Review project details using read-only functions
2. Call `cast-investor-vote` with contribution and decision
3. Monitor project progress through episode updates
4. Voting power proportional to contribution amount

### For Executive Producers
1. Monitor completed episodes
2. Use `approve-episode-payment` to release funds
3. Ensure quality standards before payment approval
