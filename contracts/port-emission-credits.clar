;; PortFi - Blockchain Port Emission Credits System
;; Rewards clean transport methods at ports with carbon emission credits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-transport-not-found (err u102))
(define-constant err-transport-already-exists (err u103))
(define-constant err-insufficient-credits (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-invalid-transport-type (err u106))
(define-constant err-transfer-failed (err u107))
(define-constant err-activity-not-found (err u108))
(define-constant err-already-verified (err u109))
(define-constant err-invalid-recipient (err u110))

;; Emission reduction rates (percentage basis points: 9000 = 90%)
(define-constant emission-rate-electric u9000)
(define-constant emission-rate-hybrid u6000)
(define-constant emission-rate-lng u4000)
(define-constant emission-rate-conventional u0)

;; Credit calculation multiplier
(define-constant credit-multiplier u100)

;; Data Variables
(define-data-var port-authority principal contract-owner)
(define-data-var total-transports uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var total-emissions-saved uint u0)
(define-data-var activity-counter uint u0)

;; Data Maps

;; Transport vessel registry
(define-map transports
  { transport-id: (string-ascii 64) }
  {
    owner: principal,
    transport-type: (string-ascii 20),
    baseline-emission: uint,
    total-trips: uint,
    total-credits-earned: uint,
    registration-height: uint,
    active: bool
  }
)

;; Credit balances
(define-map credit-balances
  { holder: principal }
  { balance: uint }
)

;; Transport activity log
(define-map activity-log
  { activity-id: uint }
  {
    transport-id: (string-ascii 64),
    operator: principal,
    distance: uint,
    emission-saved: uint,
    credits-issued: uint,
    timestamp: uint,
    verified: bool
  }
)

;; Transport ownership tracking
(define-map transport-owners
  { owner: principal, index: uint }
  { transport-id: (string-ascii 64) }
)

(define-map owner-transport-count
  { owner: principal }
  { count: uint }
)

;; Activity index by transport
(define-map transport-activity-count
  { transport-id: (string-ascii 64) }
  { count: uint }
)

;; Read-only functions

;; Get transport details
(define-read-only (get-transport (transport-id (string-ascii 64)))
  (map-get? transports { transport-id: transport-id })
)

;; Get credit balance
(define-read-only (get-credit-balance (holder principal))
  (default-to 
    { balance: u0 }
    (map-get? credit-balances { holder: holder })
  )
)

;; Get activity details
(define-read-only (get-activity (activity-id uint))
  (map-get? activity-log { activity-id: activity-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-transports: (var-get total-transports),
    total-credits-issued: (var-get total-credits-issued),
    total-emissions-saved: (var-get total-emissions-saved),
    total-activities: (var-get activity-counter)
  })
)

;; Get port authority
(define-read-only (get-port-authority)
  (ok (var-get port-authority))
)

;; Get emission rate by transport type
(define-read-only (get-emission-rate (transport-type (string-ascii 20)))
  (if (is-eq transport-type "electric")
    (ok emission-rate-electric)
    (if (is-eq transport-type "hybrid")
      (ok emission-rate-hybrid)
      (if (is-eq transport-type "lng")
        (ok emission-rate-lng)
        (if (is-eq transport-type "conventional")
          (ok emission-rate-conventional)
          err-invalid-transport-type
        )
      )
    )
  )
)

;; Calculate credits for a trip
(define-read-only (calculate-trip-credits (transport-type (string-ascii 20)) (baseline-emission uint) (distance uint))
  (let
    (
      (rate-result (get-emission-rate transport-type))
    )
    (match rate-result
      rate (ok (/ (* (* baseline-emission distance) rate) (* u10000 credit-multiplier)))
      error (err error)
    )
  )
)

;; Check if transport exists
(define-read-only (transport-exists (transport-id (string-ascii 64)))
  (is-some (map-get? transports { transport-id: transport-id }))
)

;; Get transport count for owner
(define-read-only (get-owner-transport-count (owner principal))
  (default-to
    { count: u0 }
    (map-get? owner-transport-count { owner: owner })
  )
)

;; Get transport activity count
(define-read-only (get-transport-activity-count (transport-id (string-ascii 64)))
  (default-to
    { count: u0 }
    (map-get? transport-activity-count { transport-id: transport-id })
  )
)

;; Private functions

;; Validate transport type
(define-private (is-valid-transport-type (transport-type (string-ascii 20)))
  (or
    (is-eq transport-type "electric")
    (or
      (is-eq transport-type "hybrid")
      (or
        (is-eq transport-type "lng")
        (is-eq transport-type "conventional")
      )
    )
  )
)

;; Check if caller is port authority
(define-private (is-port-authority)
  (is-eq tx-sender (var-get port-authority))
)

;; Add credits to holder
(define-private (add-credits (holder principal) (amount uint))
  (let
    (
      (current-balance (get balance (get-credit-balance holder)))
      (new-balance (+ current-balance amount))
    )
    (map-set credit-balances
      { holder: holder }
      { balance: new-balance }
    )
    (ok new-balance)
  )
)

;; Subtract credits from holder
(define-private (subtract-credits (holder principal) (amount uint))
  (let
    (
      (current-balance (get balance (get-credit-balance holder)))
    )
    (if (>= current-balance amount)
      (begin
        (map-set credit-balances
          { holder: holder }
          { balance: (- current-balance amount) }
        )
        (ok (- current-balance amount))
      )
      err-insufficient-credits
    )
  )
)

;; Public functions

;; Register a new transport vessel
(define-public (register-transport (transport-id (string-ascii 64)) (transport-type (string-ascii 20)) (baseline-emission uint))
  (begin
    (asserts! (not (transport-exists transport-id)) err-transport-already-exists)
    (asserts! (is-valid-transport-type transport-type) err-invalid-transport-type)
    (asserts! (> baseline-emission u0) err-invalid-amount)
    
    (map-set transports
      { transport-id: transport-id }
      {
        owner: tx-sender,
        transport-type: transport-type,
        baseline-emission: baseline-emission,
        total-trips: u0,
        total-credits-earned: u0,
        registration-height: stacks-block-height,
        active: true
      }
    )
    
    (let
      (
        (owner-count (get count (get-owner-transport-count tx-sender)))
      )
      (map-set transport-owners
        { owner: tx-sender, index: owner-count }
        { transport-id: transport-id }
      )
      (map-set owner-transport-count
        { owner: tx-sender }
        { count: (+ owner-count u1) }
      )
    )
    
    (var-set total-transports (+ (var-get total-transports) u1))
    (ok true)
  )
)

;; Update transport status
(define-public (update-transport-status (transport-id (string-ascii 64)) (active bool))
  (let
    (
      (transport (unwrap! (get-transport transport-id) err-transport-not-found))
    )
    (asserts! (is-eq tx-sender (get owner transport)) err-not-authorized)
    
    (map-set transports
      { transport-id: transport-id }
      (merge transport { active: active })
    )
    (ok true)
  )
)

;; Record transport activity and issue credits
(define-public (record-activity (transport-id (string-ascii 64)) (distance uint))
  (let
    (
      (transport (unwrap! (get-transport transport-id) err-transport-not-found))
      (activity-id (var-get activity-counter))
      (baseline (get baseline-emission transport))
      (transport-type (get transport-type transport))
      (emission-saved (/ (* baseline distance (unwrap! (get-emission-rate transport-type) err-invalid-transport-type)) u10000))
      (credits (unwrap! (calculate-trip-credits transport-type baseline distance) err-invalid-amount))
    )
    (asserts! (get active transport) err-not-authorized)
    (asserts! (is-eq tx-sender (get owner transport)) err-not-authorized)
    (asserts! (> distance u0) err-invalid-amount)
    
    ;; Record activity
    (map-set activity-log
      { activity-id: activity-id }
      {
        transport-id: transport-id,
        operator: tx-sender,
        distance: distance,
        emission-saved: emission-saved,
        credits-issued: credits,
        timestamp: stacks-block-height,
        verified: false
      }
    )
    
    ;; Update transport stats
    (map-set transports
      { transport-id: transport-id }
      (merge transport {
        total-trips: (+ (get total-trips transport) u1),
        total-credits-earned: (+ (get total-credits-earned transport) credits)
      })
    )
    
    ;; Update transport activity count
    (let
      (
        (activity-count (get count (get-transport-activity-count transport-id)))
      )
      (map-set transport-activity-count
        { transport-id: transport-id }
        { count: (+ activity-count u1) }
      )
    )
    
    ;; Issue credits
    (unwrap! (add-credits tx-sender credits) err-transfer-failed)
    
    ;; Update global stats
    (var-set activity-counter (+ activity-id u1))
    (var-set total-credits-issued (+ (var-get total-credits-issued) credits))
    (var-set total-emissions-saved (+ (var-get total-emissions-saved) emission-saved))
    
    (ok { activity-id: activity-id, credits-issued: credits, emission-saved: emission-saved })
  )
)

;; Verify activity (port authority only)
(define-public (verify-activity (activity-id uint))
  (let
    (
      (activity (unwrap! (get-activity activity-id) err-activity-not-found))
    )
    (asserts! (is-port-authority) err-not-authorized)
    (asserts! (not (get verified activity)) err-already-verified)
    
    (map-set activity-log
      { activity-id: activity-id }
      (merge activity { verified: true })
    )
    (ok true)
  )
)

;; Transfer credits between addresses
(define-public (transfer-credits (recipient principal) (amount uint))
  (begin
    (asserts! (not (is-eq tx-sender recipient)) err-invalid-recipient)
    (asserts! (> amount u0) err-invalid-amount)
    
    (unwrap! (subtract-credits tx-sender amount) err-insufficient-credits)
    (unwrap! (add-credits recipient amount) err-transfer-failed)
    
    (ok true)
  )
)

;; Redeem credits (burn)
(define-public (redeem-credits (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (unwrap! (subtract-credits tx-sender amount) err-insufficient-credits)
    (ok true)
  )
)

;; Set port authority (contract owner only)
(define-public (set-port-authority (new-authority principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set port-authority new-authority)
    (ok true)
  )
)

;; Batch verify activities (port authority only)
(define-public (batch-verify-activities (activity-ids (list 10 uint)))
  (begin
    (asserts! (is-port-authority) err-not-authorized)
    (ok (map verify-activity-internal activity-ids))
  )
)

;; Internal verify function for batch operations
(define-private (verify-activity-internal (activity-id uint))
  (match (get-activity activity-id)
    activity 
      (if (get verified activity)
        false
        (begin
          (map-set activity-log
            { activity-id: activity-id }
            (merge activity { verified: true })
          )
          true
        )
      )
    false
  )
)

