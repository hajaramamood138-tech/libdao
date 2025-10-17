;; dao-governance
;; Governance contract for LibDAO - handles DAO voting, proposals, and treasury management
;; Provides democratic decision-making for the decentralized library community

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-UNAUTHORIZED (err u203))
(define-constant ERR-INVALID-AMOUNT (err u204))
(define-constant ERR-PROPOSAL-EXPIRED (err u205))
(define-constant ERR-PROPOSAL-ACTIVE (err u206))
(define-constant ERR-ALREADY-VOTED (err u207))
(define-constant ERR-INSUFFICIENT-TOKENS (err u208))
(define-constant ERR-QUORUM-NOT-MET (err u209))
(define-constant ERR-PROPOSAL-NOT-PASSED (err u210))

;; Governance constants
(define-constant GOVERNANCE-TOKEN-NAME "LibDAO")
(define-constant GOVERNANCE-TOKEN-SYMBOL "LDAO")
(define-constant INITIAL-GOVERNANCE-TOKENS u100)
(define-constant PROPOSAL-VOTING-PERIOD u2016) ;; 14 days in blocks
(define-constant MINIMUM-PROPOSAL-STAKE u50)
(define-constant QUORUM-THRESHOLD u20) ;; 20% of total supply
(define-constant PASSING-THRESHOLD u60) ;; 60% of votes to pass
(define-constant EXECUTION-DELAY u144) ;; 1 day delay before execution
(define-constant MAX-PROPOSAL-DESCRIPTION u500)
(define-constant VOTING-REWARD u5)
(define-constant PROPOSAL-REWARD u25)

;; Governance token definition
(define-fungible-token governance-token)

;; Data structures
(define-map dao-members
  { member: principal }
  {
    governance-tokens: uint,
    delegated-to: (optional principal),
    delegation-power: uint,
    proposals-created: uint,
    votes-cast: uint,
    joined-at: uint,
    is-active: bool
  }
)

(define-map governance-proposals
  { proposal-id: uint }
  {
    title: (string-ascii 80),
    description: (string-ascii 500),
    proposer: principal,
    proposal-type: (string-ascii 30),
    target-address: (optional principal),
    amount: uint,
    created-at: uint,
    voting-ends-at: uint,
    executed-at: (optional uint),
    status: (string-ascii 20),
    for-votes: uint,
    against-votes: uint,
    total-voters: uint
  }
)

(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint,
    voted-at: uint,
    delegation-count: uint
  }
)

(define-map vote-delegations
  { delegator: principal }
  {
    delegate: principal,
    delegated-power: uint,
    delegation-date: uint,
    is-active: bool
  }
)

(define-map treasury-allocations
  { allocation-id: uint }
  {
    purpose: (string-ascii 50),
    amount: uint,
    recipient: (optional principal),
    allocated-at: uint,
    spent-amount: uint,
    is-active: bool
  }
)

(define-map member-rewards
  { member: principal }
  {
    total-earned: uint,
    unclaimed-rewards: uint,
    last-claim: uint
  }
)

;; Variables
(define-data-var next-proposal-id uint u1)
(define-data-var next-allocation-id uint u1)
(define-data-var total-dao-members uint u0)
(define-data-var active-proposals uint u0)
(define-data-var total-governance-supply uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var total-votes-cast uint u0)

