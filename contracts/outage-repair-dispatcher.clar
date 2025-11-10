;; Outage Repair Dispatcher Contract
;; Auto-generates repair tickets from dark-spot detection and citizen reports
;; Manages the complete lifecycle of repair requests

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-invalid-data (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-invalid-status (err u304))

(define-constant status-pending u0)
(define-constant status-assigned u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-verified u4)

;; Data Variables
(define-data-var ticket-id-nonce uint u0)
(define-data-var total-tickets uint u0)
(define-data-var pending-tickets uint u0)
(define-data-var completed-tickets uint u0)

;; Data Maps
(define-map repair-tickets
  { ticket-id: uint }
  {
    fixture-id: uint,
    reporter: principal,
    report-time: uint,
    report-type: (string-ascii 50),
    description: (string-ascii 200),
    status: uint,
    assigned-technician: (optional principal),
    resolution-time: (optional uint),
    resolution-notes: (optional (string-ascii 200))
  }
)

(define-map dark-spot-detections
  { detection-id: uint }
  {
    fixture-id: uint,
    detection-time: uint,
    duration: uint,
    auto-ticket-id: uint
  }
)

(define-map citizen-reports
  { report-id: uint }
  {
    reporter: principal,
    fixture-id: uint,
    report-time: uint,
    report-description: (string-ascii 200),
    ticket-id: uint,
    reward-claimed: bool
  }
)

(define-map technician-assignments
  { technician: principal, assignment-index: uint }
  { ticket-id: uint }
)

(define-map technician-stats
  { technician: principal }
  {
    total-assigned: uint,
    total-completed: uint,
    average-resolution-time: uint
  }
)

(define-map authorized-technicians
  { technician: principal }
  { authorized: bool }
)

(define-data-var detection-id-nonce uint u0)
(define-data-var report-id-nonce uint u0)

;; Private Functions
(define-private (is-authorized-technician (caller principal))
  (or
    (is-eq caller contract-owner)
    (default-to false (get authorized (map-get? authorized-technicians { technician: caller })))
  )
)

(define-private (is-valid-status (status uint))
  (or
    (is-eq status status-pending)
    (or
      (is-eq status status-assigned)
      (or
        (is-eq status status-in-progress)
        (or
          (is-eq status status-completed)
          (is-eq status status-verified)
        )
      )
    )
  )
)

;; Read-Only Functions
(define-read-only (get-ticket (ticket-id uint))
  (map-get? repair-tickets { ticket-id: ticket-id })
)

(define-read-only (get-dark-spot-detection (detection-id uint))
  (map-get? dark-spot-detections { detection-id: detection-id })
)

(define-read-only (get-citizen-report (report-id uint))
  (map-get? citizen-reports { report-id: report-id })
)

(define-read-only (get-technician-stats (technician principal))
  (map-get? technician-stats { technician: technician })
)

(define-read-only (get-total-tickets)
  (ok (var-get total-tickets))
)

(define-read-only (get-pending-tickets)
  (ok (var-get pending-tickets))
)

(define-read-only (get-completed-tickets)
  (ok (var-get completed-tickets))
)

(define-read-only (check-technician-authorization (technician principal))
  (ok (is-authorized-technician technician))
)

;; Public Functions
(define-public (report-dark-spot
  (fixture-id uint)
  (duration uint)
)
  (let
    (
      (new-detection-id (+ (var-get detection-id-nonce) u1))
      (new-ticket-id (+ (var-get ticket-id-nonce) u1))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized-technician tx-sender) err-unauthorized)
    (asserts! (> duration u0) err-invalid-data)
    
    ;; Create detection record
    (map-set dark-spot-detections
      { detection-id: new-detection-id }
      {
        fixture-id: fixture-id,
        detection-time: current-block,
        duration: duration,
        auto-ticket-id: new-ticket-id
      }
    )
    
    ;; Create repair ticket
    (map-set repair-tickets
      { ticket-id: new-ticket-id }
      {
        fixture-id: fixture-id,
        reporter: tx-sender,
        report-time: current-block,
        report-type: "dark-spot-detection",
        description: "Automated dark spot detection",
        status: status-pending,
        assigned-technician: none,
        resolution-time: none,
        resolution-notes: none
      }
    )
    
    (var-set detection-id-nonce new-detection-id)
    (var-set ticket-id-nonce new-ticket-id)
    (var-set total-tickets (+ (var-get total-tickets) u1))
    (var-set pending-tickets (+ (var-get pending-tickets) u1))
    
    (ok new-ticket-id)
  )
)

