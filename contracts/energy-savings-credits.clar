;; Energy Savings Credits Contract
;; Distributes tradable credits based on energy savings from LED conversions
;; and smart control implementations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-invalid-data (err u402))
(define-constant err-insufficient-balance (err u403))
(define-constant err-transfer-failed (err u404))
(define-constant err-unauthorized (err u405))

;; Data Variables
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-traded uint u0)
(define-data-var credit-value uint u100)
(define-data-var trade-id-nonce uint u0)

;; Data Maps
(define-map credit-balances
  { holder: principal }
  { balance: uint }
)

(define-map savings-records
  { fixture-id: uint, record-id: uint }
  {
    owner: principal,
    savings-type: (string-ascii 50),
    baseline-consumption: uint,
    new-consumption: uint,
    credits-earned: uint,
    timestamp: uint
  }
)

(define-map fixture-savings-count
  { fixture-id: uint }
  { count: uint }
)

(define-map credit-trades
  { trade-id: uint }
  {
    seller: principal,
    buyer: principal,
    amount: uint,
    price: uint,
    timestamp: uint
  }
)

(define-map trade-offers
  { offer-id: uint }
  {
    seller: principal,
    amount: uint,
    price-per-credit: uint,
    is-active: bool
  }
)

(define-map authorized-issuers
  { issuer: principal }
  { authorized: bool }
)

(define-data-var offer-id-nonce uint u0)

;; Private Functions
(define-private (is-authorized-issuer (caller principal))
  (or
    (is-eq caller contract-owner)
    (default-to false (get authorized (map-get? authorized-issuers { issuer: caller })))
  )
)

(define-private (calculate-credits (baseline uint) (new-consumption uint))
  (if (>= new-consumption baseline)
    u0
    (/ (- baseline new-consumption) u10)
  )
)

;; Read-Only Functions
(define-read-only (get-balance (holder principal))
  (ok (default-to u0 (get balance (map-get? credit-balances { holder: holder }))))
)

(define-read-only (get-savings-record (fixture-id uint) (record-id uint))
  (map-get? savings-records { fixture-id: fixture-id, record-id: record-id })
)

(define-read-only (get-trade (trade-id uint))
  (map-get? credit-trades { trade-id: trade-id })
)

(define-read-only (get-trade-offer (offer-id uint))
  (map-get? trade-offers { offer-id: offer-id })
)

(define-read-only (get-total-credits-issued)
  (ok (var-get total-credits-issued))
)

(define-read-only (get-total-credits-traded)
  (ok (var-get total-credits-traded))
)

(define-read-only (get-credit-value)
  (ok (var-get credit-value))
)

(define-read-only (check-issuer-authorization (issuer principal))
  (ok (is-authorized-issuer issuer))
)

