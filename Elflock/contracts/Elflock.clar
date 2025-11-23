;; Elflock - Community-based Health Insurance Pool
;; A decentralized health insurance protocol with transparent claims processing
;; and community governance on the Stacks blockchain

;; ==============================================================================
;; Constants and Error Codes
;; ==============================================================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-CLAIM-NOT-FOUND (err u105))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u106))
(define-constant ERR-VOTING-ENDED (err u107))
(define-constant ERR-VOTING-NOT-ENDED (err u108))
(define-constant ERR-ALREADY-VOTED (err u109))
(define-constant ERR-INVALID-TIER (err u110))
(define-constant ERR-COOLING-PERIOD (err u111))
(define-constant ERR-PREMIUM-NOT-DUE (err u112))
(define-constant ERR-PREMIUM-OVERDUE (err u113))
(define-constant ERR-COVERAGE-EXPIRED (err u114))
(define-constant ERR-CLAIM-LIMIT-EXCEEDED (err u115))
(define-constant ERR-INVALID-VALIDATOR (err u116))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Membership tiers with different coverage levels
(define-constant TIER-BASIC u1)
(define-constant TIER-STANDARD u2)
(define-constant TIER-PREMIUM u3)

;; Premium amounts per tier (in microSTX)
(define-constant PREMIUM-BASIC u1000000) ;; 1 STX per month
(define-constant PREMIUM-STANDARD u2000000) ;; 2 STX per month
(define-constant PREMIUM-PREMIUM u5000000) ;; 5 STX per month

;; Coverage limits per tier
(define-constant COVERAGE-BASIC u50000000) ;; 50 STX max claim
(define-constant COVERAGE-STANDARD u100000000) ;; 100 STX max claim
(define-constant COVERAGE-PREMIUM u250000000) ;; 250 STX max claim

;; Time constants (in blocks, ~10 min per block)
(define-constant BLOCKS-PER-MONTH u4320) ;; ~30 days
(define-constant COOLING-PERIOD u144) ;; ~1 day
(define-constant VOTING-PERIOD u1008) ;; ~7 days
(define-constant GRACE-PERIOD u288) ;; ~2 days

;; Voting thresholds
(define-constant APPROVAL-THRESHOLD u60) ;; 60% approval needed
(define-constant QUORUM-THRESHOLD u30) ;; 30% participation needed

;; ==============================================================================
;; Data Variables
;; ==============================================================================

(define-data-var pool-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var claim-nonce uint u0)
(define-data-var validator-nonce uint u0)

;; ==============================================================================
;; Data Maps
;; ==============================================================================

;; Member information
(define-map members
    principal
    {
        tier: uint,
        joined-at: uint,
        last-premium-paid: uint,
        total-contributed: uint,
        total-claimed: uint,
        claims-count: uint,
        is-active: bool
    }
)

;; Claims registry
(define-map claims
    uint ;; claim-id
    {
        claimant: principal,
        amount: uint,
        reason: (string-ascii 256),
        evidence-hash: (buff 32),
        submitted-at: uint,
        voting-ends-at: uint,
        status: (string-ascii 20), ;; "pending", "approved", "rejected", "paid"
        votes-for: uint,
        votes-against: uint,
        total-voters: uint
    }
)

;; Track individual votes on claims
(define-map claim-votes
    {claim-id: uint, voter: principal}
    bool ;; true = approve, false = reject
)

;; Approved validators (can verify medical documents)
(define-map validators
    principal
    {
        approved-at: uint,
        verifications-count: uint,
        is-active: bool
    }
)

;; Validator verifications for claims
(define-map claim-verifications
    {claim-id: uint, validator: principal}
    {
        verified-at: uint,
        is-valid: bool,
        notes: (string-ascii 256)
    }
)

;; ==============================================================================
;; Private Helper Functions
;; ==============================================================================

