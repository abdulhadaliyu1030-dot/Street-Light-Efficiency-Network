;; Consumption Oracle Contract
;; Monitors energy consumption and adaptive dimming patterns
;; via smart controllers for street lighting network

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-data (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-already-reported (err u204))

;; Data Variables
(define-data-var reading-id-nonce uint u0)
(define-data-var total-energy-consumed uint u0)
(define-data-var total-readings uint u0)
(define-data-var reporting-interval uint u144) ;; ~1 day in blocks

;; Data Maps
(define-map energy-readings
  { reading-id: uint }
  {
    fixture-id: uint,
    reporter: principal,
    timestamp: uint,
    energy-consumed: uint,
    dimming-level: uint,
    operational-hours: uint,
    controller-id: (string-ascii 50)
  }
)

(define-map fixture-latest-reading
  { fixture-id: uint }
  {
    reading-id: uint,
    last-reported: uint,
    total-consumption: uint,
    reading-count: uint
  }
)

(define-map dimming-patterns
  { fixture-id: uint, pattern-index: uint }
  {
    start-time: uint,
    end-time: uint,
    dimming-level: uint,
    energy-saved: uint
  }
)

(define-map fixture-efficiency
  { fixture-id: uint }
  {
    baseline-consumption: uint,
    current-consumption: uint,
    efficiency-score: uint,
    last-calculated: uint
  }
)

(define-map authorized-reporters
  { reporter: principal }
  { authorized: bool }
)

;; Private Functions
(define-private (is-authorized (caller principal))
  (or
    (is-eq caller contract-owner)
    (default-to false (get authorized (map-get? authorized-reporters { reporter: caller })))
  )
)

(define-private (calculate-efficiency-score (baseline uint) (current uint))
  (if (is-eq baseline u0)
    u100
    (if (<= current baseline)
      (/ (* (- baseline current) u100) baseline)
      u0
    )
  )
)

;; Read-Only Functions
(define-read-only (get-reading (reading-id uint))
  (map-get? energy-readings { reading-id: reading-id })
)

(define-read-only (get-fixture-latest (fixture-id uint))
  (map-get? fixture-latest-reading { fixture-id: fixture-id })
)

(define-read-only (get-total-energy-consumed)
  (ok (var-get total-energy-consumed))
)

(define-read-only (get-total-readings)
  (ok (var-get total-readings))
)

(define-read-only (get-dimming-pattern (fixture-id uint) (pattern-index uint))
  (map-get? dimming-patterns { fixture-id: fixture-id, pattern-index: pattern-index })
)

(define-read-only (get-fixture-efficiency (fixture-id uint))
  (map-get? fixture-efficiency { fixture-id: fixture-id })
)

(define-read-only (get-reporting-interval)
  (ok (var-get reporting-interval))
)

(define-read-only (can-report (fixture-id uint))
  (let
    (
      (latest (map-get? fixture-latest-reading { fixture-id: fixture-id }))
      (current-block stacks-block-height)
    )
    (match latest
      reading
        (ok (>= (- current-block (get last-reported reading)) (var-get reporting-interval)))
      (ok true)
    )
  )
)

(define-read-only (check-reporter-authorization (reporter principal))
  (ok (is-authorized reporter))
)

;; Public Functions
(define-public (submit-energy-reading
  (fixture-id uint)
  (energy-consumed uint)
  (dimming-level uint)
  (operational-hours uint)
  (controller-id (string-ascii 50))
)
  (let
    (
      (new-reading-id (+ (var-get reading-id-nonce) u1))
      (current-block stacks-block-height)
      (latest (map-get? fixture-latest-reading { fixture-id: fixture-id }))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> energy-consumed u0) err-invalid-data)
    (asserts! (<= dimming-level u100) err-invalid-data)
    
    ;; Check reporting interval
    (match latest
      reading
        (asserts! (>= (- current-block (get last-reported reading)) (var-get reporting-interval)) err-already-reported)
      true
    )
    
    ;; Record the reading
    (map-set energy-readings
      { reading-id: new-reading-id }
      {
        fixture-id: fixture-id,
        reporter: tx-sender,
        timestamp: current-block,
        energy-consumed: energy-consumed,
        dimming-level: dimming-level,
        operational-hours: operational-hours,
        controller-id: controller-id
      }
    )
    
    ;; Update fixture latest reading
    (match latest
      reading
        (map-set fixture-latest-reading
          { fixture-id: fixture-id }
          {
            reading-id: new-reading-id,
            last-reported: current-block,
            total-consumption: (+ (get total-consumption reading) energy-consumed),
            reading-count: (+ (get reading-count reading) u1)
          }
        )
      (map-set fixture-latest-reading
        { fixture-id: fixture-id }
        {
          reading-id: new-reading-id,
          last-reported: current-block,
          total-consumption: energy-consumed,
          reading-count: u1
        }
      )
    )
    
    (var-set reading-id-nonce new-reading-id)
    (var-set total-energy-consumed (+ (var-get total-energy-consumed) energy-consumed))
    (var-set total-readings (+ (var-get total-readings) u1))
    
    (ok new-reading-id)
  )
)

(define-public (record-dimming-pattern
  (fixture-id uint)
  (pattern-index uint)
  (start-time uint)
  (end-time uint)
  (dimming-level uint)
  (energy-saved uint)
)
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (<= dimming-level u100) err-invalid-data)
    (asserts! (< start-time end-time) err-invalid-data)
    
    (map-set dimming-patterns
      { fixture-id: fixture-id, pattern-index: pattern-index }
      {
        start-time: start-time,
        end-time: end-time,
        dimming-level: dimming-level,
        energy-saved: energy-saved
      }
    )
    
    (ok true)
  )
)

(define-public (update-fixture-efficiency
  (fixture-id uint)
  (baseline-consumption uint)
  (current-consumption uint)
)
  (let
    (
      (efficiency-score (calculate-efficiency-score baseline-consumption current-consumption))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (> baseline-consumption u0) err-invalid-data)
    
    (map-set fixture-efficiency
      { fixture-id: fixture-id }
      {
        baseline-consumption: baseline-consumption,
        current-consumption: current-consumption,
        efficiency-score: efficiency-score,
        last-calculated: stacks-block-height
      }
    )
    
    (ok efficiency-score)
  )
)

(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters
      { reporter: reporter }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-reporters
      { reporter: reporter }
      { authorized: false }
    )
    (ok true)
  )
)

(define-public (set-reporting-interval (new-interval uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-interval u0) err-invalid-data)
    (var-set reporting-interval new-interval)
    (ok true)
  )
)

;; title: consumption-oracle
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

