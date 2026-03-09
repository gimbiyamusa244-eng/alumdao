;; AlumDAO - Blockchain Alumni DAO Smart Contract
;; A decentralized autonomous organization for governing alumni contributions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-invalid-proposal (err u103))
(define-constant err-proposal-expired (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-insufficient-voting-power (err u106))
(define-constant err-proposal-not-passed (err u107))
(define-constant err-proposal-already-executed (err u108))
(define-constant err-invalid-amount (err u109))
(define-constant err-not-initialized (err u110))
(define-constant err-already-initialized (err u111))
(define-constant err-invalid-duration (err u112))

;; Proposal types
(define-constant proposal-type-general u1)
(define-constant proposal-type-funding u2)
(define-constant proposal-type-member-add u3)
(define-constant proposal-type-member-remove u4)

;; Configuration
(define-constant min-voting-power u100)
(define-constant quorum-percentage u51) ;; 51% quorum required
(define-constant proposal-duration u144) ;; ~1 day in blocks (assuming 10 min blocks)

;; Data Variables
(define-data-var dao-initialized bool false)
(define-data-var total-members uint u0)
(define-data-var total-contributions uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var dao-name (string-ascii 50) "")
(define-data-var dao-description (string-utf8 256) u"")
(define-data-var min-proposal-threshold uint u1000)

;; Data Maps

;; Member information
(define-map members
  principal
  {
    joined-at: uint,
    total-contributions: uint,
    voting-power: uint,
    active: bool,
    reputation-score: uint
  }
)

;; Contribution records
(define-map contributions
  { member: principal, contribution-id: uint }
  {
    amount: uint,
    description: (string-utf8 256),
    timestamp: uint,
    verified: bool
  }
)

;; Member contribution counter
(define-map member-contribution-count
  principal
  uint
)

;; Proposals
(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    proposal-type: uint,
    amount: uint,
    recipient: (optional principal),
    created-at: uint,
    expires-at: uint,
    yes-votes: uint,
    no-votes: uint,
    total-votes: uint,
    executed: bool,
    passed: bool
  }
)

;; Vote records
(define-map votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint,
    timestamp: uint
  }
)

;; Admin list
(define-map admins
  principal
  bool
)

;; Private Functions

(define-private (is-dao-admin (address principal))
  (or
    (is-eq address contract-owner)
    (default-to false (map-get? admins address))
  )
)

(define-private (calculate-voting-power (contribution-amount uint))
  (if (>= contribution-amount u10000)
    u1000
    (if (>= contribution-amount u5000)
      u500
      (if (>= contribution-amount u1000)
        u200
        (if (>= contribution-amount u100)
          u100
          u50
        )
      )
    )
  )
)

(define-private (calculate-quorum (total-voting-power uint))
  (/ (* total-voting-power quorum-percentage) u100)
)

(define-private (get-total-voting-power)
  (var-get total-contributions)
)

;; Public Functions

;; Initialize the DAO
(define-public (initialize (name (string-ascii 50)) (description (string-utf8 256)) (threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get dao-initialized)) err-already-initialized)
    (var-set dao-name name)
    (var-set dao-description description)
    (var-set min-proposal-threshold threshold)
    (var-set dao-initialized true)
    (ok true)
  )
)

;; Add a new member
(define-public (add-member (member principal))
  (let
    (
      (current-height stacks-block-height)
    )
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (is-dao-admin tx-sender) err-owner-only)
    (asserts! (is-none (map-get? members member)) err-already-member)
    (map-set members member {
      joined-at: current-height,
      total-contributions: u0,
      voting-power: u0,
      active: true,
      reputation-score: u100
    })
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

;; Remove a member
(define-public (remove-member (member principal))
  (begin
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (is-dao-admin tx-sender) err-owner-only)
    (match (map-get? members member)
      member-data
        (begin
          (map-set members member (merge member-data { active: false }))
          (var-set total-members (- (var-get total-members) u1))
          (ok true)
        )
      err-not-member
    )
  )
)

;; Submit a contribution
(define-public (submit-contribution (amount uint) (description (string-utf8 256)))
  (let
    (
      (member-info (unwrap! (map-get? members tx-sender) err-not-member))
      (contribution-count (default-to u0 (map-get? member-contribution-count tx-sender)))
      (new-total (+ (get total-contributions member-info) amount))
      (new-voting-power (calculate-voting-power new-total))
      (current-height stacks-block-height)
    )
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (get active member-info) err-not-member)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Record the contribution
    (map-set contributions
      { member: tx-sender, contribution-id: contribution-count }
      {
        amount: amount,
        description: description,
        timestamp: current-height,
        verified: false
      }
    )
    
    ;; Update member information
    (map-set members tx-sender (merge member-info {
      total-contributions: new-total,
      voting-power: new-voting-power,
      reputation-score: (+ (get reputation-score member-info) u10)
    }))
    
    ;; Update counters
    (map-set member-contribution-count tx-sender (+ contribution-count u1))
    (var-set total-contributions (+ (var-get total-contributions) amount))
    
    (ok contribution-count)
  )
)

