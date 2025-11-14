;; PowerX - Decentralized Energy Trading Market
;; A peer-to-peer energy trading platform enabling direct power exchange between producers and consumers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-not-registered (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-listing-not-found (err u106))
(define-constant err-listing-inactive (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-insufficient-funds (err u109))
(define-constant err-delivery-not-pending (err u110))
(define-constant err-already-confirmed (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-invalid-capacity (err u113))
(define-constant err-listing-expired (err u114))
(define-constant err-self-purchase (err u115))

(define-constant platform-fee-percent u2) ;; 2% platform fee
(define-constant min-energy-amount u1) ;; Minimum 1 kWh
(define-constant max-energy-amount u1000000) ;; Maximum 1,000,000 kWh per listing

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var total-volume uint u0)
(define-data-var total-transactions uint u0)
(define-data-var platform-balance uint u0)

;; Data Maps

;; Producer information
(define-map producers
  principal
  {
    capacity: uint,
    total-listed: uint,
    total-sold: uint,
    reputation-score: uint,
    active: bool,
    registration-height: uint
  }
)

;; Consumer information
(define-map consumers
  principal
  {
    total-purchased: uint,
    total-spent: uint,
    reputation-score: uint,
    active: bool,
    registration-height: uint
  }
)

;; Energy listings
(define-map energy-listings
  uint
  {
    producer: principal,
    amount-kwh: uint,
    price-per-kwh: uint,
    available-kwh: uint,
    expiry-height: uint,
    active: bool,
    created-height: uint
  }
)

;; Energy credits balance for each user
(define-map energy-credits
  principal
  uint
)

;; Purchase records
(define-map purchases
  { listing-id: uint, buyer: principal }
  {
    amount-kwh: uint,
    total-paid: uint,
    purchase-height: uint,
    delivered: bool,
    confirmed: bool
  }
)

;; Escrow for pending deliveries
(define-map escrow-funds
  { listing-id: uint, buyer: principal }
  uint
)

;; Producer earnings tracking
(define-map producer-earnings
  principal
  uint
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

(define-private (calculate-net-amount (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (is-producer (user principal))
  (match (map-get? producers user)
    producer (get active producer)
    false
  )
)

(define-private (is-consumer (user principal))
  (match (map-get? consumers user)
    consumer (get active consumer)
    false
  )
)

(define-private (increment-listing-nonce)
  (let ((current-nonce (var-get listing-nonce)))
    (var-set listing-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (update-producer-stats (producer principal) (amount uint) (revenue uint))
  (match (map-get? producers producer)
    producer-data
    (map-set producers producer
      (merge producer-data {
        total-sold: (+ (get total-sold producer-data) amount),
        reputation-score: (+ (get reputation-score producer-data) u1)
      })
    )
    false
  )
)

(define-private (update-consumer-stats (consumer principal) (amount uint) (spent uint))
  (match (map-get? consumers consumer)
    consumer-data
    (map-set consumers consumer
      (merge consumer-data {
        total-purchased: (+ (get total-purchased consumer-data) amount),
        total-spent: (+ (get total-spent consumer-data) spent),
        reputation-score: (+ (get reputation-score consumer-data) u1)
      })
    )
    false
  )
)

;; Public Functions

;; Register as energy producer
(define-public (register-producer (capacity uint))
  (let ((sender tx-sender))
    (asserts! (> capacity u0) err-invalid-capacity)
    (asserts! (is-none (map-get? producers sender)) err-already-registered)
    (ok (map-set producers sender {
      capacity: capacity,
      total-listed: u0,
      total-sold: u0,
      reputation-score: u100,
      active: true,
      registration-height: stacks-block-height
    }))
  )
)

;; Register as energy consumer
(define-public (register-consumer)
  (let ((sender tx-sender))
    (asserts! (is-none (map-get? consumers sender)) err-already-registered)
    (ok (map-set consumers sender {
      total-purchased: u0,
      total-spent: u0,
      reputation-score: u100,
      active: true,
      registration-height: stacks-block-height
    }))
  )
)

;; List energy for sale
(define-public (list-energy (amount-kwh uint) (price-per-kwh uint) (duration-blocks uint))
  (let
    (
      (sender tx-sender)
      (listing-id (increment-listing-nonce))
      (expiry-height (+ stacks-block-height duration-blocks))
    )
    (asserts! (is-producer sender) err-not-authorized)
    (asserts! (>= amount-kwh min-energy-amount) err-invalid-amount)
    (asserts! (<= amount-kwh max-energy-amount) err-invalid-amount)
    (asserts! (> price-per-kwh u0) err-invalid-price)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    ;; Update producer stats
    (match (map-get? producers sender)
      producer-data
      (map-set producers sender
        (merge producer-data {
          total-listed: (+ (get total-listed producer-data) amount-kwh)
        })
      )
      false
    )
    
    ;; Create listing
    (ok (map-set energy-listings listing-id {
      producer: sender,
      amount-kwh: amount-kwh,
      price-per-kwh: price-per-kwh,
      available-kwh: amount-kwh,
      expiry-height: expiry-height,
      active: true,
      created-height: stacks-block-height
    }))
  )
)

;; Purchase energy from a listing
(define-public (purchase-energy (listing-id uint) (amount-kwh uint))
  (let
    (
      (sender tx-sender)
      (listing (unwrap! (map-get? energy-listings listing-id) err-listing-not-found))
      (producer (get producer listing))
      (price-per-kwh (get price-per-kwh listing))
      (total-cost (* amount-kwh price-per-kwh))
      (platform-fee (calculate-platform-fee total-cost))
      (producer-payment (calculate-net-amount total-cost))
    )
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (< stacks-block-height (get expiry-height listing)) err-listing-expired)
    (asserts! (>= (get available-kwh listing) amount-kwh) err-invalid-amount)
    (asserts! (> amount-kwh u0) err-invalid-amount)
    (asserts! (not (is-eq sender producer)) err-self-purchase)
    (asserts! (is-consumer sender) err-not-authorized)
    
    ;; Transfer funds to escrow
    (try! (stx-transfer? total-cost sender (as-contract tx-sender)))
    
    ;; Update listing
    (map-set energy-listings listing-id
      (merge listing {
        available-kwh: (- (get available-kwh listing) amount-kwh),
        active: (> (- (get available-kwh listing) amount-kwh) u0)
      })
    )
    
    ;; Record purchase
    (map-set purchases { listing-id: listing-id, buyer: sender }
      {
        amount-kwh: amount-kwh,
        total-paid: total-cost,
        purchase-height: stacks-block-height,
        delivered: false,
        confirmed: false
      }
    )
    
    ;; Set escrow
    (map-set escrow-funds { listing-id: listing-id, buyer: sender } total-cost)
    
    ;; Update platform stats
    (var-set total-transactions (+ (var-get total-transactions) u1))
    (var-set total-volume (+ (var-get total-volume) amount-kwh))
    
    (ok true)
  )
)

;; Confirm energy delivery and release payment
(define-public (confirm-delivery (listing-id uint) (buyer principal))
  (let
    (
      (sender tx-sender)
      (purchase (unwrap! (map-get? purchases { listing-id: listing-id, buyer: buyer }) err-delivery-not-pending))
      (listing (unwrap! (map-get? energy-listings listing-id) err-listing-not-found))
      (producer (get producer listing))
      (escrowed-amount (unwrap! (map-get? escrow-funds { listing-id: listing-id, buyer: buyer }) err-insufficient-funds))
      (platform-fee (calculate-platform-fee escrowed-amount))
      (producer-payment (calculate-net-amount escrowed-amount))
    )
    ;; Only buyer can confirm delivery
    (asserts! (is-eq sender buyer) err-not-authorized)
    (asserts! (not (get confirmed purchase)) err-already-confirmed)
    
    ;; Release payment to producer
    (try! (as-contract (stx-transfer? producer-payment tx-sender producer)))
    
    ;; Transfer platform fee
    (var-set platform-balance (+ (var-get platform-balance) platform-fee))
    
    ;; Update purchase record
    (map-set purchases { listing-id: listing-id, buyer: buyer }
      (merge purchase {
        delivered: true,
        confirmed: true
      })
    )
    
    ;; Clear escrow
    (map-delete escrow-funds { listing-id: listing-id, buyer: buyer })
    
    ;; Update energy credits
    (let ((current-credits (default-to u0 (map-get? energy-credits buyer))))
      (map-set energy-credits buyer (+ current-credits (get amount-kwh purchase)))
    )
    
    ;; Update producer earnings
    (let ((current-earnings (default-to u0 (map-get? producer-earnings producer))))
      (map-set producer-earnings producer (+ current-earnings producer-payment))
    )
    
    ;; Update stats
    (update-producer-stats producer (get amount-kwh purchase) producer-payment)
    (update-consumer-stats buyer (get amount-kwh purchase) escrowed-amount)
    
    (ok true)
  )
)

;; Cancel active listing
(define-public (cancel-listing (listing-id uint))
  (let
    (
      (sender tx-sender)
      (listing (unwrap! (map-get? energy-listings listing-id) err-listing-not-found))
    )
    (asserts! (is-eq sender (get producer listing)) err-not-authorized)
    (asserts! (get active listing) err-listing-inactive)
    
    (ok (map-set energy-listings listing-id
      (merge listing { active: false })
    ))
  )
)

;; Update listing price
(define-public (update-listing-price (listing-id uint) (new-price-per-kwh uint))
  (let
    (
      (sender tx-sender)
      (listing (unwrap! (map-get? energy-listings listing-id) err-listing-not-found))
    )
    (asserts! (is-eq sender (get producer listing)) err-not-authorized)
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (> new-price-per-kwh u0) err-invalid-price)
    
    (ok (map-set energy-listings listing-id
      (merge listing { price-per-kwh: new-price-per-kwh })
    ))
  )
)

;; Transfer energy credits between users
(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-balance (default-to u0 (map-get? energy-credits sender)))
      (recipient-balance (default-to u0 (map-get? energy-credits recipient)))
    )
    (asserts! (>= sender-balance amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set energy-credits sender (- sender-balance amount))
    (map-set energy-credits recipient (+ recipient-balance amount))
    
    (ok true)
  )
)

;; Withdraw platform fees (owner only)
(define-public (withdraw-platform-fees (amount uint))
  (let ((sender tx-sender))
    (asserts! (is-eq sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get platform-balance)) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? amount tx-sender sender)))
    (var-set platform-balance (- (var-get platform-balance) amount))
    
    (ok true)
  )
)