;; Public Functions
(define-public (record-led-conversion
  (fixture-id uint)
  (baseline-consumption uint)
  (new-consumption uint)
)
  (let
    (
      (record-count (default-to u0 (get count (map-get? fixture-savings-count { fixture-id: fixture-id }))))
      (credits (calculate-credits baseline-consumption new-consumption))
      (owner-balance (default-to u0 (get balance (map-get? credit-balances { holder: tx-sender }))))
    )
    (asserts! (is-authorized-issuer tx-sender) err-unauthorized)
    (asserts! (> baseline-consumption u0) err-invalid-data)
    (asserts! (< new-consumption baseline-consumption) err-invalid-data)
    
    ;; Record the savings
    (map-set savings-records
      { fixture-id: fixture-id, record-id: record-count }
      {
        owner: tx-sender,
        savings-type: "LED-conversion",
        baseline-consumption: baseline-consumption,
        new-consumption: new-consumption,
        credits-earned: credits,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update fixture savings count
    (map-set fixture-savings-count
      { fixture-id: fixture-id }
      { count: (+ record-count u1) }
    )
    
    ;; Issue credits
    (map-set credit-balances
      { holder: tx-sender }
      { balance: (+ owner-balance credits) }
    )
    
    (var-set total-credits-issued (+ (var-get total-credits-issued) credits))
    
    (ok credits)
  )
)

(define-public (record-smart-control-savings
  (fixture-id uint)
  (baseline-consumption uint)
  (new-consumption uint)
)
  (let
    (
      (record-count (default-to u0 (get count (map-get? fixture-savings-count { fixture-id: fixture-id }))))
      (credits (calculate-credits baseline-consumption new-consumption))
      (owner-balance (default-to u0 (get balance (map-get? credit-balances { holder: tx-sender }))))
    )
    (asserts! (is-authorized-issuer tx-sender) err-unauthorized)
    (asserts! (> baseline-consumption u0) err-invalid-data)
    (asserts! (< new-consumption baseline-consumption) err-invalid-data)
    
    ;; Record the savings
    (map-set savings-records
      { fixture-id: fixture-id, record-id: record-count }
      {
        owner: tx-sender,
        savings-type: "smart-control",
        baseline-consumption: baseline-consumption,
        new-consumption: new-consumption,
        credits-earned: credits,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update fixture savings count
    (map-set fixture-savings-count
      { fixture-id: fixture-id }
      { count: (+ record-count u1) }
    )
    
    ;; Issue credits
    (map-set credit-balances
      { holder: tx-sender }
      { balance: (+ owner-balance credits) }
    )
    
    (var-set total-credits-issued (+ (var-get total-credits-issued) credits))
    
    (ok credits)
  )
)

(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender-balance (default-to u0 (get balance (map-get? credit-balances { holder: tx-sender }))))
      (recipient-balance (default-to u0 (get balance (map-get? credit-balances { holder: recipient }))))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-data)
    
    ;; Update balances
    (map-set credit-balances
      { holder: tx-sender }
      { balance: (- sender-balance amount) }
    )
    
    (map-set credit-balances
      { holder: recipient }
      { balance: (+ recipient-balance amount) }
    )
    
    (ok true)
  )
)

(define-public (create-trade-offer (amount uint) (price-per-credit uint))
  (let
    (
      (new-offer-id (+ (var-get offer-id-nonce) u1))
      (seller-balance (default-to u0 (get balance (map-get? credit-balances { holder: tx-sender }))))
    )
    (asserts! (>= seller-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-data)
    (asserts! (> price-per-credit u0) err-invalid-data)
    
    (map-set trade-offers
      { offer-id: new-offer-id }
      {
        seller: tx-sender,
        amount: amount,
        price-per-credit: price-per-credit,
        is-active: true
      }
    )
    
    (var-set offer-id-nonce new-offer-id)
    
    (ok new-offer-id)
  )
)

(define-public (accept-trade-offer (offer-id uint))
  (let
    (
      (offer (unwrap! (map-get? trade-offers { offer-id: offer-id }) err-not-found))
      (seller (get seller offer))
      (amount (get amount offer))
      (seller-balance (default-to u0 (get balance (map-get? credit-balances { holder: seller }))))
      (buyer-balance (default-to u0 (get balance (map-get? credit-balances { holder: tx-sender }))))
      (new-trade-id (+ (var-get trade-id-nonce) u1))
    )
    (asserts! (get is-active offer) err-invalid-data)
    (asserts! (>= seller-balance amount) err-insufficient-balance)
    
    ;; Transfer credits
    (map-set credit-balances
      { holder: seller }
      { balance: (- seller-balance amount) }
    )
    
    (map-set credit-balances
      { holder: tx-sender }
      { balance: (+ buyer-balance amount) }
    )
    
    ;; Record trade
    (map-set credit-trades
      { trade-id: new-trade-id }
      {
        seller: seller,
        buyer: tx-sender,
        amount: amount,
        price: (get price-per-credit offer),
        timestamp: stacks-block-height
      }
    )
    
    ;; Deactivate offer
    (map-set trade-offers
      { offer-id: offer-id }
      (merge offer { is-active: false })
    )
    
    (var-set trade-id-nonce new-trade-id)
    (var-set total-credits-traded (+ (var-get total-credits-traded) amount))
    
    (ok new-trade-id)
  )
)

(define-public (cancel-trade-offer (offer-id uint))
  (let
    (
      (offer (unwrap! (map-get? trade-offers { offer-id: offer-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get seller offer)) err-unauthorized)
    (asserts! (get is-active offer) err-invalid-data)
    
    (map-set trade-offers
      { offer-id: offer-id }
      (merge offer { is-active: false })
    )
    
    (ok true)
  )
)

(define-public (authorize-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-issuers
      { issuer: issuer }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-issuers
      { issuer: issuer }
      { authorized: false }
    )
    (ok true)
  )
)

(define-public (set-credit-value (new-value uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-value u0) err-invalid-data)
    (var-set credit-value new-value)
    (ok true)
  )
)

;; title: energy-savings-credits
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

