;; StoreFi - Blockchain Warehouse Leasing Platform
;; A decentralized system for tokenizing and leasing warehouse storage space

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-warehouse-inactive (err u105))
(define-constant err-warehouse-occupied (err u106))
(define-constant err-insufficient-payment (err u107))
(define-constant err-lease-active (err u108))
(define-constant err-lease-expired (err u109))
(define-constant err-invalid-duration (err u110))
(define-constant err-no-earnings (err u111))
(define-constant err-transfer-failed (err u112))

;; Minimum lease duration in blocks (approximately 1 day)
(define-constant min-lease-blocks u144)
;; Maximum lease duration in blocks (approximately 1 year)
(define-constant max-lease-blocks u52560)

;; Data Variables
(define-data-var warehouse-counter uint u0)
(define-data-var lease-counter uint u0)

;; Warehouse Data Structure
(define-map warehouses
  { warehouse-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    location: (string-ascii 200),
    size-sqft: uint,
    capacity-units: uint,
    rate-per-block: uint,
    min-lease-duration: uint,
    max-lease-duration: uint,
    is-active: bool,
    created-at: uint,
    total-earnings: uint
  }
)

;; Lease Data Structure
(define-map leases
  { lease-id: uint }
  {
    warehouse-id: uint,
    renter: principal,
    start-block: uint,
    end-block: uint,
    duration-blocks: uint,
    rate-per-block: uint,
    total-amount: uint,
    deposit-paid: uint,
    is-active: bool,
    is-completed: bool,
    created-at: uint
  }
)

;; Active Lease Mapping (warehouse-id -> lease-id)
(define-map active-warehouse-leases
  { warehouse-id: uint }
  { lease-id: uint }
)

;; Owner Earnings Mapping
(define-map owner-earnings
  { owner: principal }
  { total-earnings: uint, withdrawn: uint }
)

;; Warehouse Owner Mapping for quick lookup
(define-map warehouse-owners
  { owner: principal, index: uint }
  { warehouse-id: uint }
)

;; Renter Lease History
(define-map renter-leases
  { renter: principal, index: uint }
  { lease-id: uint }
)

;; Data variables for tracking counts per user
(define-map owner-warehouse-count
  { owner: principal }
  { count: uint }
)

(define-map renter-lease-count
  { renter: principal }
  { count: uint }
)

;; Private Helper Functions

;; Calculate total deposit required for a lease
(define-private (calculate-lease-cost (rate-per-block uint) (duration-blocks uint))
  (* rate-per-block duration-blocks)
)

;; Validate lease duration
(define-private (is-valid-duration (duration uint) (min-duration uint) (max-duration uint))
  (and 
    (>= duration min-duration)
    (<= duration max-duration)
    (>= duration min-lease-blocks)
    (<= duration max-lease-blocks)
  )
)

;; Check if warehouse is available for lease
(define-private (is-warehouse-available (warehouse-id uint))
  (is-none (map-get? active-warehouse-leases { warehouse-id: warehouse-id }))
)

;; Update owner earnings
(define-private (credit-owner-earnings (owner principal) (amount uint))
  (let
    (
      (current-earnings (default-to { total-earnings: u0, withdrawn: u0 }
        (map-get? owner-earnings { owner: owner })))
    )
    (map-set owner-earnings
      { owner: owner }
      {
        total-earnings: (+ (get total-earnings current-earnings) amount),
        withdrawn: (get withdrawn current-earnings)
      }
    )
    (ok true)
  )
)

;; Public Functions

;; Register a new warehouse space
(define-public (register-warehouse
  (name (string-ascii 100))
  (location (string-ascii 200))
  (size-sqft uint)
  (capacity-units uint)
  (rate-per-block uint)
  (min-lease-duration uint)
  (max-lease-duration uint)
  )
  (let
    (
      (new-warehouse-id (+ (var-get warehouse-counter) u1))
      (owner-count (default-to { count: u0 } 
        (map-get? owner-warehouse-count { owner: tx-sender })))
    )
    ;; Validate inputs
    (asserts! (> size-sqft u0) err-invalid-input)
    (asserts! (> capacity-units u0) err-invalid-input)
    (asserts! (> rate-per-block u0) err-invalid-input)
    (asserts! (>= min-lease-duration min-lease-blocks) err-invalid-input)
    (asserts! (<= max-lease-duration max-lease-blocks) err-invalid-input)
    (asserts! (< min-lease-duration max-lease-duration) err-invalid-input)
    
    ;; Create warehouse entry
    (map-set warehouses
      { warehouse-id: new-warehouse-id }
      {
        owner: tx-sender,
        name: name,
        location: location,
        size-sqft: size-sqft,
        capacity-units: capacity-units,
        rate-per-block: rate-per-block,
        min-lease-duration: min-lease-duration,
        max-lease-duration: max-lease-duration,
        is-active: true,
        created-at: stacks-block-height,
        total-earnings: u0
      }
    )
    
    ;; Track warehouse for owner
    (map-set warehouse-owners
      { owner: tx-sender, index: (get count owner-count) }
      { warehouse-id: new-warehouse-id }
    )
    
    ;; Update counters
    (map-set owner-warehouse-count
      { owner: tx-sender }
      { count: (+ (get count owner-count) u1) }
    )
    
    (var-set warehouse-counter new-warehouse-id)
    (ok new-warehouse-id)
  )
)

