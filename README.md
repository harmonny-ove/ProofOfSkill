# ProofOfSkill

A decentralized peer-endorsement protocol for capability verification and professional reputation scoring, built on the Stacks blockchain using Clarity smart contracts.

## Overview

ProofOfSkill enables users to register on-chain profiles, declare professional skills, and receive peer endorsements from other registered users. Each endorsement includes a rating (1-5) and an optional comment, contributing to a verifiable reputation score that is fully transparent and tamper-resistant.

The protocol creates a trustless, on-chain professional credential layer where reputation is earned through genuine peer recognition rather than self-reported claims.

## Features

- **User Registration** -- Register an on-chain profile to participate in the endorsement ecosystem.
- **Skill Management** -- Add up to 20 skills per profile, each uniquely named and tracked independently.
- **Peer Endorsements** -- Endorse other registered users' skills with a rating (1-5) and a short comment.
- **Endorsement Revocation** -- Revoke a previously given endorsement, automatically recalculating the target's reputation.
- **Reputation Scoring** -- Automated on-chain reputation calculation combining endorsement quality and quantity.
- **Profile Lifecycle** -- Deactivate and reactivate user profiles as needed.
- **Duplicate Prevention** -- Guards against duplicate skill names per user and duplicate endorsements per endorser/skill pair.
- **Global Statistics** -- Track total registered users and total endorsements across the protocol.

## Reputation Score Algorithm

The reputation score is computed on a normalized scale combining two factors:

1. **Quality Score (0-100):** `(total_rating_sum * 100) / (total_endorsements * MAX_RATING)` -- Reflects the average quality of endorsements received.
2. **Quantity Bonus (0-50):** Equal to the number of endorsements received, capped at 50 -- Rewards breadth of peer recognition.

**Final Score = Quality Score + Quantity Bonus** (theoretical maximum: 150)

## Contract Constants and Limits

| Constant | Value | Description |
|---|---|---|
| `MAX-SKILLS-PER-USER` | 20 | Maximum number of skills a user can register |
| `MAX-SKILL-NAME-LEN` | 50 | Maximum character length for a skill name (ASCII) |
| `MAX-RATING` | 5 | Maximum endorsement rating |
| `MIN-RATING` | 1 | Minimum endorsement rating |

## Error Codes

| Code | Constant | Description |
|---|---|---|
| u100 | `ERR-NOT-AUTHORIZED` | Caller lacks authorization for this action |
| u101 | `ERR-ALREADY-REGISTERED` | User has already registered a profile |
| u102 | `ERR-NOT-REGISTERED` | User does not have a registered profile |
| u103 | `ERR-SKILL-EXISTS` | Skill with this name already exists on the profile |
| u104 | `ERR-SKILL-NOT-FOUND` | Referenced skill does not exist |
| u105 | `ERR-CANNOT-ENDORSE-SELF` | Users cannot endorse their own skills |
| u106 | `ERR-ALREADY-ENDORSED` | Endorser has already endorsed this skill |
| u107 | `ERR-ENDORSER-NOT-REGISTERED` | Endorser must have a registered profile |
| u108 | `ERR-INVALID-SKILL-NAME` | Skill name is empty or invalid |
| u109 | `ERR-MAX-SKILLS-REACHED` | User has reached the 20-skill limit |
| u110 | `ERR-INVALID-RATING` | Rating is outside the 1-5 range |
| u111 | `ERR-ENDORSEMENT-NOT-FOUND` | Referenced endorsement does not exist |

## Contract Functions

### Public Functions

#### `register-user`

Registers a new user profile on the protocol.

- **Parameters:** None
- **Returns:** `(response bool uint)`
- **Behavior:** Creates a profile for `tx-sender` with zero skills, zero endorsements, a reputation score of 0, and active status. Increments the global user counter. Fails if the caller is already registered.

---

#### `add-skill (skill-name (string-ascii 50))`

Adds a new skill to the caller's profile.

| Parameter | Type | Description |
|---|---|---|
| `skill-name` | `(string-ascii 50)` | The name of the skill to add |

- **Returns:** `(response uint uint)` -- Returns the new skill's ID on success.
- **Behavior:** Validates the skill name is non-empty, the user has not exceeded the 20-skill limit, and the skill name is unique for this user. Assigns an auto-incrementing skill ID scoped to the user.

---

#### `endorse-skill (target principal) (skill-id uint) (rating uint) (comment (string-ascii 100))`

Endorses another registered user's skill with a rating and comment.

| Parameter | Type | Description |
|---|---|---|
| `target` | `principal` | The user whose skill is being endorsed |
| `skill-id` | `uint` | The ID of the skill to endorse |
| `rating` | `uint` | Rating from 1 to 5 |
| `comment` | `(string-ascii 100)` | A short comment accompanying the endorsement |

- **Returns:** `(response bool uint)`
- **Behavior:** Validates that the endorser is not the target, both parties are registered, the rating is within range (1-5), the skill exists, and no prior endorsement exists for this endorser/target/skill combination. Records the endorsement, updates the skill's endorsement count and total rating, and recalculates the target's reputation score.

---

#### `revoke-endorsement (target principal) (skill-id uint)`

Revokes a previously given endorsement.

| Parameter | Type | Description |
|---|---|---|
| `target` | `principal` | The user whose skill endorsement is being revoked |
| `skill-id` | `uint` | The skill ID of the endorsement to revoke |

- **Returns:** `(response bool uint)`
- **Behavior:** Removes the endorsement record, decrements the skill's endorsement count and total rating, recalculates the target's reputation score, and decrements the global endorsement counter.

