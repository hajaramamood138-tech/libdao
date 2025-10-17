;; village-knowledge-vault
;; Village Knowledge Vault - Store and preserve local practices, traditional knowledge, and community wisdom
;; Integrates with LibDAO to provide specialized knowledge management for cultural preservation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u300))
(define-constant ERR-NOT-FOUND (err u301))
(define-constant ERR-ALREADY-EXISTS (err u302))
(define-constant ERR-UNAUTHORIZED (err u303))
(define-constant ERR-INVALID-INPUT (err u304))
(define-constant ERR-KNOWLEDGE-LOCKED (err u305))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u306))
(define-constant ERR-PENDING-VALIDATION (err u307))
(define-constant ERR-INVALID-VALIDATOR (err u308))
(define-constant ERR-VALIDATION-EXPIRED (err u309))
(define-constant ERR-ALREADY-VALIDATED (err u310))

;; Knowledge management constants
(define-constant KNOWLEDGE-CONTRIBUTION-REWARD u25)
(define-constant VALIDATION-REWARD u10)
(define-constant ELDER-VALIDATION-REWARD u15)
(define-constant MINIMUM-ELDER-REPUTATION u500)
(define-constant MINIMUM-VALIDATOR-REPUTATION u100)
(define-constant VALIDATION-PERIOD u720) ;; 5 days in blocks
(define-constant REQUIRED-VALIDATIONS u3)
(define-constant ELDER-VALIDATION-WEIGHT u2)
(define-constant KNOWLEDGE-ACCESS-FEE u5)
(define-constant PREMIUM-KNOWLEDGE-FEE u10)

;; Knowledge categories and types
(define-constant CATEGORY-AGRICULTURE "agriculture")
(define-constant CATEGORY-MEDICINE "traditional-medicine")
(define-constant CATEGORY-CRAFTS "crafts-skills")
(define-constant CATEGORY-STORIES "oral-traditions")
(define-constant CATEGORY-CEREMONIES "ceremonies-rituals")
(define-constant CATEGORY-COOKING "cooking-recipes")
(define-constant CATEGORY-ENVIRONMENTAL "environmental-knowledge")
(define-constant CATEGORY-SOCIAL "social-practices")

;; Token definition for knowledge vault
(define-fungible-token knowledge-token)

;; Data structures
(define-map knowledge-keepers
  { keeper: principal }
  {
    total-contributions: uint,
    validated-contributions: uint,
    reputation-score: uint,
    specializations: (list 5 (string-ascii 30)),
    is-elder: bool,
    is-validator: bool,
    keeper-since: uint,
    cultural-background: (string-ascii 50),
    location: (string-ascii 50),
    is-active: bool
  }
)

(define-map traditional-knowledge
  { knowledge-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 30),
    knowledge-type: (string-ascii 20), ;; practice, story, skill, recipe, etc.
    content-hash: (string-ascii 64),
    contributor: principal,
    cultural-origin: (string-ascii 50),
    geographic-region: (string-ascii 50),
    language: (string-ascii 20),
    access-level: (string-ascii 20), ;; public, restricted, sacred
    validation-status: (string-ascii 20), ;; pending, validated, disputed
    validation-count: uint,
    elder-validations: uint,
    creation-date: uint,
    last-updated: uint,
    view-count: uint,
    preservation-priority: uint, ;; 1-5 scale
    is-endangered: bool,
    multimedia-attachments: uint,
    tags: (list 10 (string-ascii 20))
  }
)

(define-map knowledge-validations
  { knowledge-id: uint, validator: principal }
  {
    validation-type: (string-ascii 20), ;; accuracy, authenticity, completeness
    is-approved: bool,
    validation-notes: (string-ascii 200),
    validator-expertise: (string-ascii 30),
    validated-at: uint,
    validation-weight: uint
  }
)

(define-map knowledge-versions
  { knowledge-id: uint, version: uint }
  {
    content-hash: (string-ascii 64),
    changes-made: (string-ascii 200),
    updated-by: principal,
    update-reason: (string-ascii 100),
    updated-at: uint,
    is-active: bool
  }
)