;; Create a new lease for a warehouse
(define-public (create-lease (warehouse-id uint) (duration-blocks uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
      (new-lease-id (+ (var-get lease-counter) u1))
      (lease-cost (calculate-lease-cost (get rate-per-block warehouse) duration-blocks))
      (renter-count (default-to { count: u0 }
        (map-get? renter-lease-count { renter: tx-sender })))
    )
    ;; Validate warehouse is active and available
    (asserts! (get is-active warehouse) err-warehouse-inactive)
    (asserts! (is-warehouse-available warehouse-id) err-warehouse-occupied)
    
    ;; Validate duration
    (asserts! (is-valid-duration 
      duration-blocks 
      (get min-lease-duration warehouse)
      (get max-lease-duration warehouse)
    ) err-invalid-duration)
    
    ;; Validate renter is not the owner
    (asserts! (not (is-eq tx-sender (get owner warehouse))) err-unauthorized)
    
    ;; Transfer payment from renter to contract
    (unwrap! (stx-transfer? lease-cost tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Create lease entry
    (map-set leases
      { lease-id: new-lease-id }
      {
        warehouse-id: warehouse-id,
        renter: tx-sender,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        duration-blocks: duration-blocks,
        rate-per-block: (get rate-per-block warehouse),
        total-amount: lease-cost,
        deposit-paid: lease-cost,
        is-active: true,
        is-completed: false,
        created-at: stacks-block-height
      }
    )
    
    ;; Mark warehouse as occupied
    (map-set active-warehouse-leases
      { warehouse-id: warehouse-id }
      { lease-id: new-lease-id }
    )
    
    ;; Track lease for renter
    (map-set renter-leases
      { renter: tx-sender, index: (get count renter-count) }
      { lease-id: new-lease-id }
    )
    
    ;; Update counters
    (map-set renter-lease-count
      { renter: tx-sender }
      { count: (+ (get count renter-count) u1) }
    )
    
    (var-set lease-counter new-lease-id)
    
    ;; Credit earnings to warehouse owner
    (unwrap! (credit-owner-earnings (get owner warehouse) lease-cost) err-transfer-failed)
    
    (ok new-lease-id)
  )
)

;; Complete a lease (can be called by renter or owner after end-block)
(define-public (complete-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: (get warehouse-id lease) }) err-not-found))
    )
    ;; Validate lease is active and caller is authorized
    (asserts! (get is-active lease) err-lease-expired)
    (asserts! (or 
      (is-eq tx-sender (get renter lease))
      (is-eq tx-sender (get owner warehouse))
    ) err-unauthorized)
    
    ;; Validate lease period has ended
    (asserts! (>= stacks-block-height (get end-block lease)) err-lease-active)
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease { is-active: false, is-completed: true })
    )
    
    ;; Remove active lease mapping
    (map-delete active-warehouse-leases { warehouse-id: (get warehouse-id lease) })
    
    (ok true)
  )
)

;; Terminate lease early (by renter, with partial refund calculation)
(define-public (terminate-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: (get warehouse-id lease) }) err-not-found))
      (blocks-used (- stacks-block-height (get start-block lease)))
      (amount-owed (calculate-lease-cost (get rate-per-block lease) blocks-used))
      (refund-amount (- (get deposit-paid lease) amount-owed))
    )
    ;; Validate lease is active and caller is renter
    (asserts! (get is-active lease) err-lease-expired)
    (asserts! (is-eq tx-sender (get renter lease)) err-unauthorized)
    
    ;; Update lease status
    (map-set leases
      { lease-id: lease-id }
      (merge lease { is-active: false, is-completed: false })
    )
    
    ;; Remove active lease mapping
    (map-delete active-warehouse-leases { warehouse-id: (get warehouse-id lease) })
    
    ;; Process refund if applicable
    (if (> refund-amount u0)
      (begin
        (unwrap! (as-contract (stx-transfer? refund-amount tx-sender (get renter lease))) err-transfer-failed)
        (ok refund-amount)
      )
      (ok u0)
    )
  )
)