;; Deactivate producer account
(define-public (deactivate-producer)
  (let ((sender tx-sender))
    (match (map-get? producers sender)
      producer-data
      (ok (map-set producers sender
        (merge producer-data { active: false })
      ))
      err-not-registered
    )
  )
)

;; Deactivate consumer account
(define-public (deactivate-consumer)
  (let ((sender tx-sender))
    (match (map-get? consumers sender)
      consumer-data
      (ok (map-set consumers sender
        (merge consumer-data { active: false })
      ))
      err-not-registered
    )
  )
)

;; Read-Only Functions

;; Get producer information
(define-read-only (get-producer-info (producer principal))
  (ok (map-get? producers producer))
)

;; Get consumer information
(define-read-only (get-consumer-info (consumer principal))
  (ok (map-get? consumers consumer))
)

;; Get listing details
(define-read-only (get-listing (listing-id uint))
  (ok (map-get? energy-listings listing-id))
)

;; Get purchase details
(define-read-only (get-purchase (listing-id uint) (buyer principal))
  (ok (map-get? purchases { listing-id: listing-id, buyer: buyer }))
)

;; Get user energy credits balance
(define-read-only (get-user-balance (user principal))
  (ok (default-to u0 (map-get? energy-credits user)))
)

;; Get producer earnings
(define-read-only (get-producer-earnings (producer principal))
  (ok (default-to u0 (map-get? producer-earnings producer)))
)