---

#### `deactivate-profile`

Deactivates the caller's profile.

- **Parameters:** None
- **Returns:** `(response bool uint)`
- **Behavior:** Sets the caller's profile `is-active` flag to `false`. The caller must be registered.

---

#### `reactivate-profile`

Reactivates the caller's profile.

- **Parameters:** None
- **Returns:** `(response bool uint)`
- **Behavior:** Sets the caller's profile `is-active` flag to `true`. The caller must be registered.

---

### Read-Only Functions

#### `get-user-profile (user principal)`

Returns the full profile data for a given user, or `none` if not registered.

- **Returns:** `(optional { registered-at: uint, skill-count: uint, total-endorsements-received: uint, reputation-score: uint, is-active: bool })`

---

#### `get-user-skill (user principal) (skill-id uint)`

Returns skill data for a specific user and skill ID, or `none` if not found.

- **Returns:** `(optional { name: (string-ascii 50), added-at: uint, endorsement-count: uint, total-rating: uint })`

---

#### `get-skill-id-by-name (user principal) (skill-name (string-ascii 50))`

Looks up a skill ID by name for a given user.

- **Returns:** `(optional uint)`

---

#### `get-endorsement (endorser principal) (target principal) (skill-id uint)`

Returns endorsement data for a specific endorser/target/skill combination.

- **Returns:** `(optional { rating: uint, endorsed-at: uint, comment: (string-ascii 100) })`

---

#### `is-registered (user principal)`

Checks whether a user has a registered profile.

- **Returns:** `bool`

---

#### `get-reputation-score (user principal)`

Returns the reputation score for a registered user.

- **Returns:** `(response uint uint)`

---

#### `get-skill-average-rating (user principal) (skill-id uint)`

Returns the average rating for a skill, scaled by 100 (e.g., a return value of `350` represents an average rating of `3.50`).

- **Returns:** `(response uint uint)`

---

#### `has-endorsed (endorser principal) (target principal) (skill-id uint)`

Checks whether a specific endorser has endorsed a target user's skill.

- **Returns:** `bool`

---

#### `get-total-users`

Returns the total number of registered users across the protocol.

- **Returns:** `uint`

---

#### `get-total-endorsements`

Returns the total number of endorsements across the protocol.

- **Returns:** `uint`

---

#### `get-user-skill-count (user principal)`

Returns the number of skills registered by a user.

- **Returns:** `(response uint uint)`

## Data Architecture

The contract uses four primary data maps:

- **`user-profiles`** -- Keyed by `principal`. Stores registration timestamp, skill count, endorsement totals, reputation score, and active status.
- **`user-skills`** -- Keyed by `(user, skill-id)`. Stores skill name, creation block, endorsement count, and cumulative rating.
- **`skill-name-index`** -- Keyed by `(user, name)`. Maps skill names to skill IDs to enforce uniqueness per user.
- **`endorsements`** -- Keyed by `(endorser, target, skill-id)`. Stores rating, block height, and comment. Enforces one endorsement per endorser per skill.

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/) (for mainnet/testnet deployment)

### Setup

1. Install Clarinet:

```bash
brew install clarinet
```

Or follow the [official installation guide](https://github.com/hirosystems/clarinet#installation).

2. Create a new Clarinet project:

```bash
clarinet new proof-of-skill
cd proof-of-skill
```

3. Add the contract to the project:

```bash
cp ProofOfSkill.clar contracts/ProofOfSkill.clar
```

4. Register the contract in `Clarinet.toml`:

```toml
[contracts.ProofOfSkill]
path = "contracts/ProofOfSkill.clar"
clarity_version = 2
epoch = 2.5
```

5. Validate the contract syntax:

```bash
clarinet check
```

## Testing

Run the Clarinet test suite:

```bash
clarinet test
```

Launch the Clarinet console for interactive testing:

```bash
clarinet console
```

### Example Console Session

```clarity
;; Register two users
::set_tx_sender ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
(contract-call? .ProofOfSkill register-user)

::set_tx_sender ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5
(contract-call? .ProofOfSkill register-user)

;; First user adds a skill
::set_tx_sender ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
(contract-call? .ProofOfSkill add-skill "Solidity")

;; Second user endorses the first user's skill
::set_tx_sender ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5
(contract-call? .ProofOfSkill endorse-skill ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u0 u5 "Excellent Solidity developer")

;; Check reputation
(contract-call? .ProofOfSkill get-reputation-score ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

## Deployment

### Testnet Deployment

1. Configure your deployment plan in `settings/Testnet.toml` with your deployer wallet and STX balance.

2. Generate the deployment plan:

```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure `settings/Mainnet.toml` with your mainnet deployer wallet.

2. Generate and review the deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --mainnet
```

Verify the deployed contract on the [Stacks Explorer](https://explorer.stacks.co/).

## Security Considerations

- **Self-endorsement prevention** -- The contract explicitly blocks users from endorsing their own skills.
- **Registration gating** -- Both endorsers and endorsement targets must be registered users.
- **Duplicate guards** -- Skill name uniqueness per user and one-endorsement-per-skill-per-endorser rules are enforced at the contract level.
- **Input validation** -- Ratings are bounded to the 1-5 range and skill names must be non-empty.
- **No admin override** -- The `CONTRACT-OWNER` constant is defined but currently unused, meaning no privileged administrative functions exist. All profile management is user-sovereign.

## License

This project is provided as-is. See the project repository for license details.