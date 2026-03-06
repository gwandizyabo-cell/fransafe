;; FranSafe - Blockchain Franchising Escrow Contract
;; A transparent escrow system for franchise royalty payments

;; Error constants
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_FRANCHISE_ID (err u101))
(define-constant ERR_INSUFFICIENT_FUNDS (err u102))
(define-constant ERR_AGREEMENT_NOT_ACTIVE (err u103))
(define-constant ERR_INVALID_ROYALTY_RATE (err u104))
(define-constant ERR_ESCROW_ALREADY_RELEASED (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_FRANCHISE_ALREADY_EXISTS (err u107))
(define-constant ERR_INVALID_STATUS (err u108))

;; Agreement status constants
(define-constant STATUS_PENDING u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_COMPLETED u2)
(define-constant STATUS_CANCELLED u3)

;; Payment type constants
(define-constant PAYMENT_ROYALTY u0)
(define-constant PAYMENT_ESCROW u1)
(define-constant PAYMENT_RELEASE u2)

;; Data variables
(define-data-var franchise-counter uint u0)
(define-data-var payment-counter uint u0)
(define-data-var total-escrow-held uint u0)
(define-data-var contract-owner principal tx-sender)

;; Franchise agreement structure
(define-map franchise-agreements
  uint
  {
    franchisor: principal,
    franchisee: principal,
    royalty-rate: uint,
    escrow-amount: uint,
    escrow-deposited: uint,
    agreement-status: uint,
    creation-block: uint,
    last-payment-block: uint,
    total-royalties-paid: uint
  }
)

;; Payment records
(define-map payment-history
  uint
  {
    franchise-id: uint,
    payer: principal,
    amount: uint,
    payment-type: uint,
    timestamp: uint,
    block-height: uint,
    status: uint
  }
)

;; Escrow balances per franchise
(define-map escrow-balances
  uint
  uint
)

;; Franchisee to franchise mapping
(define-map franchisee-agreements
  principal
  (list 20 uint)
)

;; Franchisor to franchise mapping
(define-map franchisor-agreements
  principal
  (list 20 uint)
)

;; Create a new franchise agreement
(define-public (create-franchise-agreement (franchisee principal) (royalty-rate uint) (escrow-amount uint))
  (let
    (
      (franchise-id (+ (var-get franchise-counter) u1))
      (franchisor tx-sender)
    )
    ;; Validate inputs
    (asserts! (> royalty-rate u0) ERR_INVALID_ROYALTY_RATE)
    (asserts! (<= royalty-rate u10000) ERR_INVALID_ROYALTY_RATE) ;; Max 100%
    (asserts! (> escrow-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq franchisor franchisee)) ERR_UNAUTHORIZED)
    
    ;; Create franchise agreement
    (map-set franchise-agreements
      franchise-id
      {
        franchisor: franchisor,
        franchisee: franchisee,
        royalty-rate: royalty-rate,
        escrow-amount: escrow-amount,
        escrow-deposited: u0,
        agreement-status: STATUS_PENDING,
        creation-block: stacks-block-height,
        last-payment-block: u0,
        total-royalties-paid: u0
      }
    )
    
    ;; Update franchise counter
    (var-set franchise-counter franchise-id)
    
    ;; Update franchisor mapping
    (let
      (
        (current-agreements (default-to (list) (map-get? franchisor-agreements franchisor)))
      )
      (map-set franchisor-agreements franchisor (unwrap-panic (as-max-len? (append current-agreements franchise-id) u20)))
    )
    
    ;; Update franchisee mapping
    (let
      (
        (current-agreements (default-to (list) (map-get? franchisee-agreements franchisee)))
      )
      (map-set franchisee-agreements franchisee (unwrap-panic (as-max-len? (append current-agreements franchise-id) u20)))
    )
    
    ;; Initialize escrow balance
    (map-set escrow-balances franchise-id u0)
    
    (print {event: "franchise-created", franchise-id: franchise-id, franchisor: franchisor, franchisee: franchisee})
    (ok franchise-id)
  )
)

;; Deposit escrow funds
(define-public (deposit-escrow (franchise-id uint) (amount uint))
  (let
    (
      (agreement (unwrap! (map-get? franchise-agreements franchise-id) ERR_INVALID_FRANCHISE_ID))
      (current-balance (default-to u0 (map-get? escrow-balances franchise-id)))
      (payment-id (+ (var-get payment-counter) u1))
    )
    ;; Validate caller is franchisee
    (asserts! (is-eq tx-sender (get franchisee agreement)) ERR_UNAUTHORIZED)
    
    ;; Validate amount
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update escrow balance
    (let
      (
        (new-balance (+ current-balance amount))
        (new-deposited (+ (get escrow-deposited agreement) amount))
      )
      (map-set escrow-balances franchise-id new-balance)
      
      ;; Update agreement with new deposited amount
      (map-set franchise-agreements
        franchise-id
        (merge agreement {
          escrow-deposited: new-deposited,
          agreement-status: (if (>= new-deposited (get escrow-amount agreement)) STATUS_ACTIVE (get agreement-status agreement))
        })
      )
      
      ;; Record payment
      (map-set payment-history
        payment-id
        {
          franchise-id: franchise-id,
          payer: tx-sender,
          amount: amount,
          payment-type: PAYMENT_ESCROW,
          timestamp: stacks-block-height,
          block-height: stacks-block-height,
          status: STATUS_ACTIVE
        }
      )
      
      ;; Update payment counter
      (var-set payment-counter payment-id)
      
      ;; Update total escrow held
      (var-set total-escrow-held (+ (var-get total-escrow-held) amount))
      
      (print {event: "escrow-deposited", franchise-id: franchise-id, amount: amount, new-balance: new-balance})
      (ok new-balance)
    )
  )
)

