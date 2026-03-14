;; title: ProofOfSkill
;; version: 1.0.0
;; summary: Peer-endorsement protocol for capability verification and professional reputation scoring
;; description: A decentralized system where users register skills, receive peer endorsements,
;;   and build verifiable reputation scores on-chain.

;; =============================
;; Constants
;; =============================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-REGISTERED (err u102))
(define-constant ERR-SKILL-EXISTS (err u103))
(define-constant ERR-SKILL-NOT-FOUND (err u104))
(define-constant ERR-CANNOT-ENDORSE-SELF (err u105))
(define-constant ERR-ALREADY-ENDORSED (err u106))
(define-constant ERR-ENDORSER-NOT-REGISTERED (err u107))
(define-constant ERR-INVALID-SKILL-NAME (err u108))
(define-constant ERR-MAX-SKILLS-REACHED (err u109))
(define-constant ERR-INVALID-RATING (err u110))
(define-constant ERR-ENDORSEMENT-NOT-FOUND (err u111))

;; Limits
(define-constant MAX-SKILLS-PER-USER u20)
(define-constant MAX-SKILL-NAME-LEN u50)
(define-constant MAX-RATING u5)
(define-constant MIN-RATING u1)

;; =============================
;; Data Variables
;; =============================

;; Global counters
(define-data-var total-users uint u0)
(define-data-var total-endorsements uint u0)

;; =============================
;; Data Maps
;; =============================

;; User profiles: principal -> profile data
(define-map user-profiles
  principal
  {
    registered-at: uint,
    skill-count: uint,
    total-endorsements-received: uint,
    reputation-score: uint,
    is-active: bool
  }
)

;; Skills: (user, skill-id) -> skill data
(define-map user-skills
  { user: principal, skill-id: uint }
  {
    name: (string-ascii 50),
    added-at: uint,
    endorsement-count: uint,
    total-rating: uint
  }
)

;; Skill name index: (user, skill-name) -> skill-id (prevents duplicate skill names per user)
(define-map skill-name-index
  { user: principal, name: (string-ascii 50) }
  uint
)

;; Endorsements: (endorser, target-user, skill-id) -> endorsement data
(define-map endorsements
  { endorser: principal, target: principal, skill-id: uint }
  {
    rating: uint,
    endorsed-at: uint,
    comment: (string-ascii 100)
  }
)

;; =============================
;; Private Functions
;; =============================

;; Calculate reputation score based on endorsements and average ratings
(define-private (calculate-reputation (total-endorsements-received uint) (skill-count uint) (total-rating-sum uint))
  (if (is-eq total-endorsements-received u0)
    u0
    ;; Score = (total-rating-sum * 100) / (total-endorsements-received * MAX-RATING)
    ;; This normalizes to a 0-100 scale based on endorsement quality
    (let
      (
        (max-possible (* total-endorsements-received MAX-RATING))
        (quality-score (/ (* total-rating-sum u100) max-possible))
        ;; Bonus for quantity of endorsements (log-like, caps at 50 bonus points)
        (quantity-bonus (if (> total-endorsements-received u50) u50 total-endorsements-received))
      )
      (+ quality-score quantity-bonus)
    )
  )
)

;; =============================
;; Public Functions
;; =============================

;; Register a new user profile
(define-public (register-user)
  (let
    (
      (caller tx-sender)
    )
    ;; Check user is not already registered
    (asserts! (is-none (map-get? user-profiles caller)) ERR-ALREADY-REGISTERED)

    ;; Create user profile
    (map-set user-profiles caller {
      registered-at: stacks-block-height,
      skill-count: u0,
      total-endorsements-received: u0,
      reputation-score: u0,
      is-active: true
    })

    ;; Increment total users
    (var-set total-users (+ (var-get total-users) u1))

    (ok true)
  )
)

;; Add a skill to the caller's profile
(define-public (add-skill (skill-name (string-ascii 50)))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) ERR-NOT-REGISTERED))
      (current-skill-count (get skill-count profile))
      (new-skill-id current-skill-count)
    )
    ;; Validate skill name is not empty
    (asserts! (> (len skill-name) u0) ERR-INVALID-SKILL-NAME)

    ;; Check max skills limit
    (asserts! (< current-skill-count MAX-SKILLS-PER-USER) ERR-MAX-SKILLS-REACHED)

    ;; Check skill name doesn't already exist for this user
    (asserts! (is-none (map-get? skill-name-index { user: caller, name: skill-name })) ERR-SKILL-EXISTS)

    ;; Add the skill
    (map-set user-skills
      { user: caller, skill-id: new-skill-id }
      {
        name: skill-name,
        added-at: stacks-block-height,
        endorsement-count: u0,
        total-rating: u0
      }
    )

    ;; Add to name index
    (map-set skill-name-index { user: caller, name: skill-name } new-skill-id)

    ;; Update profile skill count
    (map-set user-profiles caller (merge profile { skill-count: (+ current-skill-count u1) }))

    (ok new-skill-id)
  )
)