(define-map knowledge-translations
  { knowledge-id: uint, language: (string-ascii 20) }
  {
    translated-title: (string-ascii 100),
    translated-description: (string-ascii 500),
    content-hash: (string-ascii 64),
    translator: principal,
    translation-quality: uint,
    translated-at: uint,
    is-verified: bool
  }
)

(define-map knowledge-access-records
  { knowledge-id: uint, accessor: principal }
  {
    access-date: uint,
    access-purpose: (string-ascii 100),
    fee-paid: uint,
    permission-granted-by: (optional principal)
  }
)

(define-map cultural-collections
  { collection-id: uint }
  {
    collection-name: (string-ascii 80),
    description: (string-ascii 300),
    curator: principal,
    cultural-group: (string-ascii 50),
    knowledge-items: (list 50 uint),
    is-public: bool,
    created-at: uint,
    last-updated: uint
  }
)

(define-map elder-council
  { elder: principal }
  {
    appointed-by: principal,
    appointment-date: uint,
    cultural-expertise: (list 5 (string-ascii 30)),
    validations-performed: uint,
    council-role: (string-ascii 30),
    is-active: bool
  }
)

;; Variables
(define-data-var next-knowledge-id uint u1)
(define-data-var next-collection-id uint u1)
(define-data-var total-knowledge-keepers uint u0)
(define-data-var total-knowledge-items uint u0)
(define-data-var total-validations uint u0)
(define-data-var total-elder-council-members uint u0)
(define-data-var knowledge-vault-treasury uint u0)

;; Knowledge Keeper Management
(define-public (register-knowledge-keeper (cultural-background (string-ascii 50)) 
                                         (location (string-ascii 50)) 
                                         (specializations (list 5 (string-ascii 30))))
  (let (
    (keeper tx-sender)
    (current-block stacks-block-height)
  )
    (asserts! (is-none (map-get? knowledge-keepers { keeper: keeper })) ERR-ALREADY-EXISTS)
    (asserts! (> (len cultural-background) u0) ERR-INVALID-INPUT)
    (asserts! (> (len location) u0) ERR-INVALID-INPUT)
    
    ;; Create knowledge keeper profile
    (map-set knowledge-keepers
      { keeper: keeper }
      {
        total-contributions: u0,
        validated-contributions: u0,
        reputation-score: u10,
        specializations: specializations,
        is-elder: false,
        is-validator: false,
        keeper-since: current-block,
        cultural-background: cultural-background,
        location: location,
        is-active: true
      }
    )
    
    (var-set total-knowledge-keepers (+ (var-get total-knowledge-keepers) u1))
    (ok true)
  )
)

;; Knowledge Contribution System
(define-public (contribute-knowledge (title (string-ascii 100)) 
                                   (description (string-ascii 500))
                                   (category (string-ascii 30))
                                   (knowledge-type (string-ascii 20))
                                   (content-hash (string-ascii 64))
                                   (cultural-origin (string-ascii 50))
                                   (geographic-region (string-ascii 50))
                                   (language (string-ascii 20))
                                   (access-level (string-ascii 20))
                                   (preservation-priority uint)
                                   (tags (list 10 (string-ascii 20))))
  (let (
    (knowledge-id (var-get next-knowledge-id))
    (contributor tx-sender)
    (current-block stacks-block-height)
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: contributor }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= preservation-priority u1) (<= preservation-priority u5)) ERR-INVALID-INPUT)
    
    ;; Create knowledge entry
    (map-set traditional-knowledge
      { knowledge-id: knowledge-id }
      {
        title: title,
        description: description,
        category: category,
        knowledge-type: knowledge-type,
        content-hash: content-hash,
        contributor: contributor,
        cultural-origin: cultural-origin,
        geographic-region: geographic-region,
        language: language,
        access-level: access-level,
        validation-status: "pending",
        validation-count: u0,
        elder-validations: u0,
        creation-date: current-block,
        last-updated: current-block,
        view-count: u0,
        preservation-priority: preservation-priority,
        is-endangered: (>= preservation-priority u4),
        multimedia-attachments: u0,
        tags: tags
      }
    )
    
    ;; Create initial version record
    (map-set knowledge-versions
      { knowledge-id: knowledge-id, version: u1 }
      {
        content-hash: content-hash,
        changes-made: "Initial contribution",
        updated-by: contributor,
        update-reason: "Knowledge creation",
        updated-at: current-block,
        is-active: true
      }
    )
    
    ;; Update contributor stats
    (map-set knowledge-keepers
      { keeper: contributor }
      (merge keeper-info {
        total-contributions: (+ (get total-contributions keeper-info) u1),
        reputation-score: (+ (get reputation-score keeper-info) u5)
      })
    )
    
    ;; Reward contributor with lib tokens (would need proper interface)
    ;; (try! (ft-mint? knowledge-token KNOWLEDGE-CONTRIBUTION-REWARD contributor))
    
    (var-set next-knowledge-id (+ knowledge-id u1))
    (var-set total-knowledge-items (+ (var-get total-knowledge-items) u1))
    (ok knowledge-id)
  )
)