(define-private (get-premium-amount (tier uint))
    (if (is-eq tier TIER-BASIC)
        PREMIUM-BASIC
        (if (is-eq tier TIER-STANDARD)
            PREMIUM-STANDARD
            PREMIUM-PREMIUM
        )
    )
)

(define-private (get-coverage-limit (tier uint))
    (if (is-eq tier TIER-BASIC)
        COVERAGE-BASIC
        (if (is-eq tier TIER-STANDARD)
            COVERAGE-STANDARD
            COVERAGE-PREMIUM
        )
    )
)

(define-private (is-member-active (member principal))
    (match (map-get? members member)
        member-data (and 
            (get is-active member-data)
            (< (- stacks-block-height (get last-premium-paid member-data)) 
               (+ BLOCKS-PER-MONTH GRACE-PERIOD))
        )
        false
    )
)

(define-private (calculate-voting-power (member principal))
    ;; Voting power based on contribution history and tenure
    (match (map-get? members member)
        member-data (let
            (
                (tenure (- stacks-block-height (get joined-at member-data)))
                (contribution (get total-contributed member-data))
            )
            (+ (/ tenure u100) (/ contribution u1000000)) ;; Simple weighted voting
        )
        u0
    )
)

;; ==============================================================================
;; Read-Only Functions
;; ==============================================================================

(define-read-only (get-pool-balance)
    (var-get pool-balance)
)

(define-read-only (get-total-members)
    (var-get total-members)
)

(define-read-only (get-member-info (member principal))
    (map-get? members member)
)

(define-read-only (get-claim-info (claim-id uint))
    (map-get? claims claim-id)
)

(define-read-only (is-validator (validator principal))
    (match (map-get? validators validator)
        validator-data (get is-active validator-data)
        false
    )
)

(define-read-only (get-claim-verification (claim-id uint) (validator principal))
    (map-get? claim-verifications {claim-id: claim-id, validator: validator})
)

(define-read-only (has-voted (claim-id uint) (voter principal))
    (is-some (map-get? claim-votes {claim-id: claim-id, voter: voter}))
)

(define-read-only (get-premium-due (member principal))
    (match (map-get? members member)
        member-data (let
            (
                (blocks-since-payment (- stacks-block-height (get last-premium-paid member-data)))
                (tier (get tier member-data))
            )
            (if (>= blocks-since-payment BLOCKS-PER-MONTH)
                (some (get-premium-amount tier))
                none
            )
        )
        none
    )
)

(define-read-only (is-coverage-active (member principal))
    (is-member-active member)
)

;; ==============================================================================
;; Membership Management
;; ==============================================================================

(define-public (join-pool (tier uint))
    (let
        (
            (premium (get-premium-amount tier))
        )
        ;; Validate tier
        (asserts! (or (is-eq tier TIER-BASIC) 
                     (or (is-eq tier TIER-STANDARD) 
                         (is-eq tier TIER-PREMIUM)))
                 ERR-INVALID-TIER)
        
        ;; Check not already a member
        (asserts! (is-none (map-get? members tx-sender)) ERR-ALREADY-MEMBER)
        
        ;; Transfer premium to pool
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        ;; Register member
        (map-set members tx-sender {
            tier: tier,
            joined-at: stacks-block-height,
            last-premium-paid: stacks-block-height,
            total-contributed: premium,
            total-claimed: u0,
            claims-count: u0,
            is-active: true
        })
        
        ;; Update pool balance and member count
        (var-set pool-balance (+ (var-get pool-balance) premium))
        (var-set total-members (+ (var-get total-members) u1))
        
        (ok true)
    )
)