;; Renew an existing lease
(define-public (renew-lease (lease-id uint) (additional-duration uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-not-found))
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: (get warehouse-id lease) }) err-not-found))
      (renewal-cost (calculate-lease-cost (get rate-per-block lease) additional-duration))
      (new-end-block (+ (get end-block lease) additional-duration))
    )
    ;; Validate lease is active and caller is renter
    (asserts! (get is-active lease) err-lease-expired)
    (asserts! (is-eq tx-sender (get renter lease)) err-unauthorized)
    
    ;; Validate warehouse is still active
    (asserts! (get is-active warehouse) err-warehouse-inactive)
    
    ;; Transfer renewal payment
    (unwrap! (stx-transfer? renewal-cost tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Update lease
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        end-block: new-end-block,
        duration-blocks: (+ (get duration-blocks lease) additional-duration),
        total-amount: (+ (get total-amount lease) renewal-cost),
        deposit-paid: (+ (get deposit-paid lease) renewal-cost)
      })
    )
    
    ;; Credit earnings to warehouse owner
    (unwrap! (credit-owner-earnings (get owner warehouse) renewal-cost) err-transfer-failed)
    
    (ok new-end-block)
  )
)

;; Update warehouse status (activate/deactivate)
(define-public (update-warehouse-status (warehouse-id uint) (active bool))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    ;; Validate caller is warehouse owner
    (asserts! (is-eq tx-sender (get owner warehouse)) err-owner-only)
    
    ;; Cannot deactivate if warehouse has active lease
    (if (not active)
      (asserts! (is-warehouse-available warehouse-id) err-warehouse-occupied)
      true
    )
    
    ;; Update status
    (map-set warehouses
      { warehouse-id: warehouse-id }
      (merge warehouse { is-active: active })
    )
    
    (ok true)
  )
)

;; Update warehouse pricing
(define-public (update-warehouse-pricing (warehouse-id uint) (new-rate-per-block uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    ;; Validate caller is warehouse owner
    (asserts! (is-eq tx-sender (get owner warehouse)) err-owner-only)
    (asserts! (> new-rate-per-block u0) err-invalid-input)
    
    ;; Cannot change pricing while warehouse is leased
    (asserts! (is-warehouse-available warehouse-id) err-warehouse-occupied)
    
    ;; Update rate
    (map-set warehouses
      { warehouse-id: warehouse-id }
      (merge warehouse { rate-per-block: new-rate-per-block })
    )
    
    (ok true)
  )
)

;; Withdraw earnings for warehouse owner
(define-public (withdraw-earnings)
  (let
    (
      (earnings-data (unwrap! (map-get? owner-earnings { owner: tx-sender }) err-no-earnings))
      (available-earnings (- (get total-earnings earnings-data) (get withdrawn earnings-data)))
    )
    ;; Validate there are earnings to withdraw
    (asserts! (> available-earnings u0) err-no-earnings)
    
    ;; Transfer earnings to owner
    (unwrap! (as-contract (stx-transfer? available-earnings tx-sender tx-sender)) err-transfer-failed)
    
    ;; Update withdrawn amount
    (map-set owner-earnings
      { owner: tx-sender }
      {
        total-earnings: (get total-earnings earnings-data),
        withdrawn: (get total-earnings earnings-data)
      }
    )
    
    (ok available-earnings)
  )
)

;; Read-only Functions

;; Get warehouse details
(define-read-only (get-warehouse (warehouse-id uint))
  (map-get? warehouses { warehouse-id: warehouse-id })
)

;; Get lease details
(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

;; Get active lease for warehouse
(define-read-only (get-active-lease-for-warehouse (warehouse-id uint))
  (map-get? active-warehouse-leases { warehouse-id: warehouse-id })
)

;; Get owner earnings
(define-read-only (get-owner-earnings (owner principal))
  (map-get? owner-earnings { owner: owner })
)

;; Calculate deposit required for a lease
(define-read-only (calculate-deposit (warehouse-id uint) (duration-blocks uint))
  (let
    (
      (warehouse (unwrap! (map-get? warehouses { warehouse-id: warehouse-id }) err-not-found))
    )
    (ok (calculate-lease-cost (get rate-per-block warehouse) duration-blocks))
  )
)

;; Get warehouse availability
(define-read-only (is-warehouse-available-query (warehouse-id uint))
  (ok (is-warehouse-available warehouse-id))
)

;; Get total warehouse count
(define-read-only (get-warehouse-count)
  (ok (var-get warehouse-counter))
)

;; Get total lease count
(define-read-only (get-lease-count)
  (ok (var-get lease-counter))
)

;; Get owner's warehouse by index
(define-read-only (get-owner-warehouse-by-index (owner principal) (index uint))
  (map-get? warehouse-owners { owner: owner, index: index })
)

;; Get owner's warehouse count
(define-read-only (get-owner-warehouse-count (owner principal))
  (default-to { count: u0 } (map-get? owner-warehouse-count { owner: owner }))
)

;; Get renter's lease by index
(define-read-only (get-renter-lease-by-index (renter principal) (index uint))
  (map-get? renter-leases { renter: renter, index: index })
)

;; Get renter's lease count
(define-read-only (get-renter-lease-count (renter principal))
  (default-to { count: u0 } (map-get? renter-lease-count { renter: renter }))
)

;; title: storefi
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