;; Knowledge Validation System
(define-public (validate-knowledge (knowledge-id uint) 
                                 (validation-type (string-ascii 20))
                                 (is-approved bool)
                                 (validation-notes (string-ascii 200))
                                 (validator-expertise (string-ascii 30)))
  (let (
    (validator tx-sender)
    (current-block stacks-block-height)
    (knowledge (unwrap! (map-get? traditional-knowledge { knowledge-id: knowledge-id }) ERR-NOT-FOUND))
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: validator }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (or (get is-validator keeper-info) (get is-elder keeper-info)) ERR-INVALID-VALIDATOR)
    (asserts! (is-eq (get validation-status knowledge) "pending") ERR-ALREADY-VALIDATED)
    (asserts! (< current-block (+ (get creation-date knowledge) VALIDATION-PERIOD)) ERR-VALIDATION-EXPIRED)
    
    ;; Check if already validated by this validator
    (asserts! (is-none (map-get? knowledge-validations { knowledge-id: knowledge-id, validator: validator })) ERR-ALREADY-VALIDATED)
    
    (let (
      (validation-weight (if (get is-elder keeper-info) ELDER-VALIDATION-WEIGHT u1))
      (reward-amount (if (get is-elder keeper-info) ELDER-VALIDATION-REWARD VALIDATION-REWARD))
    )
      ;; Record validation
      (map-set knowledge-validations
        { knowledge-id: knowledge-id, validator: validator }
        {
          validation-type: validation-type,
          is-approved: is-approved,
          validation-notes: validation-notes,
          validator-expertise: validator-expertise,
          validated-at: current-block,
          validation-weight: validation-weight
        }
      )
      
      ;; Update knowledge validation counts
      (map-set traditional-knowledge
        { knowledge-id: knowledge-id }
        (merge knowledge {
          validation-count: (+ (get validation-count knowledge) u1),
          elder-validations: (if (get is-elder keeper-info) 
                               (+ (get elder-validations knowledge) u1)
                               (get elder-validations knowledge)),
          validation-status: (determine-validation-status knowledge-id)
        })
      )
      
      ;; Update validator stats and reward
      (map-set knowledge-keepers
        { keeper: validator }
        (merge keeper-info {
          reputation-score: (+ (get reputation-score keeper-info) (/ reward-amount u5))
        })
      )
      
      ;; Reward validator with lib tokens (would need proper interface)
      ;; (try! (ft-mint? knowledge-token reward-amount validator))
      
      (var-set total-validations (+ (var-get total-validations) u1))
      (ok true)
    )
  )
)

