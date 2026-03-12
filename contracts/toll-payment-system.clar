;; Road Toll Payment System
;; Decentralized automated toll collection with instant on-chain confirmation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-vehicle-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-toll-point-not-found (err u103))
(define-constant err-vehicle-already-registered (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-toll-point-exists (err u107))
(define-constant err-vehicle-inactive (err u108))

;; Data Variables
(define-data-var toll-operator principal contract-owner)
(define-data-var total-vehicles-registered uint u0)
(define-data-var total-toll-points uint u0)
(define-data-var total-transactions uint u0)
(define-data-var contract-paused bool false)
(define-data-var minimum-balance uint u1000000)

;; Data Maps
(define-map vehicles
  { vehicle-id: (string-ascii 20) }
  {
    owner: principal,
    balance: uint,
    registration-block: uint,
    last-toll-block: uint,
    total-tolls-paid: uint,
    transaction-count: uint,
    is-active: bool
  }
)

(define-map toll-points
  { toll-point-id: (string-ascii 30) }
  {
    location: (string-utf8 100),
    toll-rate: uint,
    operator: principal,
    creation-block: uint,
    total-collected: uint,
    transaction-count: uint,
    is-active: bool
  }
)

(define-map toll-transactions
  { transaction-id: uint }
  {
    vehicle-id: (string-ascii 20),
    toll-point-id: (string-ascii 30),
    amount: uint,
    timestamp-block: uint,
    vehicle-owner: principal,
    toll-operator: principal
  }
)

(define-map vehicle-owner-lookup
  { owner: principal }
  { vehicle-ids: (list 10 (string-ascii 20)) }
)

(define-map operator-toll-points
  { operator: principal }
  { toll-point-ids: (list 20 (string-ascii 30)) }
)

(define-map low-balance-alerts
  { vehicle-id: (string-ascii 20) }
  { alert-count: uint, last-alert-block: uint }
)

;; Public Functions

;; Register a new vehicle with initial deposit
(define-public (register-vehicle (vehicle-id (string-ascii 20)) (initial-deposit uint))
  (let
    (
      (caller tx-sender)
      (existing-vehicle (map-get? vehicles { vehicle-id: vehicle-id }))
    )
    (asserts! (is-none existing-vehicle) err-vehicle-already-registered)
    (asserts! (> initial-deposit u0) err-invalid-amount)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    
    (try! (stx-transfer? initial-deposit caller (as-contract tx-sender)))
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: caller,
        balance: initial-deposit,
        registration-block: stacks-block-height,
        last-toll-block: u0,
        total-tolls-paid: u0,
        transaction-count: u0,
        is-active: true
      }
    )
    
    (var-set total-vehicles-registered (+ (var-get total-vehicles-registered) u1))
    
    (ok true)
  )
)

;; Add funds to vehicle balance
(define-public (add-funds (vehicle-id (string-ascii 20)) (amount uint))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (get is-active vehicle-data) err-vehicle-inactive)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data { balance: (+ (get balance vehicle-data) amount) })
    )
    
    (ok true)
  )
)

;; Withdraw funds from vehicle balance
(define-public (withdraw-funds (vehicle-id (string-ascii 20)) (amount uint))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
      (current-balance (get balance vehicle-data))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-balance amount) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data { balance: (- current-balance amount) })
    )
    
    (ok true)
  )
)

;; Process toll payment for vehicle
(define-public (process-toll (vehicle-id (string-ascii 20)) (toll-point-id (string-ascii 30)))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
      (toll-data (unwrap! (map-get? toll-points { toll-point-id: toll-point-id }) err-toll-point-not-found))
      (toll-amount (get toll-rate toll-data))
      (current-balance (get balance vehicle-data))
      (transaction-id (var-get total-transactions))
    )
    (asserts! (get is-active vehicle-data) err-vehicle-inactive)
    (asserts! (get is-active toll-data) err-toll-point-not-found)
    (asserts! (>= current-balance toll-amount) err-insufficient-balance)
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    
    ;; Update vehicle data
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: (get owner vehicle-data),
        balance: (- current-balance toll-amount),
        registration-block: (get registration-block vehicle-data),
        last-toll-block: stacks-block-height,
        total-tolls-paid: (+ (get total-tolls-paid vehicle-data) toll-amount),
        transaction-count: (+ (get transaction-count vehicle-data) u1),
        is-active: (get is-active vehicle-data)
      }
    )
    
    ;; Update toll point data
    (map-set toll-points
      { toll-point-id: toll-point-id }
      (merge toll-data 
        {
          total-collected: (+ (get total-collected toll-data) toll-amount),
          transaction-count: (+ (get transaction-count toll-data) u1)
        }
      )
    )
    
    ;; Record transaction
    (map-set toll-transactions
      { transaction-id: transaction-id }
      {
        vehicle-id: vehicle-id,
        toll-point-id: toll-point-id,
        amount: toll-amount,
        timestamp-block: stacks-block-height,
        vehicle-owner: (get owner vehicle-data),
        toll-operator: (get operator toll-data)
      }
    )
    
    (var-set total-transactions (+ transaction-id u1))
    
    ;; Check for low balance
    (if (< (- current-balance toll-amount) (var-get minimum-balance))
      (map-set low-balance-alerts
        { vehicle-id: vehicle-id }
        { alert-count: u1, last-alert-block: stacks-block-height }
      )
      true
    )
    
    (ok toll-amount)
  )
)