(define-public (pay-premium)
    (let
        (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
            (premium (get-premium-amount (get tier member-data)))
            (blocks-since-payment (- stacks-block-height (get last-premium-paid member-data)))
        )
        ;; Check premium is due
        (asserts! (>= blocks-since-payment BLOCKS-PER-MONTH) ERR-PREMIUM-NOT-DUE)
        
        ;; Transfer premium
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
        
        ;; Update member data
        (map-set members tx-sender (merge member-data {
            last-premium-paid: stacks-block-height,
            total-contributed: (+ (get total-contributed member-data) premium),
            is-active: true
        }))
        
        ;; Update pool balance
        (var-set pool-balance (+ (var-get pool-balance) premium))
        
        (ok true)
    )
)

(define-public (upgrade-tier (new-tier uint))
    (let
        (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
            (current-tier (get tier member-data))
            (upgrade-cost (- (get-premium-amount new-tier) 
                            (get-premium-amount current-tier)))
        )
        ;; Validate upgrade
        (asserts! (> new-tier current-tier) ERR-INVALID-TIER)
        (asserts! (is-member-active tx-sender) ERR-COVERAGE-EXPIRED)
        
        ;; Pay upgrade cost
        (try! (stx-transfer? upgrade-cost tx-sender (as-contract tx-sender)))
        
        ;; Update tier
        (map-set members tx-sender (merge member-data {
            tier: new-tier,
            total-contributed: (+ (get total-contributed member-data) upgrade-cost)
        }))
        
        (var-set pool-balance (+ (var-get pool-balance) upgrade-cost))
        
        (ok true)
    )
)

;; ==============================================================================
;; Claims Processing
;; ==============================================================================

