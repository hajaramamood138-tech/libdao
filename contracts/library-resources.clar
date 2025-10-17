;; library-resources
;; Main contract for LibDAO - manages digital resources, borrowing, and member reputation
;; Handles the core library functionality with community-driven resource sharing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-UNAUTHORIZED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-RESOURCE-UNAVAILABLE (err u105))
(define-constant ERR-BORROWING-LIMIT-EXCEEDED (err u106))
(define-constant ERR-OVERDUE-RETURN (err u107))
(define-constant ERR-INVALID-RATING (err u108))
(define-constant ERR-ALREADY-BORROWED (err u109))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u110))

;; Membership and borrowing constants
(define-constant INITIAL-MEMBER-TOKENS u1000)
(define-constant BASIC-MEMBER-LIMIT u3)
(define-constant ACTIVE-MEMBER-LIMIT u5)
(define-constant TRUSTED-MEMBER-LIMIT u10)
(define-constant BASIC-BORROW-PERIOD u1008) ;; 7 days in blocks
(define-constant ACTIVE-BORROW-PERIOD u2160) ;; 15 days in blocks
(define-constant TRUSTED-BORROW-PERIOD u4320) ;; 30 days in blocks
(define-constant BASIC-TIER-THRESHOLD u0)
(define-constant ACTIVE-TIER_THRESHOLD u101)
(define-constant TRUSTED-TIER-THRESHOLD u501)
(define-constant CONTRIBUTION-REWARD u50)
(define-constant RATING-REWARD u2)

;; Token definition
(define-fungible-token lib-token)

;; Data structures
(define-map library-members
  { member: principal }
  {
    reputation-score: uint,
    total-contributions: uint,
    total-borrows: uint,
    active-borrows: uint,
    total-ratings-given: uint,
    overdue-count: uint,
    member-since: uint,
    is-active: bool
  }
)

(define-map digital-resources
  { resource-id: uint }
  {
    title: (string-ascii 100),
    author: (string-ascii 50),
    category: (string-ascii 30),
    description: (string-ascii 300),
    content-hash: (string-ascii 64),
    contributor: principal,
    access-level: (string-ascii 20),
    total-borrows: uint,
    average-rating: uint,
    total-ratings: uint,
    is-available: bool,
    added-at: uint
  }
)

(define-map resource-borrows
  { resource-id: uint, borrower: principal }
  {
    borrowed-at: uint,
    due-date: uint,
    returned-at: (optional uint),
    is-overdue: bool,
    renewal-count: uint
  }
)

(define-map resource-ratings
  { resource-id: uint, rater: principal }
  {
    rating: uint,
    review: (string-ascii 200),
    rated-at: uint
  }
)

(define-map member-borrowing-history
  { member: principal }
  { borrowed-resources: (list 20 uint) }
)

(define-map resource-availability
  { resource-id: uint }
  {
    total-copies: uint,
    available-copies: uint,
    current-borrowers: (list 10 principal)
  }
)

;; Variables
(define-data-var next-resource-id uint u1)
(define-data-var total-members uint u0)
(define-data-var total-resources uint u0)
(define-data-var total-active-borrows uint u0)
(define-data-var total-tokens-distributed uint u0)
(define-data-var library-treasury uint u0)

;; Member management functions
(define-public (register-member)
  (let (
    (member tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (is-none (map-get? library-members { member: member })) ERR-ALREADY-EXISTS)
    
    ;; Create member profile
    (map-set library-members
      { member: member }
      {
        reputation-score: u10, ;; Starting reputation
        total-contributions: u0,
        total-borrows: u0,
        active-borrows: u0,
        total-ratings-given: u0,
        overdue-count: u0,
        member-since: current-block,
        is-active: true
      }
    )
    
    ;; Initialize borrowing history
    (map-set member-borrowing-history
      { member: member }
      { borrowed-resources: (list) }
    )
    
    ;; Mint initial tokens for new member
    (try! (ft-mint? lib-token INITIAL-MEMBER-TOKENS member))
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) INITIAL-MEMBER-TOKENS))
    (ok true)
  )
)

;; Resource contribution and management
(define-public (contribute-resource (title (string-ascii 100)) (author (string-ascii 50)) 
                                   (category (string-ascii 30)) (description (string-ascii 300))
                                   (content-hash (string-ascii 64)) (access-level (string-ascii 20))
                                   (total-copies uint))
  (let (
    (resource-id (var-get next-resource-id))
    (contributor tx-sender)
    (current-block stacks-block-height)
    (member-info (unwrap! (map-get? library-members { member: contributor }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active member-info) ERR-UNAUTHORIZED)
    (asserts! (> total-copies u0) ERR-INVALID-AMOUNT)
    (asserts! (> (len title) u0) ERR-INVALID-AMOUNT)
    
    ;; Add resource to library
    (map-set digital-resources
      { resource-id: resource-id }
      {
        title: title,
        author: author,
        category: category,
        description: description,
        content-hash: content-hash,
        contributor: contributor,
        access-level: access-level,
        total-borrows: u0,
        average-rating: u0,
        total-ratings: u0,
        is-available: true,
        added-at: current-block
      }
    )
    
    ;; Set resource availability
    (map-set resource-availability
      { resource-id: resource-id }
      {
        total-copies: total-copies,
        available-copies: total-copies,
        current-borrowers: (list)
      }
    )
    
    ;; Update contributor stats and reward them
    (map-set library-members
      { member: contributor }
      (merge member-info {
        reputation-score: (+ (get reputation-score member-info) u10),
        total-contributions: (+ (get total-contributions member-info) u1)
      })
    )
    
    ;; Mint reward tokens for contribution
    (try! (ft-mint? lib-token CONTRIBUTION-REWARD contributor))
    
    (var-set next-resource-id (+ resource-id u1))
    (var-set total-resources (+ (var-get total-resources) u1))
    (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) CONTRIBUTION-REWARD))
    (ok resource-id)
  )
)