;; Make royalty payment
(define-public (make-royalty-payment (franchise-id uint) (revenue-amount uint))
  (let
    (
      (agreement (unwrap! (map-get? franchise-agreements franchise-id) ERR_INVALID_FRANCHISE_ID))
      (royalty-amount (calculate-royalty-amount revenue-amount (get royalty-rate agreement)))
      (payment-id (+ (var-get payment-counter) u1))
    )
    ;; Validate caller is franchisee
    (asserts! (is-eq tx-sender (get franchisee agreement)) ERR_UNAUTHORIZED)
    
    ;; Validate agreement is active
    (asserts! (is-eq (get agreement-status agreement) STATUS_ACTIVE) ERR_AGREEMENT_NOT_ACTIVE)
    
    ;; Validate amounts
    (asserts! (> revenue-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> royalty-amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer royalty payment to franchisor
    (try! (stx-transfer? royalty-amount tx-sender (get franchisor agreement)))
    
    ;; Update agreement with payment info
    (map-set franchise-agreements
      franchise-id
      (merge agreement {
        last-payment-block: stacks-block-height,
        total-royalties-paid: (+ (get total-royalties-paid agreement) royalty-amount)
      })
    )
    
    ;; Record payment
    (map-set payment-history
      payment-id
      {
        franchise-id: franchise-id,
        payer: tx-sender,
        amount: royalty-amount,
        payment-type: PAYMENT_ROYALTY,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        status: STATUS_ACTIVE
      }
    )
    
    ;; Update payment counter
    (var-set payment-counter payment-id)
    
    (print {event: "royalty-paid", franchise-id: franchise-id, revenue: revenue-amount, royalty: royalty-amount})
    (ok royalty-amount)
  )
)

;; Release escrow funds
(define-public (release-escrow (franchise-id uint) (release-amount uint))
  (let
    (
      (agreement (unwrap! (map-get? franchise-agreements franchise-id) ERR_INVALID_FRANCHISE_ID))
      (current-balance (default-to u0 (map-get? escrow-balances franchise-id)))
      (payment-id (+ (var-get payment-counter) u1))
    )
    ;; Validate caller is franchisor
    (asserts! (is-eq tx-sender (get franchisor agreement)) ERR_UNAUTHORIZED)
    
    ;; Validate release amount
    (asserts! (> release-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= release-amount current-balance) ERR_INSUFFICIENT_FUNDS)
    
    ;; Transfer funds to franchisee
    (try! (as-contract (stx-transfer? release-amount tx-sender (get franchisee agreement))))
    
    ;; Update escrow balance
    (let
      (
        (new-balance (- current-balance release-amount))
      )
      (map-set escrow-balances franchise-id new-balance)
      
      ;; Record payment
      (map-set payment-history
        payment-id
        {
          franchise-id: franchise-id,
          payer: tx-sender,
          amount: release-amount,
          payment-type: PAYMENT_RELEASE,
          timestamp: stacks-block-height,
          block-height: stacks-block-height,
          status: STATUS_ACTIVE
        }
      )
      
      ;; Update payment counter
      (var-set payment-counter payment-id)
      
      ;; Update total escrow held
      (var-set total-escrow-held (- (var-get total-escrow-held) release-amount))
      
      ;; Mark agreement as completed if escrow is fully released
      (if (is-eq new-balance u0)
        (map-set franchise-agreements
          franchise-id
          (merge agreement {agreement-status: STATUS_COMPLETED})
        )
        true
      )
      
      (print {event: "escrow-released", franchise-id: franchise-id, amount: release-amount, remaining: new-balance})
      (ok new-balance)
    )
  )
)

;; Update agreement status
(define-public (update-agreement-status (franchise-id uint) (new-status uint))
  (let
    (
      (agreement (unwrap! (map-get? franchise-agreements franchise-id) ERR_INVALID_FRANCHISE_ID))
    )
    ;; Validate caller is franchisor
    (asserts! (is-eq tx-sender (get franchisor agreement)) ERR_UNAUTHORIZED)
    
    ;; Validate status
    (asserts! (<= new-status STATUS_CANCELLED) ERR_INVALID_STATUS)
    
    ;; Update agreement
    (map-set franchise-agreements
      franchise-id
      (merge agreement {agreement-status: new-status})
    )
    
    (print {event: "status-updated", franchise-id: franchise-id, new-status: new-status})
    (ok true)
  )
)

;; Read-only functions

;; Get franchise details
(define-read-only (get-franchise-details (franchise-id uint))
  (map-get? franchise-agreements franchise-id)
)

;; Get payment record
(define-read-only (get-payment-record (payment-id uint))
  (map-get? payment-history payment-id)
)

;; Get escrow balance
(define-read-only (get-escrow-balance (franchise-id uint))
  (default-to u0 (map-get? escrow-balances franchise-id))
)

;; Calculate royalty amount
(define-read-only (calculate-royalty (revenue-amount uint) (royalty-rate uint))
  (calculate-royalty-amount revenue-amount royalty-rate)
)

;; Get franchisee agreements
(define-read-only (get-franchisee-agreements (franchisee principal))
  (default-to (list) (map-get? franchisee-agreements franchisee))
)

;; Get franchisor agreements
(define-read-only (get-franchisor-agreements (franchisor principal))
  (default-to (list) (map-get? franchisor-agreements franchisor))
)

;; Get contract stats
(define-read-only (get-contract-stats)
  {
    total-franchises: (var-get franchise-counter),
    total-payments: (var-get payment-counter),
    total-escrow-held: (var-get total-escrow-held)
  }
)

;; Private helper functions

;; Calculate royalty amount based on rate (basis points)
(define-private (calculate-royalty-amount (revenue uint) (rate uint))
  (/ (* revenue rate) u10000)
)