(define-public (submit-claim (amount uint) (reason (string-ascii 256)) (evidence-hash (buff 32)))
    (let
        (
            (member-data (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
            (claim-id (var-get claim-nonce))
            (coverage-limit (get-coverage-limit (get tier member-data)))
        )
        ;; Validate member is active
        (asserts! (is-member-active tx-sender) ERR-COVERAGE-EXPIRED)
        
        ;; Check cooling period (can't claim immediately after joining)
        (asserts! (>= (- stacks-block-height (get joined-at member-data)) COOLING-PERIOD) 
                 ERR-COOLING-PERIOD)
        
        ;; Validate claim amount
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount coverage-limit) ERR-CLAIM-LIMIT-EXCEEDED)
        
        ;; Create claim
        (map-set claims claim-id {
            claimant: tx-sender,
            amount: amount,
            reason: reason,
            evidence-hash: evidence-hash,
            submitted-at: stacks-block-height,
            voting-ends-at: (+ stacks-block-height VOTING-PERIOD),
            status: "pending",
            votes-for: u0,
            votes-against: u0,
            total-voters: u0
        })
        
        ;; Update claim count
        (map-set members tx-sender (merge member-data {
            claims-count: (+ (get claims-count member-data) u1)
        }))
        
        (var-set claim-nonce (+ claim-id u1))
        
        (ok claim-id)
    )
)

(define-public (vote-on-claim (claim-id uint) (approve bool))
    (let
        (
            (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
            (voting-power (calculate-voting-power tx-sender))
        )
        ;; Validate voter is active member
        (asserts! (is-member-active tx-sender) ERR-NOT-MEMBER)
        
        ;; Check voting period
        (asserts! (< stacks-block-height (get voting-ends-at claim-data)) ERR-VOTING-ENDED)
        
        ;; Check claim is pending
        (asserts! (is-eq (get status claim-data) "pending") ERR-CLAIM-ALREADY-PROCESSED)
        
        ;; Check hasn't already voted
        (asserts! (is-none (map-get? claim-votes {claim-id: claim-id, voter: tx-sender})) 
                 ERR-ALREADY-VOTED)
        
        ;; Record vote
        (map-set claim-votes {claim-id: claim-id, voter: tx-sender} approve)
        
        ;; Update claim vote counts
        (map-set claims claim-id (merge claim-data {
            votes-for: (if approve 
                          (+ (get votes-for claim-data) voting-power) 
                          (get votes-for claim-data)),
            votes-against: (if approve 
                              (get votes-against claim-data) 
                              (+ (get votes-against claim-data) voting-power)),
            total-voters: (+ (get total-voters claim-data) u1)
        }))
        
        (ok true)
    )
)

(define-public (finalize-claim (claim-id uint))
    (let
        (
            (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
            (member-data (unwrap! (map-get? members (get claimant claim-data)) ERR-NOT-MEMBER))
            (total-votes (+ (get votes-for claim-data) (get votes-against claim-data)))
            (approval-rate (if (> total-votes u0)
                             (/ (* (get votes-for claim-data) u100) total-votes)
                             u0))
            (participation-rate (if (> (var-get total-members) u0)
                                  (/ (* (get total-voters claim-data) u100) (var-get total-members))
                                  u0))
        )
        ;; Check voting has ended
        (asserts! (>= stacks-block-height (get voting-ends-at claim-data)) ERR-VOTING-NOT-ENDED)
        
        ;; Check claim is pending
        (asserts! (is-eq (get status claim-data) "pending") ERR-CLAIM-ALREADY-PROCESSED)
        
        ;; Check quorum
        (if (and (>= approval-rate APPROVAL-THRESHOLD) 
                 (>= participation-rate QUORUM-THRESHOLD))
            ;; Approve and pay claim
            (begin
                (asserts! (>= (var-get pool-balance) (get amount claim-data)) 
                         ERR-INSUFFICIENT-BALANCE)
                
                ;; Transfer funds to claimant
                (try! (as-contract (stx-transfer? (get amount claim-data) 
                                                   tx-sender 
                                                   (get claimant claim-data))))
                
                ;; Update claim status
                (map-set claims claim-id (merge claim-data {status: "approved"}))
                
                ;; Update member data
                (map-set members (get claimant claim-data) (merge member-data {
                    total-claimed: (+ (get total-claimed member-data) (get amount claim-data))
                }))
                
                ;; Update pool balance
                (var-set pool-balance (- (var-get pool-balance) (get amount claim-data)))
                
                (ok "approved")
            )
            ;; Reject claim
            (begin
                (map-set claims claim-id (merge claim-data {status: "rejected"}))
                (ok "rejected")
            )
        )
    )
)

;; ==============================================================================
;; Validator Functions
;; ==============================================================================

(define-public (add-validator (validator principal))
    (begin
        ;; Only contract owner can add validators
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        
        (map-set validators validator {
            approved-at: stacks-block-height,
            verifications-count: u0,
            is-active: true
        })
        
        (ok true)
    )
)

(define-public (verify-claim (claim-id uint) (is-valid bool) (notes (string-ascii 256)))
    (let
        (
            (claim-data (unwrap! (map-get? claims claim-id) ERR-CLAIM-NOT-FOUND))
            (validator-data (unwrap! (map-get? validators tx-sender) ERR-INVALID-VALIDATOR))
        )
        ;; Check validator is active
        (asserts! (get is-active validator-data) ERR-NOT-AUTHORIZED)
        
        ;; Record verification
        (map-set claim-verifications 
            {claim-id: claim-id, validator: tx-sender}
            {
                verified-at: stacks-block-height,
                is-valid: is-valid,
                notes: notes
            }
        )
        
        ;; Update validator stats
        (map-set validators tx-sender (merge validator-data {
            verifications-count: (+ (get verifications-count validator-data) u1)
        }))
        
        (ok true)
    )
)

;; ==============================================================================
;; Administrative Functions
;; ==============================================================================

(define-public (emergency-withdraw (amount uint) (recipient principal))
    (begin
        ;; Only contract owner in emergency
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= amount (var-get pool-balance)) ERR-INSUFFICIENT-BALANCE)
        
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set pool-balance (- (var-get pool-balance) amount))
        
        (ok true)
    )
)

;; ==============================================================================
;; Contract Initialization
;; ==============================================================================

;; Initialize the contract
(begin
    (var-set pool-balance u0)
    (var-set total-members u0)
    (var-set claim-nonce u0)
)