;; Borrowing system
(define-public (borrow-resource (resource-id uint))
  (let (
    (borrower tx-sender)
    (current-block stacks-block-height)
    (member-info (unwrap! (map-get? library-members { member: borrower }) ERR-NOT-FOUND))
    (resource (unwrap! (map-get? digital-resources { resource-id: resource-id }) ERR-NOT-FOUND))
    (availability (unwrap! (map-get? resource-availability { resource-id: resource-id }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active member-info) ERR-UNAUTHORIZED)
    (asserts! (get is-available resource) ERR-RESOURCE-UNAVAILABLE)
    (asserts! (> (get available-copies availability) u0) ERR-RESOURCE-UNAVAILABLE)
    
    ;; Check if member hasn't already borrowed this resource
    (asserts! (is-none (map-get? resource-borrows { resource-id: resource-id, borrower: borrower })) ERR-ALREADY-BORROWED)
    
    ;; Check borrowing limits based on member tier
    (let (
      (reputation (get reputation-score member-info))
      (active-borrows (get active-borrows member-info))
      (borrowing-limit (get-borrowing-limit reputation))
      (borrow-period (get-borrow-period reputation))
      (due-date (+ current-block borrow-period))
    )
      (asserts! (< active-borrows borrowing-limit) ERR-BORROWING-LIMIT-EXCEEDED)
      
      ;; Check access level requirements
      (asserts! (can-access-resource? reputation (get access-level resource)) ERR-INSUFFICIENT-REPUTATION)
      
      ;; Create borrow record
      (map-set resource-borrows
        { resource-id: resource-id, borrower: borrower }
        {
          borrowed-at: current-block,
          due-date: due-date,
          returned-at: none,
          is-overdue: false,
          renewal-count: u0
        }
      )
      
      ;; Update resource availability
      (map-set resource-availability
        { resource-id: resource-id }
        (merge availability {
          available-copies: (- (get available-copies availability) u1),
          current-borrowers: (unwrap! (as-max-len? (append (get current-borrowers availability) borrower) u10) ERR-INVALID-AMOUNT)
        })
      )
      
      ;; Update member stats
      (map-set library-members
        { member: borrower }
        (merge member-info {
          total-borrows: (+ (get total-borrows member-info) u1),
          active-borrows: (+ (get active-borrows member-info) u1)
        })
      )
      
      ;; Update resource stats
      (map-set digital-resources
        { resource-id: resource-id }
        (merge resource {
          total-borrows: (+ (get total-borrows resource) u1)
        })
      )
      
      ;; Update borrowing history
      (let (
        (history (default-to { borrowed-resources: (list) } (map-get? member-borrowing-history { member: borrower })))
        (resource-list (get borrowed-resources history))
      )
        (map-set member-borrowing-history
          { member: borrower }
          { borrowed-resources: (unwrap! (as-max-len? (append resource-list resource-id) u20) ERR-INVALID-AMOUNT) }
        )
      )
      
      (var-set total-active-borrows (+ (var-get total-active-borrows) u1))
      (ok true)
    )
  )
)

(define-public (return-resource (resource-id uint))
  (let (
    (borrower tx-sender)
    (current-block stacks-block-height)
    (borrow-record (unwrap! (map-get? resource-borrows { resource-id: resource-id, borrower: borrower }) ERR-NOT-FOUND))
    (member-info (unwrap! (map-get? library-members { member: borrower }) ERR-NOT-FOUND))
    (availability (unwrap! (map-get? resource-availability { resource-id: resource-id }) ERR-NOT-FOUND))
  )
    ;; Check if already returned
    (asserts! (is-none (get returned-at borrow-record)) ERR-UNAUTHORIZED)
    
    ;; Update borrow record
    (let (
      (is-overdue (> current-block (get due-date borrow-record)))
    )
      (map-set resource-borrows
        { resource-id: resource-id, borrower: borrower }
        (merge borrow-record {
          returned-at: (some current-block),
          is-overdue: is-overdue
        })
      )
      
      ;; Update member stats
      (map-set library-members
        { member: borrower }
        (merge member-info {
          active-borrows: (- (get active-borrows member-info) u1),
          reputation-score: (if is-overdue 
                              (if (> (get reputation-score member-info) u5) (- (get reputation-score member-info) u5) u0)
                              (+ (get reputation-score member-info) u1)),
          overdue-count: (if is-overdue (+ (get overdue-count member-info) u1) (get overdue-count member-info))
        })
      )
      
      ;; Update resource availability
      (map-set resource-availability
        { resource-id: resource-id }
        (merge availability {
          available-copies: (+ (get available-copies availability) u1),
          current-borrowers: (filter-borrower (get current-borrowers availability) borrower)
        })
      )
      
      (var-set total-active-borrows (- (var-get total-active-borrows) u1))
      (ok true)
    )
  )
)

;; Rating system
(define-public (rate-resource (resource-id uint) (rating uint) (review (string-ascii 200)))
  (let (
    (rater tx-sender)
    (current-block stacks-block-height)
    (member-info (unwrap! (map-get? library-members { member: rater }) ERR-NOT-FOUND))
    (resource (unwrap! (map-get? digital-resources { resource-id: resource-id }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active member-info) ERR-UNAUTHORIZED)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    
    ;; Check if user has previously borrowed this resource
    (asserts! (is-some (map-get? resource-borrows { resource-id: resource-id, borrower: rater })) ERR-UNAUTHORIZED)
    
    ;; Prevent duplicate ratings
    (asserts! (is-none (map-get? resource-ratings { resource-id: resource-id, rater: rater })) ERR-ALREADY-EXISTS)
    
    ;; Add rating
    (map-set resource-ratings
      { resource-id: resource-id, rater: rater }
      {
        rating: rating,
        review: review,
        rated-at: current-block
      }
    )
    
    ;; Update resource average rating
    (let (
      (total-ratings (+ (get total-ratings resource) u1))
      (current-average (get average-rating resource))
      (new-average (if (is-eq (get total-ratings resource) u0)
                     rating
                     (/ (+ (* current-average (get total-ratings resource)) rating) total-ratings)
                   ))
    )
      (map-set digital-resources
        { resource-id: resource-id }
        (merge resource {
          average-rating: new-average,
          total-ratings: total-ratings
        })
      )
    )
    
    ;; Update member stats and reward
    (map-set library-members
      { member: rater }
      (merge member-info {
        total-ratings-given: (+ (get total-ratings-given member-info) u1),
        reputation-score: (+ (get reputation-score member-info) u1)
      })
    )
    
    ;; Mint reward tokens for rating
    (try! (ft-mint? lib-token RATING-REWARD rater))
    
    (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) RATING-REWARD))
    (ok true)
  )
)

;; Helper functions
(define-private (get-borrowing-limit (reputation uint))
  (if (>= reputation TRUSTED-TIER-THRESHOLD)
    TRUSTED-MEMBER-LIMIT
    (if (>= reputation ACTIVE-TIER_THRESHOLD)
      ACTIVE-MEMBER-LIMIT
      BASIC-MEMBER-LIMIT
    )
  )
)

(define-private (get-borrow-period (reputation uint))
  (if (>= reputation TRUSTED-TIER-THRESHOLD)
    TRUSTED-BORROW-PERIOD
    (if (>= reputation ACTIVE-TIER_THRESHOLD)
      ACTIVE-BORROW-PERIOD
      BASIC-BORROW-PERIOD
    )
  )
)

(define-private (can-access-resource? (reputation uint) (access-level (string-ascii 20)))
  (or 
    (is-eq access-level "public")
    (and (is-eq access-level "premium") (>= reputation ACTIVE-TIER_THRESHOLD))
    (and (is-eq access-level "restricted") (>= reputation TRUSTED-TIER-THRESHOLD))
  )
)

(define-private (filter-borrower (borrowers (list 10 principal)) (borrower-to-remove principal))
  (filter is-not-target-borrower borrowers)
)

(define-private (is-not-target-borrower (borrower principal))
  (not (is-eq borrower tx-sender))
)

;; Read-only functions
(define-read-only (get-member-profile (member principal))
  (map-get? library-members { member: member })
)

(define-read-only (get-resource-info (resource-id uint))
  (map-get? digital-resources { resource-id: resource-id })
)

(define-read-only (get-resource-availability (resource-id uint))
  (map-get? resource-availability { resource-id: resource-id })
)

(define-read-only (get-borrow-record (resource-id uint) (borrower principal))
  (map-get? resource-borrows { resource-id: resource-id, borrower: borrower })
)

(define-read-only (get-resource-rating (resource-id uint) (rater principal))
  (map-get? resource-ratings { resource-id: resource-id, rater: rater })
)

(define-read-only (get-member-borrowing-history (member principal))
  (map-get? member-borrowing-history { member: member })
)

(define-read-only (get-token-balance (member principal))
  (ft-get-balance lib-token member)
)

(define-read-only (get-total-supply)
  (ft-get-supply lib-token)
)

(define-read-only (get-library-stats)
  {
    total-members: (var-get total-members),
    total-resources: (var-get total-resources),
    total-active-borrows: (var-get total-active-borrows),
    total-tokens-distributed: (var-get total-tokens-distributed),
    next-resource-id: (var-get next-resource-id)
  }
)