;; Endorse another user's skill
(define-public (endorse-skill (target principal) (skill-id uint) (rating uint) (comment (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (target-profile (unwrap! (map-get? user-profiles target) ERR-NOT-REGISTERED))
      (skill (unwrap! (map-get? user-skills { user: target, skill-id: skill-id }) ERR-SKILL-NOT-FOUND))
      (current-endorsement-count (get endorsement-count skill))
      (current-total-rating (get total-rating skill))
      (current-total-endorsements (get total-endorsements-received target-profile))
    )
    ;; Cannot endorse yourself
    (asserts! (not (is-eq caller target)) ERR-CANNOT-ENDORSE-SELF)

    ;; Endorser must be a registered user
    (asserts! (is-some (map-get? user-profiles caller)) ERR-ENDORSER-NOT-REGISTERED)

    ;; Check rating is valid (1-5)
    (asserts! (and (>= rating MIN-RATING) (<= rating MAX-RATING)) ERR-INVALID-RATING)

    ;; Check not already endorsed this skill
    (asserts! (is-none (map-get? endorsements { endorser: caller, target: target, skill-id: skill-id })) ERR-ALREADY-ENDORSED)

    ;; Store the endorsement
    (map-set endorsements
      { endorser: caller, target: target, skill-id: skill-id }
      {
        rating: rating,
        endorsed-at: stacks-block-height,
        comment: comment
      }
    )

    ;; Update skill endorsement count and total rating
    (let
      (
        (new-endorsement-count (+ current-endorsement-count u1))
        (new-total-rating (+ current-total-rating rating))
        (new-total-endorsements (+ current-total-endorsements u1))
      )
      (map-set user-skills
        { user: target, skill-id: skill-id }
        (merge skill {
          endorsement-count: new-endorsement-count,
          total-rating: new-total-rating
        })
      )

      ;; Update target user profile
      (let
        (
          (new-reputation (calculate-reputation new-total-endorsements (get skill-count target-profile) new-total-rating))
        )
        (map-set user-profiles target (merge target-profile {
          total-endorsements-received: new-total-endorsements,
          reputation-score: new-reputation
        }))
      )
    )

    ;; Increment global endorsement counter
    (var-set total-endorsements (+ (var-get total-endorsements) u1))

    (ok true)
  )
)

;; Revoke an endorsement you previously made
(define-public (revoke-endorsement (target principal) (skill-id uint))
  (let
    (
      (caller tx-sender)
      (endorsement (unwrap! (map-get? endorsements { endorser: caller, target: target, skill-id: skill-id }) ERR-ENDORSEMENT-NOT-FOUND))
      (target-profile (unwrap! (map-get? user-profiles target) ERR-NOT-REGISTERED))
      (skill (unwrap! (map-get? user-skills { user: target, skill-id: skill-id }) ERR-SKILL-NOT-FOUND))
      (rating-to-remove (get rating endorsement))
      (new-endorsement-count (- (get endorsement-count skill) u1))
      (new-total-rating (- (get total-rating skill) rating-to-remove))
      (new-total-endorsements (- (get total-endorsements-received target-profile) u1))
    )
    ;; Remove the endorsement
    (map-delete endorsements { endorser: caller, target: target, skill-id: skill-id })

    ;; Update skill
    (map-set user-skills
      { user: target, skill-id: skill-id }
      (merge skill {
        endorsement-count: new-endorsement-count,
        total-rating: new-total-rating
      })
    )

    ;; Update target profile & reputation
    (let
      (
        (new-reputation (calculate-reputation new-total-endorsements (get skill-count target-profile) new-total-rating))
      )
      (map-set user-profiles target (merge target-profile {
        total-endorsements-received: new-total-endorsements,
        reputation-score: new-reputation
      }))
    )

    ;; Decrement global counter
    (var-set total-endorsements (- (var-get total-endorsements) u1))

    (ok true)
  )
)

;; Deactivate user profile (only the user themselves)
(define-public (deactivate-profile)
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) ERR-NOT-REGISTERED))
    )
    (map-set user-profiles caller (merge profile { is-active: false }))
    (ok true)
  )
)

;; Reactivate user profile
(define-public (reactivate-profile)
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) ERR-NOT-REGISTERED))
    )
    (map-set user-profiles caller (merge profile { is-active: true }))
    (ok true)
  )
)

;; =============================
;; Read-Only Functions
;; =============================

;; Get a user's profile
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

;; Get a specific skill for a user
(define-read-only (get-user-skill (user principal) (skill-id uint))
  (map-get? user-skills { user: user, skill-id: skill-id })
)

;; Get skill ID by name for a user
(define-read-only (get-skill-id-by-name (user principal) (skill-name (string-ascii 50)))
  (map-get? skill-name-index { user: user, name: skill-name })
)

;; Get an endorsement
(define-read-only (get-endorsement (endorser principal) (target principal) (skill-id uint))
  (map-get? endorsements { endorser: endorser, target: target, skill-id: skill-id })
)

;; Check if a user is registered
(define-read-only (is-registered (user principal))
  (is-some (map-get? user-profiles user))
)

;; Get a user's reputation score
(define-read-only (get-reputation-score (user principal))
  (match (map-get? user-profiles user)
    profile (ok (get reputation-score profile))
    ERR-NOT-REGISTERED
  )
)

;; Get the average rating for a specific skill
(define-read-only (get-skill-average-rating (user principal) (skill-id uint))
  (match (map-get? user-skills { user: user, skill-id: skill-id })
    skill
      (if (is-eq (get endorsement-count skill) u0)
        (ok u0)
        (ok (/ (* (get total-rating skill) u100) (get endorsement-count skill)))
      )
    ERR-SKILL-NOT-FOUND
  )
)

;; Check if one user has endorsed another's skill
(define-read-only (has-endorsed (endorser principal) (target principal) (skill-id uint))
  (is-some (map-get? endorsements { endorser: endorser, target: target, skill-id: skill-id }))
)

;; Get total number of registered users
(define-read-only (get-total-users)
  (var-get total-users)
)

;; Get total number of endorsements
(define-read-only (get-total-endorsements)
  (var-get total-endorsements)
)

;; Get a user's skill count
(define-read-only (get-user-skill-count (user principal))
  (match (map-get? user-profiles user)
    profile (ok (get skill-count profile))
    ERR-NOT-REGISTERED
  )
)