;; DAO membership functions
(define-public (join-dao)
  (let (
    (member tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (is-none (map-get? dao-members { member: member })) ERR-ALREADY-EXISTS)
    
    ;; Create DAO member profile
    (map-set dao-members
      { member: member }
      {
        governance-tokens: INITIAL-GOVERNANCE-TOKENS,
        delegated-to: none,
        delegation-power: u0,
        proposals-created: u0,
        votes-cast: u0,
        joined-at: current-block,
        is-active: true
      }
    )
    
    ;; Initialize rewards tracking
    (map-set member-rewards
      { member: member }
      {
        total-earned: u0,
        unclaimed-rewards: u0,
        last-claim: current-block
      }
    )
    
    ;; Mint initial governance tokens
    (try! (ft-mint? governance-token INITIAL-GOVERNANCE-TOKENS member))
    
    (var-set total-dao-members (+ (var-get total-dao-members) u1))
    (var-set total-governance-supply (+ (var-get total-governance-supply) INITIAL-GOVERNANCE-TOKENS))
    (ok true)
  )
)

;; Proposal management
(define-public (create-proposal (title (string-ascii 80)) (description (string-ascii 500)) 
                               (proposal-type (string-ascii 30)) (target-address (optional principal)) (amount uint))
  (let (
    (proposal-id (var-get next-proposal-id))
    (proposer tx-sender)
    (current-block stacks-block-height)
    (member-info (unwrap! (map-get? dao-members { member: proposer }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active member-info) ERR-UNAUTHORIZED)
    (asserts! (>= (get governance-tokens member-info) MINIMUM-PROPOSAL-STAKE) ERR-INSUFFICIENT-TOKENS)
    (asserts! (> (len title) u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len description) u0) ERR-INVALID-AMOUNT)
    
    ;; Stake tokens for proposal creation
    (try! (ft-transfer? governance-token MINIMUM-PROPOSAL-STAKE proposer (as-contract tx-sender)))
    
    ;; Create proposal
    (map-set governance-proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        proposer: proposer,
        proposal-type: proposal-type,
        target-address: target-address,
        amount: amount,
        created-at: current-block,
        voting-ends-at: (+ current-block PROPOSAL-VOTING-PERIOD),
        executed-at: none,
        status: "active",
        for-votes: u0,
        against-votes: u0,
        total-voters: u0
      }
    )
    
    ;; Update member stats
    (map-set dao-members
      { member: proposer }
      (merge member-info {
        proposals-created: (+ (get proposals-created member-info) u1),
        governance-tokens: (- (get governance-tokens member-info) MINIMUM-PROPOSAL-STAKE)
      })
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set active-proposals (+ (var-get active-proposals) u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let (
    (voter tx-sender)
    (current-block stacks-block-height)
    (proposal (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
    (member-info (unwrap! (map-get? dao-members { member: voter }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active member-info) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-EXPIRED)
    (asserts! (< current-block (get voting-ends-at proposal)) ERR-PROPOSAL-EXPIRED)
    
    ;; Check if already voted
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })) ERR-ALREADY-VOTED)
    
    ;; Calculate voting power (own tokens + delegated power)
    (let (
      (own-tokens (get governance-tokens member-info))
      (delegated-power (get delegation-power member-info))
      (total-voting-power (+ own-tokens delegated-power))
    )
      (asserts! (> total-voting-power u0) ERR-INSUFFICIENT-TOKENS)
      
      ;; Record vote
      (map-set proposal-votes
        { proposal-id: proposal-id, voter: voter }
        {
          vote: support,
          voting-power: total-voting-power,
          voted-at: current-block,
          delegation-count: delegated-power
        }
      )
      
      ;; Update proposal vote tallies
      (map-set governance-proposals
        { proposal-id: proposal-id }
        (merge proposal {
          for-votes: (if support (+ (get for-votes proposal) total-voting-power) (get for-votes proposal)),
          against-votes: (if (not support) (+ (get against-votes proposal) total-voting-power) (get against-votes proposal)),
          total-voters: (+ (get total-voters proposal) u1)
        })
      )
      
      ;; Update member stats and reward
      (map-set dao-members
        { member: voter }
        (merge member-info {
          votes-cast: (+ (get votes-cast member-info) u1)
        })
      )
      
      ;; Add voting rewards
      (let (
        (rewards (default-to { total-earned: u0, unclaimed-rewards: u0, last-claim: current-block } 
                             (map-get? member-rewards { member: voter })))
      )
        (map-set member-rewards
          { member: voter }
          (merge rewards {
            total-earned: (+ (get total-earned rewards) VOTING-REWARD),
            unclaimed-rewards: (+ (get unclaimed-rewards rewards) VOTING-REWARD)
          })
        )
      )
      
      (var-set total-votes-cast (+ (var-get total-votes-cast) u1))
      (ok true)
    )
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
    (current-block stacks-block-height)
  )
    (asserts! (is-eq (get status proposal) "active") ERR-PROPOSAL-ACTIVE)
    (asserts! (>= current-block (get voting-ends-at proposal)) ERR-PROPOSAL-ACTIVE)
    
    ;; Check if proposal passed
    (let (
      (total-votes (+ (get for-votes proposal) (get against-votes proposal)))
      (total-supply (var-get total-governance-supply))
      (quorum-met (>= (* total-votes u100) (* total-supply QUORUM-THRESHOLD)))
      (proposal-passed (and quorum-met 
                           (>= (* (get for-votes proposal) u100) 
                               (* total-votes PASSING-THRESHOLD))))
    )
      (if proposal-passed
        (begin
          ;; Execute the proposal based on type
          (if (is-eq (get proposal-type proposal) "treasury-allocation")
            (try! (execute-treasury-allocation proposal-id (get amount proposal) (get target-address proposal)))
            (if (is-eq (get proposal-type proposal) "policy-change")
              true ;; Policy changes would be handled off-chain
              (if (is-eq (get proposal-type proposal) "member-action")
                true ;; Member actions would be handled by other contracts
                true
              )
            )
          )
          
          ;; Mark as executed
          (map-set governance-proposals
            { proposal-id: proposal-id }
            (merge proposal {
              status: "executed",
              executed-at: (some current-block)
            })
          )
          
          ;; Return stake to proposer and reward them
          (try! (as-contract (ft-transfer? governance-token MINIMUM-PROPOSAL-STAKE tx-sender (get proposer proposal))))
          (try! (ft-mint? governance-token PROPOSAL-REWARD (get proposer proposal)))
          
          ;; Update proposer rewards
          (let (
            (proposer-rewards (default-to { total-earned: u0, unclaimed-rewards: u0, last-claim: current-block } 
                                         (map-get? member-rewards { member: (get proposer proposal) })))
          )
            (map-set member-rewards
              { member: (get proposer proposal) }
              (merge proposer-rewards {
                total-earned: (+ (get total-earned proposer-rewards) PROPOSAL-REWARD),
                unclaimed-rewards: (+ (get unclaimed-rewards proposer-rewards) PROPOSAL-REWARD)
              })
            )
          )
        )
        (begin
          ;; Mark as rejected
          (map-set governance-proposals
            { proposal-id: proposal-id }
            (merge proposal { status: "rejected" })
          )
          
          ;; Forfeit proposer stake to treasury
          (var-set treasury-balance (+ (var-get treasury-balance) MINIMUM-PROPOSAL-STAKE))
        )
      )
      
      (var-set active-proposals (- (var-get active-proposals) u1))
      (ok proposal-passed)
    )
  )
)

;; Vote delegation system
(define-public (delegate-votes (delegate principal))
  (let (
    (delegator tx-sender)
    (current-block stacks-block-height)
    (delegator-info (unwrap! (map-get? dao-members { member: delegator }) ERR-NOT-FOUND))
    (delegate-info (unwrap! (map-get? dao-members { member: delegate }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active delegator-info) ERR-UNAUTHORIZED)
    (asserts! (get is-active delegate-info) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq delegator delegate)) ERR-INVALID-AMOUNT)
    
    ;; Remove existing delegation if any
    (match (get delegated-to delegator-info)
      some-existing-delegate (let (
                               (existing-delegate-info (unwrap! (map-get? dao-members { member: some-existing-delegate }) ERR-NOT-FOUND))
                               (delegation-power (get governance-tokens delegator-info))
                             )
                             (map-set dao-members
                               { member: some-existing-delegate }
                               (merge existing-delegate-info {
                                 delegation-power: (- (get delegation-power existing-delegate-info) delegation-power)
                               })
                             )
                           )
      true
    )
    
    ;; Set new delegation
    (let (
      (delegation-power (get governance-tokens delegator-info))
    )
      (map-set vote-delegations
        { delegator: delegator }
        {
          delegate: delegate,
          delegated-power: delegation-power,
          delegation-date: current-block,
          is-active: true
        }
      )
      
      ;; Update delegator
      (map-set dao-members
        { member: delegator }
        (merge delegator-info { delegated-to: (some delegate) })
      )
      
      ;; Update delegate
      (map-set dao-members
        { member: delegate }
        (merge delegate-info {
          delegation-power: (+ (get delegation-power delegate-info) delegation-power)
        })
      )
    )
    (ok true)
  )
)

;; Reward claiming
(define-public (claim-rewards)
  (let (
    (member tx-sender)
    (rewards (unwrap! (map-get? member-rewards { member: member }) ERR-NOT-FOUND))
    (current-block stacks-block-height)
  )
    (asserts! (> (get unclaimed-rewards rewards) u0) ERR-INVALID-AMOUNT)
    
    ;; Mint reward tokens
    (try! (ft-mint? governance-token (get unclaimed-rewards rewards) member))
    
    ;; Update rewards tracking
    (map-set member-rewards
      { member: member }
      (merge rewards {
        unclaimed-rewards: u0,
        last-claim: current-block
      })
    )
    
    ;; Update member token balance
    (let (
      (member-info (unwrap! (map-get? dao-members { member: member }) ERR-NOT-FOUND))
    )
      (map-set dao-members
        { member: member }
        (merge member-info {
          governance-tokens: (+ (get governance-tokens member-info) (get unclaimed-rewards rewards))
        })
      )
    )
    
    (var-set total-governance-supply (+ (var-get total-governance-supply) (get unclaimed-rewards rewards)))
    (ok (get unclaimed-rewards rewards))
  )
)

;; Treasury management
(define-private (execute-treasury-allocation (proposal-id uint) (amount uint) (recipient (optional principal)))
  (let (
    (allocation-id (var-get next-allocation-id))
  )
    (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-TOKENS)
    
    ;; Create allocation record
    (map-set treasury-allocations
      { allocation-id: allocation-id }
      {
        purpose: "dao-proposal",
        amount: amount,
        recipient: recipient,
        allocated-at: stacks-block-height,
        spent-amount: u0,
        is-active: true
      }
    )
    
    ;; Transfer funds if recipient specified
    (match recipient
      some-recipient (begin
                       (try! (as-contract (ft-transfer? governance-token amount tx-sender some-recipient)))
                       (var-set treasury-balance (- (var-get treasury-balance) amount))
                     )
      true
    )
    
    (var-set next-allocation-id (+ allocation-id u1))
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-dao-member (member principal))
  (map-get? dao-members { member: member })
)

(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-vote-delegation (delegator principal))
  (map-get? vote-delegations { delegator: delegator })
)

(define-read-only (get-member-rewards (member principal))
  (map-get? member-rewards { member: member })
)

(define-read-only (get-treasury-allocation (allocation-id uint))
  (map-get? treasury-allocations { allocation-id: allocation-id })
)

(define-read-only (get-governance-token-balance (member principal))
  (ft-get-balance governance-token member)
)

(define-read-only (get-governance-stats)
  {
    total-dao-members: (var-get total-dao-members),
    active-proposals: (var-get active-proposals),
    total-governance-supply: (var-get total-governance-supply),
    treasury-balance: (var-get treasury-balance),
    total-votes-cast: (var-get total-votes-cast),
    next-proposal-id: (var-get next-proposal-id)
  }
)