;; Elder Council Management
(define-public (appoint-elder (elder-candidate principal) 
                            (cultural-expertise (list 5 (string-ascii 30)))
                            (council-role (string-ascii 30)))
  (let (
    (appointer tx-sender)
    (current-block stacks-block-height)
    (candidate-info (unwrap! (map-get? knowledge-keepers { keeper: elder-candidate }) ERR-NOT-FOUND))
  )
    (asserts! (is-eq appointer CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (get is-active candidate-info) ERR-UNAUTHORIZED)
    (asserts! (>= (get reputation-score candidate-info) MINIMUM-ELDER-REPUTATION) ERR-INSUFFICIENT-REPUTATION)
    (asserts! (is-none (map-get? elder-council { elder: elder-candidate })) ERR-ALREADY-EXISTS)
    
    ;; Add to elder council
    (map-set elder-council
      { elder: elder-candidate }
      {
        appointed-by: appointer,
        appointment-date: current-block,
        cultural-expertise: cultural-expertise,
        validations-performed: u0,
        council-role: council-role,
        is-active: true
      }
    )
    
    ;; Update knowledge keeper status
    (map-set knowledge-keepers
      { keeper: elder-candidate }
      (merge candidate-info {
        is-elder: true,
        is-validator: true
      })
    )
    
    (var-set total-elder-council-members (+ (var-get total-elder-council-members) u1))
    (ok true)
  )
)

;; Knowledge Access System
(define-public (access-knowledge (knowledge-id uint) (access-purpose (string-ascii 100)))
  (let (
    (accessor tx-sender)
    (current-block stacks-block-height)
    (knowledge (unwrap! (map-get? traditional-knowledge { knowledge-id: knowledge-id }) ERR-NOT-FOUND))
    (keeper-info (map-get? knowledge-keepers { keeper: accessor }))
  )
    (asserts! (is-eq (get validation-status knowledge) "validated") ERR-PENDING-VALIDATION)
    
    (let (
      (access-fee (determine-access-fee (get access-level knowledge) keeper-info))
    )
      ;; Charge access fee if required (would need proper interface)
      (if (> access-fee u0)
        ;; (try! (ft-transfer? knowledge-token access-fee accessor (as-contract tx-sender)))
        true
        true
      )
      
      ;; Record access
      (map-set knowledge-access-records
        { knowledge-id: knowledge-id, accessor: accessor }
        {
          access-date: current-block,
          access-purpose: access-purpose,
          fee-paid: access-fee,
          permission-granted-by: none
        }
      )
      
      ;; Update view count
      (map-set traditional-knowledge
        { knowledge-id: knowledge-id }
        (merge knowledge { view-count: (+ (get view-count knowledge) u1) })
      )
      
      ;; Update treasury
      (var-set knowledge-vault-treasury (+ (var-get knowledge-vault-treasury) access-fee))
      (ok true)
    )
  )
)

;; Cultural Collections
(define-public (create-cultural-collection (collection-name (string-ascii 80))
                                         (description (string-ascii 300))
                                         (cultural-group (string-ascii 50))
                                         (knowledge-items (list 50 uint))
                                         (is-public bool))
  (let (
    (collection-id (var-get next-collection-id))
    (curator tx-sender)
    (current-block stacks-block-height)
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: curator }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (>= (get reputation-score keeper-info) u50) ERR-INSUFFICIENT-REPUTATION)
    (asserts! (> (len collection-name) u0) ERR-INVALID-INPUT)
    
    ;; Create collection
    (map-set cultural-collections
      { collection-id: collection-id }
      {
        collection-name: collection-name,
        description: description,
        curator: curator,
        cultural-group: cultural-group,
        knowledge-items: knowledge-items,
        is-public: is-public,
        created-at: current-block,
        last-updated: current-block
      }
    )
    
    (var-set next-collection-id (+ collection-id u1))
    (ok collection-id)
  )
)

;; Helper Functions
(define-private (determine-validation-status (knowledge-id uint))
  (let (
    (knowledge (unwrap-panic (map-get? traditional-knowledge { knowledge-id: knowledge-id })))
    (validation-count (get validation-count knowledge))
    (elder-validation-count (get elder-validations knowledge))
  )
    (if (or (>= validation-count REQUIRED-VALIDATIONS) (>= elder-validation-count u2))
      "validated"
      "pending"
    )
  )
)

(define-private (determine-access-fee (access-level (string-ascii 20)) (keeper-info (optional { total-contributions: uint, validated-contributions: uint, reputation-score: uint, specializations: (list 5 (string-ascii 30)), is-elder: bool, is-validator: bool, keeper-since: uint, cultural-background: (string-ascii 50), location: (string-ascii 50), is-active: bool })))
  (if (is-eq access-level "public")
    u0
    (if (is-eq access-level "restricted")
      (match keeper-info
        some-keeper (if (or (get is-elder some-keeper) (> (get reputation-score some-keeper) u100))
                      KNOWLEDGE-ACCESS-FEE
                      PREMIUM-KNOWLEDGE-FEE)
        PREMIUM-KNOWLEDGE-FEE
      )
      PREMIUM-KNOWLEDGE-FEE ;; Sacred knowledge
    )
  )
)