(define-public (submit-citizen-report
  (fixture-id uint)
  (description (string-ascii 200))
)
  (let
    (
      (new-report-id (+ (var-get report-id-nonce) u1))
      (new-ticket-id (+ (var-get ticket-id-nonce) u1))
      (current-block stacks-block-height)
    )
    (asserts! (> (len description) u0) err-invalid-data)
    
    ;; Create citizen report
    (map-set citizen-reports
      { report-id: new-report-id }
      {
        reporter: tx-sender,
        fixture-id: fixture-id,
        report-time: current-block,
        report-description: description,
        ticket-id: new-ticket-id,
        reward-claimed: false
      }
    )
    
    ;; Create repair ticket
    (map-set repair-tickets
      { ticket-id: new-ticket-id }
      {
        fixture-id: fixture-id,
        reporter: tx-sender,
        report-time: current-block,
        report-type: "citizen-report",
        description: description,
        status: status-pending,
        assigned-technician: none,
        resolution-time: none,
        resolution-notes: none
      }
    )
    
    (var-set report-id-nonce new-report-id)
    (var-set ticket-id-nonce new-ticket-id)
    (var-set total-tickets (+ (var-get total-tickets) u1))
    (var-set pending-tickets (+ (var-get pending-tickets) u1))
    
    (ok new-ticket-id)
  )
)

(define-public (assign-ticket (ticket-id uint) (technician principal))
  (let
    (
      (ticket (unwrap! (map-get? repair-tickets { ticket-id: ticket-id }) err-not-found))
      (tech-stats (default-to 
        { total-assigned: u0, total-completed: u0, average-resolution-time: u0 }
        (map-get? technician-stats { technician: technician })
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-authorized-technician technician) err-unauthorized)
    (asserts! (is-eq (get status ticket) status-pending) err-invalid-status)
    
    ;; Update ticket
    (map-set repair-tickets
      { ticket-id: ticket-id }
      (merge ticket {
        status: status-assigned,
        assigned-technician: (some technician)
      })
    )
    
    ;; Update technician stats
    (map-set technician-stats
      { technician: technician }
      (merge tech-stats {
        total-assigned: (+ (get total-assigned tech-stats) u1)
      })
    )
    
    ;; Create assignment record
    (map-set technician-assignments
      { technician: technician, assignment-index: (get total-assigned tech-stats) }
      { ticket-id: ticket-id }
    )
    
    (var-set pending-tickets (- (var-get pending-tickets) u1))
    
    (ok true)
  )
)

(define-public (update-ticket-status (ticket-id uint) (new-status uint))
  (let
    (
      (ticket (unwrap! (map-get? repair-tickets { ticket-id: ticket-id }) err-not-found))
    )
    (asserts! (is-authorized-technician tx-sender) err-unauthorized)
    (asserts! (is-valid-status new-status) err-invalid-status)
    
    (map-set repair-tickets
      { ticket-id: ticket-id }
      (merge ticket { status: new-status })
    )
    
    (ok true)
  )
)

(define-public (complete-repair
  (ticket-id uint)
  (resolution-notes (string-ascii 200))
)
  (let
    (
      (ticket (unwrap! (map-get? repair-tickets { ticket-id: ticket-id }) err-not-found))
      (technician (unwrap! (get assigned-technician ticket) err-unauthorized))
      (tech-stats (unwrap! (map-get? technician-stats { technician: technician }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender technician) err-unauthorized)
    (asserts! (is-eq (get status ticket) status-in-progress) err-invalid-status)
    
    ;; Update ticket
    (map-set repair-tickets
      { ticket-id: ticket-id }
      (merge ticket {
        status: status-completed,
        resolution-time: (some current-block),
        resolution-notes: (some resolution-notes)
      })
    )
    
    ;; Update technician stats
    (map-set technician-stats
      { technician: technician }
      (merge tech-stats {
        total-completed: (+ (get total-completed tech-stats) u1)
      })
    )
    
    (var-set completed-tickets (+ (var-get completed-tickets) u1))
    
    (ok true)
  )
)

(define-public (authorize-technician (technician principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-technicians
      { technician: technician }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-technician (technician principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-technicians
      { technician: technician }
      { authorized: false }
    )
    (ok true)
  )
)

;; title: outage-repair-dispatcher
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

