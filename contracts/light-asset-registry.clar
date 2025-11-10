;; Light Asset Registry Contract
;; Maintains a comprehensive inventory of all street lighting fixtures
;; with detailed specifications and maintenance history

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var fixture-id-nonce uint u0)
(define-data-var total-fixtures uint u0)

;; Data Maps
(define-map fixtures
  { fixture-id: uint }
  {
    owner: principal,
    location: (string-ascii 100),
    bulb-type: (string-ascii 50),
    wattage: uint,
    control-system: (string-ascii 50),
    installation-date: uint,
    last-maintenance: uint,
    is-active: bool,
    maintenance-count: uint
  }
)

(define-map fixture-owners
  { owner: principal, index: uint }
  { fixture-id: uint }
)

(define-map owner-fixture-count
  { owner: principal }
  { count: uint }
)

(define-map maintenance-history
  { fixture-id: uint, maintenance-index: uint }
  {
    maintenance-date: uint,
    technician: principal,
    maintenance-type: (string-ascii 50),
    notes: (string-ascii 200)
  }
)

;; Authorization Map
(define-map authorized-operators
  { operator: principal }
  { authorized: bool }
)

;; Private Functions
(define-private (is-authorized (caller principal))
  (or
    (is-eq caller contract-owner)
    (default-to false (get authorized (map-get? authorized-operators { operator: caller })))
  )
)

;; Read-Only Functions
(define-read-only (get-fixture (fixture-id uint))
  (map-get? fixtures { fixture-id: fixture-id })
)

(define-read-only (get-fixture-owner (fixture-id uint))
  (ok (get owner (unwrap! (map-get? fixtures { fixture-id: fixture-id }) err-not-found)))
)

(define-read-only (get-total-fixtures)
  (ok (var-get total-fixtures))
)

(define-read-only (get-owner-fixture-count (owner principal))
  (ok (default-to u0 (get count (map-get? owner-fixture-count { owner: owner }))))
)

(define-read-only (get-owner-fixture-at-index (owner principal) (index uint))
  (map-get? fixture-owners { owner: owner, index: index })
)

(define-read-only (get-maintenance-record (fixture-id uint) (maintenance-index uint))
  (map-get? maintenance-history { fixture-id: fixture-id, maintenance-index: maintenance-index })
)

(define-read-only (is-fixture-active (fixture-id uint))
  (ok (get is-active (unwrap! (map-get? fixtures { fixture-id: fixture-id }) err-not-found)))
)

(define-read-only (check-authorization (operator principal))
  (ok (is-authorized operator))
)

;; Public Functions
(define-public (register-fixture
  (location (string-ascii 100))
  (bulb-type (string-ascii 50))
  (wattage uint)
  (control-system (string-ascii 50))
  (installation-date uint)
)
  (let
    (
      (new-fixture-id (+ (var-get fixture-id-nonce) u1))
      (owner-count (default-to u0 (get count (map-get? owner-fixture-count { owner: tx-sender }))))
    )
    (asserts! (> wattage u0) err-invalid-data)
    (asserts! (> (len location) u0) err-invalid-data)
    (asserts! (> (len bulb-type) u0) err-invalid-data)
    
    (map-set fixtures
      { fixture-id: new-fixture-id }
      {
        owner: tx-sender,
        location: location,
        bulb-type: bulb-type,
        wattage: wattage,
        control-system: control-system,
        installation-date: installation-date,
        last-maintenance: installation-date,
        is-active: true,
        maintenance-count: u0
      }
    )
    
    (map-set fixture-owners
      { owner: tx-sender, index: owner-count }
      { fixture-id: new-fixture-id }
    )
    
    (map-set owner-fixture-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    
    (var-set fixture-id-nonce new-fixture-id)
    (var-set total-fixtures (+ (var-get total-fixtures) u1))
    
    (ok new-fixture-id)
  )
)

(define-public (update-fixture-status (fixture-id uint) (is-active bool))
  (let
    (
      (fixture (unwrap! (map-get? fixtures { fixture-id: fixture-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner fixture)) err-unauthorized)
    
    (map-set fixtures
      { fixture-id: fixture-id }
      (merge fixture { is-active: is-active })
    )
    
    (ok true)
  )
)

(define-public (record-maintenance
  (fixture-id uint)
  (maintenance-type (string-ascii 50))
  (notes (string-ascii 200))
)
  (let
    (
      (fixture (unwrap! (map-get? fixtures { fixture-id: fixture-id }) err-not-found))
      (maintenance-count (get maintenance-count fixture))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    
    (map-set maintenance-history
      { fixture-id: fixture-id, maintenance-index: maintenance-count }
      {
        maintenance-date: current-block,
        technician: tx-sender,
        maintenance-type: maintenance-type,
        notes: notes
      }
    )
    
    (map-set fixtures
      { fixture-id: fixture-id }
      (merge fixture {
        last-maintenance: current-block,
        maintenance-count: (+ maintenance-count u1)
      })
    )
    
    (ok maintenance-count)
  )
)

(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-operators
      { operator: operator }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-operators
      { operator: operator }
      { authorized: false }
    )
    (ok true)
  )
)

(define-public (update-bulb-specs
  (fixture-id uint)
  (bulb-type (string-ascii 50))
  (wattage uint)
)
  (let
    (
      (fixture (unwrap! (map-get? fixtures { fixture-id: fixture-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner fixture)) err-unauthorized)
    (asserts! (> wattage u0) err-invalid-data)
    
    (map-set fixtures
      { fixture-id: fixture-id }
      (merge fixture {
        bulb-type: bulb-type,
        wattage: wattage
      })
    )
    
    (ok true)
  )
)

;; title: light-asset-registry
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