;; Knowledge Search and Retrieval Functions
(define-public (add-translation (knowledge-id uint) 
                              (language (string-ascii 20))
                              (translated-title (string-ascii 100))
                              (translated-description (string-ascii 500))
                              (content-hash (string-ascii 64)))
  (let (
    (translator tx-sender)
    (current-block stacks-block-height)
    (knowledge (unwrap! (map-get? traditional-knowledge { knowledge-id: knowledge-id }) ERR-NOT-FOUND))
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: translator }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get validation-status knowledge) "validated") ERR-PENDING-VALIDATION)
    (asserts! (> (len translated-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len translated-description) u0) ERR-INVALID-INPUT)
    
    ;; Check if translation already exists for this language
    (asserts! (is-none (map-get? knowledge-translations { knowledge-id: knowledge-id, language: language })) ERR-ALREADY-EXISTS)
    
    ;; Add translation
    (map-set knowledge-translations
      { knowledge-id: knowledge-id, language: language }
      {
        translated-title: translated-title,
        translated-description: translated-description,
        content-hash: content-hash,
        translator: translator,
        translation-quality: u3, ;; Default quality rating
        translated-at: current-block,
        is-verified: false
      }
    )
    
    ;; Update translator reputation
    (map-set knowledge-keepers
      { keeper: translator }
      (merge keeper-info {
        reputation-score: (+ (get reputation-score keeper-info) u3)
      })
    )
    
    ;; Reward translator with lib tokens (would need proper interface)
    ;; (try! (ft-mint? knowledge-token u15 translator))
    (ok true)
  )
)

(define-public (update-knowledge-version (knowledge-id uint)
                                       (new-content-hash (string-ascii 64))
                                       (changes-made (string-ascii 200))
                                       (update-reason (string-ascii 100)))
  (let (
    (updater tx-sender)
    (current-block stacks-block-height)
    (knowledge (unwrap! (map-get? traditional-knowledge { knowledge-id: knowledge-id }) ERR-NOT-FOUND))
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: updater }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq updater (get contributor knowledge)) (get is-elder keeper-info)) ERR-UNAUTHORIZED)
    (asserts! (> (len changes-made) u0) ERR-INVALID-INPUT)
    
    ;; Find next version number
    (let (
      (version-counter u1)
    )
      ;; Create new version record
      (map-set knowledge-versions
        { knowledge-id: knowledge-id, version: (+ version-counter u1) }
        {
          content-hash: new-content-hash,
          changes-made: changes-made,
          updated-by: updater,
          update-reason: update-reason,
          updated-at: current-block,
          is-active: true
        }
      )
      
      ;; Update main knowledge record
      (map-set traditional-knowledge
        { knowledge-id: knowledge-id }
        (merge knowledge {
          content-hash: new-content-hash,
          last-updated: current-block,
          validation-status: "pending" ;; Reset validation for updated content
        })
      )
      
      (ok true)
    )
  )
)

(define-public (verify-translation (knowledge-id uint) (language (string-ascii 20)) (quality-rating uint))
  (let (
    (verifier tx-sender)
    (keeper-info (unwrap! (map-get? knowledge-keepers { keeper: verifier }) ERR-NOT-FOUND))
    (translation (unwrap! (map-get? knowledge-translations { knowledge-id: knowledge-id, language: language }) ERR-NOT-FOUND))
  )
    (asserts! (get is-active keeper-info) ERR-UNAUTHORIZED)
    (asserts! (or (get is-elder keeper-info) (get is-validator keeper-info)) ERR-INVALID-VALIDATOR)
    (asserts! (and (>= quality-rating u1) (<= quality-rating u5)) ERR-INVALID-INPUT)
    
    ;; Update translation verification
    (map-set knowledge-translations
      { knowledge-id: knowledge-id, language: language }
      (merge translation {
        translation-quality: quality-rating,
        is-verified: true
      })
    )
    
    ;; Reward verifier with lib tokens (would need proper interface)
    ;; (try! (ft-mint? knowledge-token u8 verifier))
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-knowledge-keeper-profile (keeper principal))
  (map-get? knowledge-keepers { keeper: keeper })
)