;; Get escrow amount
(define-read-only (get-escrow-amount (listing-id uint) (buyer principal))
  (ok (map-get? escrow-funds { listing-id: listing-id, buyer: buyer }))
)

;; Get market statistics
(define-read-only (get-market-stats)
  (ok {
    total-volume: (var-get total-volume),
    total-transactions: (var-get total-transactions),
    platform-balance: (var-get platform-balance),
    listing-count: (var-get listing-nonce)
  })
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percent)
  (ok platform-fee-percent)
)

;; Check if listing is active and not expired
(define-read-only (is-listing-available (listing-id uint))
  (match (map-get? energy-listings listing-id)
    listing
    (ok (and 
      (get active listing)
      (< stacks-block-height (get expiry-height listing))
      (> (get available-kwh listing) u0)
    ))
    (ok false)
  )
)

;; Calculate purchase cost
(define-read-only (calculate-purchase-cost (listing-id uint) (amount-kwh uint))
  (match (map-get? energy-listings listing-id)
    listing
    (let
      (
        (total-cost (* amount-kwh (get price-per-kwh listing)))
        (fee (calculate-platform-fee total-cost))
      )
      (ok {
        total-cost: total-cost,
        platform-fee: fee,
        producer-receives: (- total-cost fee)
      })
    )
    err-listing-not-found
  )
)

;; Get current listing nonce
(define-read-only (get-listing-nonce)
  (ok (var-get listing-nonce))
)

;; title: power-trading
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