;; Create new toll point
(define-public (create-toll-point (toll-point-id (string-ascii 30)) (location (string-utf8 100)) (toll-rate uint))
  (let
    (
      (caller tx-sender)
      (existing-toll (map-get? toll-points { toll-point-id: toll-point-id }))
    )
    (asserts! (is-none existing-toll) err-toll-point-exists)
    (asserts! (> toll-rate u0) err-invalid-amount)
    (asserts! (or (is-eq caller contract-owner) (is-eq caller (var-get toll-operator))) err-unauthorized)
    
    (map-set toll-points
      { toll-point-id: toll-point-id }
      {
        location: location,
        toll-rate: toll-rate,
        operator: caller,
        creation-block: stacks-block-height,
        total-collected: u0,
        transaction-count: u0,
        is-active: true
      }
    )
    
    (var-set total-toll-points (+ (var-get total-toll-points) u1))
    
    (ok true)
  )
)

;; Update toll rate for existing toll point
(define-public (update-toll-rate (toll-point-id (string-ascii 30)) (new-rate uint))
  (let
    (
      (caller tx-sender)
      (toll-data (unwrap! (map-get? toll-points { toll-point-id: toll-point-id }) err-toll-point-not-found))
    )
    (asserts! (or (is-eq caller (get operator toll-data)) (is-eq caller contract-owner)) err-unauthorized)
    (asserts! (> new-rate u0) err-invalid-amount)
    
    (map-set toll-points
      { toll-point-id: toll-point-id }
      (merge toll-data { toll-rate: new-rate })
    )
    
    (ok true)
  )
)

;; Toggle vehicle active status
(define-public (toggle-vehicle-status (vehicle-id (string-ascii 20)))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-unauthorized)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data { is-active: (not (get is-active vehicle-data)) })
    )
    
    (ok true)
  )
)

;; Toggle toll point active status
(define-public (toggle-toll-point-status (toll-point-id (string-ascii 30)))
  (let
    (
      (caller tx-sender)
      (toll-data (unwrap! (map-get? toll-points { toll-point-id: toll-point-id }) err-toll-point-not-found))
    )
    (asserts! (or (is-eq caller (get operator toll-data)) (is-eq caller contract-owner)) err-unauthorized)
    
    (map-set toll-points
      { toll-point-id: toll-point-id }
      (merge toll-data { is-active: (not (get is-active toll-data)) })
    )
    
    (ok true)
  )
)

;; Set toll operator
(define-public (set-toll-operator (new-operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (var-set toll-operator new-operator)
    (ok true)
  )
)

;; Toggle contract pause status
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok true)
  )
)

;; Update minimum balance threshold
(define-public (update-minimum-balance (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (> new-minimum u0) err-invalid-amount)
    (var-set minimum-balance new-minimum)
    (ok true)
  )
)

;; Read-Only Functions

;; Get complete vehicle information
(define-read-only (get-vehicle-info (vehicle-id (string-ascii 20)))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Get vehicle balance
(define-read-only (get-balance (vehicle-id (string-ascii 20)))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-data (ok (get balance vehicle-data))
    err-vehicle-not-found
  )
)

;; Get toll point information
(define-read-only (get-toll-point (toll-point-id (string-ascii 30)))
  (map-get? toll-points { toll-point-id: toll-point-id })
)

;; Get transaction details
(define-read-only (get-transaction (transaction-id uint))
  (map-get? toll-transactions { transaction-id: transaction-id })
)

;; Check if vehicle is registered
(define-read-only (is-vehicle-registered (vehicle-id (string-ascii 20)))
  (is-some (map-get? vehicles { vehicle-id: vehicle-id }))
)

;; Check if toll point exists
(define-read-only (is-toll-point-active (toll-point-id (string-ascii 30)))
  (match (map-get? toll-points { toll-point-id: toll-point-id })
    toll-data (ok (get is-active toll-data))
    err-toll-point-not-found
  )
)

;; Get total vehicles registered
(define-read-only (get-total-vehicles)
  (ok (var-get total-vehicles-registered))
)

;; Get total toll points
(define-read-only (get-total-toll-points)
  (ok (var-get total-toll-points))
)

;; Get total transactions
(define-read-only (get-total-transactions)
  (ok (var-get total-transactions))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Get toll operator
(define-read-only (get-toll-operator)
  (ok (var-get toll-operator))
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Get minimum balance threshold
(define-read-only (get-minimum-balance)
  (ok (var-get minimum-balance))
)

;; Get low balance alert status
(define-read-only (get-low-balance-alert (vehicle-id (string-ascii 20)))
  (map-get? low-balance-alerts { vehicle-id: vehicle-id })
)

;; Check vehicle status
(define-read-only (check-vehicle-status (vehicle-id (string-ascii 20)))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-data (ok (get is-active vehicle-data))
    err-vehicle-not-found
  )
)

;; Get vehicle transaction count
(define-read-only (get-vehicle-transaction-count (vehicle-id (string-ascii 20)))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-data (ok (get transaction-count vehicle-data))
    err-vehicle-not-found
  )
)

;; Get toll point transaction count
(define-read-only (get-toll-point-transaction-count (toll-point-id (string-ascii 30)))
  (match (map-get? toll-points { toll-point-id: toll-point-id })
    toll-data (ok (get transaction-count toll-data))
    err-toll-point-not-found
  )
)

;; Get total collected at toll point
(define-read-only (get-toll-point-revenue (toll-point-id (string-ascii 30)))
  (match (map-get? toll-points { toll-point-id: toll-point-id })
    toll-data (ok (get total-collected toll-data))
    err-toll-point-not-found
  )
)

;; title: toll-payment-system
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