(define-read-only (get-traditional-knowledge (knowledge-id uint))
  (map-get? traditional-knowledge { knowledge-id: knowledge-id })
)

(define-read-only (get-knowledge-validation (knowledge-id uint) (validator principal))
  (map-get? knowledge-validations { knowledge-id: knowledge-id, validator: validator })
)

(define-read-only (get-cultural-collection (collection-id uint))
  (map-get? cultural-collections { collection-id: collection-id })
)

(define-read-only (get-elder-council-member (elder principal))
  (map-get? elder-council { elder: elder })
)

(define-read-only (get-knowledge-access-record (knowledge-id uint) (accessor principal))
  (map-get? knowledge-access-records { knowledge-id: knowledge-id, accessor: accessor })
)

(define-read-only (get-knowledge-translation (knowledge-id uint) (language (string-ascii 20)))
  (map-get? knowledge-translations { knowledge-id: knowledge-id, language: language })
)

(define-read-only (get-knowledge-version (knowledge-id uint) (version uint))
  (map-get? knowledge-versions { knowledge-id: knowledge-id, version: version })
)

(define-read-only (search-knowledge-by-category (category (string-ascii 30)))
  ;; This is a simplified search - in a real implementation, you'd iterate through knowledge items
  ;; For now, we return a boolean indicating if the category exists
  (or (is-eq category CATEGORY-AGRICULTURE)
      (is-eq category CATEGORY-MEDICINE)
      (is-eq category CATEGORY-CRAFTS)
      (is-eq category CATEGORY-STORIES)
      (is-eq category CATEGORY-CEREMONIES)
      (is-eq category CATEGORY-COOKING)
      (is-eq category CATEGORY-ENVIRONMENTAL)
      (is-eq category CATEGORY-SOCIAL)
  )
)

(define-read-only (search-knowledge-by-cultural-origin (cultural-origin (string-ascii 50)))
  ;; Returns true if the cultural origin search term is valid (non-empty)
  (> (len cultural-origin) u0)
)

(define-read-only (get-knowledge-by-contributor (contributor principal))
  ;; In a full implementation, this would return a list of knowledge IDs contributed by the user
  ;; For now, we check if the contributor is a registered keeper
  (is-some (map-get? knowledge-keepers { keeper: contributor }))
)

(define-read-only (get-endangered-knowledge-count)
  ;; This would typically iterate through all knowledge items and count endangered ones
  ;; For now, return a placeholder - in practice you'd maintain a counter
  u0
)

(define-read-only (get-knowledge-stats-by-category (category (string-ascii 30)))
  ;; Returns basic stats for a category - in practice this would aggregate real data
  {
    category: category,
    total-items: u0, ;; Would be calculated from actual data
    validated-items: u0,
    pending-validation: u0,
    average-rating: u0
  }
)

(define-read-only (get-cultural-diversity-stats)
  {
    total-cultural-groups: u0, ;; Would be calculated from actual data
    total-languages: u0,
    total-geographic-regions: u0,
    most-active-region: "unknown"
  }
)

(define-read-only (get-preservation-priority-stats)
  {
    critical-knowledge: u0, ;; Priority 5
    high-priority: u0,      ;; Priority 4
    medium-priority: u0,    ;; Priority 3
    low-priority: u0,       ;; Priority 1-2
    endangered-knowledge: u0
  }
)

(define-read-only (get-validation-stats)
  {
    pending-validations: u0,
    validated-knowledge: u0,
    disputed-knowledge: u0,
    elder-validated: u0,
    community-validated: u0
  }
)

(define-read-only (get-vault-stats)
  {
    total-knowledge-keepers: (var-get total-knowledge-keepers),
    total-knowledge-items: (var-get total-knowledge-items),
    total-validations: (var-get total-validations),
    total-elder-council-members: (var-get total-elder-council-members),
    knowledge-vault-treasury: (var-get knowledge-vault-treasury),
    next-knowledge-id: (var-get next-knowledge-id)
  }
)