;; Verify a contribution (admin only)
(define-public (verify-contribution (member principal) (contribution-id uint))
  (let
    (
      (contribution (unwrap! (map-get? contributions { member: member, contribution-id: contribution-id }) err-invalid-proposal))
    )
    (asserts! (is-dao-admin tx-sender) err-owner-only)
    (map-set contributions
      { member: member, contribution-id: contribution-id }
      (merge contribution { verified: true })
    )
    (ok true)
  )
)

;; Create a proposal
(define-public (create-proposal 
  (title (string-utf8 100))
  (description (string-utf8 500))
  (proposal-type uint)
  (amount uint)
  (recipient (optional principal))
)
  (let
    (
      (member-info (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal-id (var-get proposal-nonce))
      (current-height stacks-block-height)
    )
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (get active member-info) err-not-member)
    (asserts! (>= (get voting-power member-info) min-voting-power) err-insufficient-voting-power)
    
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: title,
      description: description,
      proposal-type: proposal-type,
      amount: amount,
      recipient: recipient,
      created-at: current-height,
      expires-at: (+ current-height proposal-duration),
      yes-votes: u0,
      no-votes: u0,
      total-votes: u0,
      executed: false,
      passed: false
    })
    
    (var-set proposal-nonce (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let
    (
      (member-info (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal (unwrap! (map-get? proposals proposal-id) err-invalid-proposal))
      (voter-power (get voting-power member-info))
      (current-height stacks-block-height)
    )
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (get active member-info) err-not-member)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
    (asserts! (< current-height (get expires-at proposal)) err-proposal-expired)
    (asserts! (not (get executed proposal)) err-proposal-already-executed)
    
    ;; Record the vote
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote,
        voting-power: voter-power,
        timestamp: current-height
      }
    )
    
    ;; Update proposal vote counts
    (map-set proposals proposal-id
      (merge proposal {
        yes-votes: (if vote (+ (get yes-votes proposal) voter-power) (get yes-votes proposal)),
        no-votes: (if vote (get no-votes proposal) (+ (get no-votes proposal) voter-power)),
        total-votes: (+ (get total-votes proposal) voter-power)
      })
    )
    
    (ok true)
  )
)

;; Execute a proposal
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-invalid-proposal))
      (total-power (get-total-voting-power))
      (required-quorum (calculate-quorum total-power))
      (current-height stacks-block-height)
    )
    (asserts! (var-get dao-initialized) err-not-initialized)
    (asserts! (>= current-height (get expires-at proposal)) err-proposal-not-passed)
    (asserts! (not (get executed proposal)) err-proposal-already-executed)
    (asserts! (>= (get total-votes proposal) required-quorum) err-proposal-not-passed)
    (asserts! (> (get yes-votes proposal) (get no-votes proposal)) err-proposal-not-passed)
    
    ;; Mark proposal as executed and passed
    (map-set proposals proposal-id
      (merge proposal {
        executed: true,
        passed: true
      })
    )
    
    (ok true)
  )
)

;; Add an admin
(define-public (add-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set admins admin true)
    (ok true)
  )
)

;; Remove an admin
(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete admins admin)
    (ok true)
  )
)

;; Read-only Functions

;; Get member information
(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

;; Get proposal details
(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get vote record
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get contribution details
(define-read-only (get-contribution (member principal) (contribution-id uint))
  (map-get? contributions { member: member, contribution-id: contribution-id })
)

;; Get member contribution count
(define-read-only (get-member-contribution-count (member principal))
  (default-to u0 (map-get? member-contribution-count member))
)

;; Get voting power for a member
(define-read-only (get-voting-power (member principal))
  (match (map-get? members member)
    member-info (ok (get voting-power member-info))
    err-not-member
  )
)

;; Check if a member is active
(define-read-only (is-member-active (member principal))
  (match (map-get? members member)
    member-info (ok (get active member-info))
    err-not-member
  )
)

;; Check if proposal is still active
(define-read-only (check-proposal-active (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (ok (and
        (< stacks-block-height (get expires-at proposal))
        (not (get executed proposal))
      ))
    err-invalid-proposal
  )
)

;; Get DAO statistics
(define-read-only (get-dao-stats)
  (ok {
    total-members: (var-get total-members),
    total-contributions: (var-get total-contributions),
    total-proposals: (var-get proposal-nonce),
    dao-name: (var-get dao-name),
    initialized: (var-get dao-initialized)
  })
)

;; Get proposal vote summary
(define-read-only (get-proposal-vote-summary (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (ok {
        yes-votes: (get yes-votes proposal),
        no-votes: (get no-votes proposal),
        total-votes: (get total-votes proposal),
        quorum-met: (>= (get total-votes proposal) (calculate-quorum (get-total-voting-power))),
        passed: (and
          (>= (get total-votes proposal) (calculate-quorum (get-total-voting-power)))
          (> (get yes-votes proposal) (get no-votes proposal))
        )
      })
    err-invalid-proposal
  )
)

;; Check if address is admin
(define-read-only (check-is-admin (address principal))
  (ok (is-dao-admin address))
)

;; Get DAO configuration
(define-read-only (get-dao-config)
  (ok {
    min-voting-power: min-voting-power,
    quorum-percentage: quorum-percentage,
    proposal-duration: proposal-duration,
    min-proposal-threshold: (var-get min-proposal-threshold)
  })
)
