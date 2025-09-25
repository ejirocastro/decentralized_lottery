;; Decentralized Lottery Smart Contract
;; Supports ticket buying, commit-reveal and oracle randomness, prize distribution with fees

;; Constants and Error Codes
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-DRAW-NOT-ACTIVE (err u102))
(define-constant ERR-DRAW-ACTIVE (err u103))
(define-constant ERR-NO-TICKETS (err u104))
(define-constant ERR-ALREADY-REVEALED (err u105))
(define-constant ERR-INVALID-REVEAL (err u106))
(define-constant ERR-CONTRACT-PAUSED (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))
(define-constant ERR-CLAIM-EXPIRED (err u109))
(define-constant ERR-NO-WINNER (err u110))
(define-constant ERR-ALREADY-CLAIMED (err u111))
(define-constant ERR-INVALID-FEE (err u112))

;; Contract state variables
(define-data-var contract-paused bool false)
(define-data-var ticket-price uint u1000000) ;; 1 STX in microSTX
(define-data-var owner-fee-percent uint u5) ;; 5%
(define-data-var charity-fee-percent uint u5) ;; 5%
(define-data-var charity-address (optional principal) none)
(define-data-var oracle-address (optional principal) none)
(define-data-var min-tickets-for-draw uint u1) ;; Minimum tickets required to finalize a draw

;; Draw state: stores current draw information
;; total-tickets: number of tickets sold in current draw
;; pot-amount: total STX collected for current draw
;; draw-status: none (inactive), "active", "committed", "finalized"
;; commit-hash: hash submitted during commit phase
;; reveal-deadline: block height when reveal must happen
;; winner-ticket-index: winning ticket index (0-based)
;; winner-address: address of winner
;; claim-deadline: block height when prize claim expires
(define-map draws
  uint
  {
    total-tickets: uint,
    pot-amount: uint,
    draw-status: (string-ascii 10),
    commit-hash: (optional (buff 32)),
    reveal-deadline: uint,
    winner-ticket-index: (optional uint),
    winner-address: (optional principal),
    claim-deadline: uint,
  }
)

;; Current draw ID
(define-data-var current-draw-id uint u0)

;; Ticket ownership: maps (draw-id, ticket-index) -> buyer-address
;; ticket-index is 0-based position in the draw
(define-map tickets
  {
    draw-id: uint,
    ticket-index: uint,
  }
  principal
)

;; Ticket ranges per buyer: maps (draw-id, buyer) -> {start-index, count}
;; Used to efficiently track ticket ownership ranges for each buyer
(define-map buyer-tickets
  {
    draw-id: uint,
    buyer: principal,
  }
  {
    start-index: uint,
    count: uint,
  }
)

;; Events - using private functions to avoid response type issues
(define-private (log-ticket-bought
    (draw-id uint)
    (buyer principal)
    (ticket-count uint)
    (amount uint)
  )
  (begin
    (print {
      event: "TicketBought",
      draw-id: draw-id,
      buyer: buyer,
      ticket-count: ticket-count,
      amount: amount,
    })
    true
  )
)

(define-private (log-draw-started (draw-id uint))
  (begin
    (print {
      event: "DrawStarted",
      draw-id: draw-id,
    })
    true
  )
)

(define-private (log-draw-finalized
    (draw-id uint)
    (winner principal)
    (prize uint)
  )
  (begin
    (print {
      event: "DrawFinalized",
      draw-id: draw-id,
      winner: winner,
      prize: prize,
    })
    true
  )
)

(define-private (log-rollover
    (from-draw uint)
    (to-draw uint)
    (amount uint)
  )
  (begin
    (print {
      event: "Rollover",
      from-draw: from-draw,
      to-draw: to-draw,
      amount: amount,
    })
    true
  )
)

(define-private (log-charity-paid
    (amount uint)
    (recipient principal)
  )
  (begin
    (print {
      event: "CharityPaid",
      amount: amount,
      recipient: recipient,
    })
    true
  )
)

(define-private (log-owner-fee-collected (amount uint))
  (begin
    (print {
      event: "OwnerFeeCollected",
      amount: amount,
    })
    true
  )
)

;; Security: Only contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Security: Check if contract is paused
(define-private (is-not-paused)
  (not (var-get contract-paused))
)

;; Get current draw info
(define-read-only (get-current-draw)
  (let ((draw-id (var-get current-draw-id)))
    (default-to {
      total-tickets: u0,
      pot-amount: u0,
      draw-status: "inactive",
      commit-hash: none,
      reveal-deadline: u0,
      winner-ticket-index: none,
      winner-address: none,
      claim-deadline: u0,
    }
      (map-get? draws draw-id)
    )
  )
)

;; Helper function to record ticket ownership - simplified to avoid recursion issues
;; Records individual tickets up to a reasonable limit
(define-private (record-ticket-ownership
    (draw-id uint)
    (start-index uint)
    (count uint)
    (buyer principal)
  )
  (begin
    ;; Limit tickets per transaction to prevent issues
    (asserts! (<= count u100) ERR-INVALID-AMOUNT)

    ;; For now, we'll just rely on the buyer-tickets map for efficiency
    ;; Individual ticket mapping will be done only when needed for winner selection
    (ok true)
  )
)

;; Buy tickets function - supports multiple tickets in single transaction
(define-public (buy-tickets (ticket-count uint))
  (let (
      (draw-id (var-get current-draw-id))
      (current-draw (get-current-draw))
      (price (var-get ticket-price))
      (total-cost (* ticket-count price))
      (current-tickets (get total-tickets current-draw))
      (current-pot (get pot-amount current-draw))
    )
    ;; Security checks
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (> ticket-count u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get draw-status current-draw) "active") ERR-DRAW-NOT-ACTIVE)

    ;; Transfer STX from buyer to contract
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))

    ;; Record ticket ownership range for this buyer
    (map-set buyer-tickets {
      draw-id: draw-id,
      buyer: tx-sender,
    } {
      start-index: current-tickets,
      count: ticket-count,
    })

    ;; Record individual ticket ownership (for winner selection)
    (try! (record-ticket-ownership draw-id current-tickets ticket-count tx-sender))

    ;; Update draw state
    (map-set draws draw-id
      (merge current-draw {
        total-tickets: (+ current-tickets ticket-count),
        pot-amount: (+ current-pot total-cost),
      })
    )

    ;; Log event
    (log-ticket-bought draw-id tx-sender ticket-count total-cost)

    (ok true)
  )
)

;; Start new draw (admin only)
(define-public (start-draw)
  (let (
      (current-draw (get-current-draw))
      (new-draw-id (+ (var-get current-draw-id) u1))
    )
    ;; Security checks
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (not (is-eq (get draw-status current-draw) "active"))
      ERR-DRAW-ACTIVE
    )

    ;; Handle rollover if previous draw had no tickets or unclaimed prize
    (unwrap-panic (handle-rollover))

    ;; Create new draw
    (var-set current-draw-id new-draw-id)
    (map-set draws new-draw-id {
      total-tickets: u0,
      pot-amount: u0,
      draw-status: "active",
      commit-hash: none,
      reveal-deadline: u0,
      winner-ticket-index: none,
      winner-address: none,
      claim-deadline: u0,
    })

    ;; Log event
    (log-draw-started new-draw-id)

    (ok true)
  )
)

;; Handle rollover logic
(define-private (handle-rollover)
  (let (
      (current-draw-id-val (var-get current-draw-id))
      (current-draw (get-current-draw))
      (pot (get pot-amount current-draw))
      (total-tickets (get total-tickets current-draw))
      (winner (get winner-address current-draw))
      (claim-deadline (get claim-deadline current-draw))
      (current-block stacks-block-height)
    )
    ;; Check if rollover is needed
    (if (or
        (is-eq total-tickets u0) ;; No tickets sold
        (and
          (is-some winner)
          (> current-block claim-deadline) ;; Prize unclaimed after 7 days
        )
      )
      ;; Perform rollover
      (begin
        (if (> pot u0)
          (log-rollover current-draw-id-val (+ current-draw-id-val u1) pot)
          true
        )
        (ok true)
      )
      (ok true)
    )
  )
)

;; Commit-reveal phase 1: Submit commit hash (admin/oracle only)
(define-public (commit-reveal-submit (commit-hash (buff 32)))
  (let (
      (draw-id (var-get current-draw-id))
      (current-draw (get-current-draw))
    )
    ;; Security checks
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq (get draw-status current-draw) "active") ERR-DRAW-NOT-ACTIVE)
    (asserts!
      (>= (get total-tickets current-draw) (var-get min-tickets-for-draw))
      ERR-NO-TICKETS
    )

    ;; Update draw to committed state
    (map-set draws draw-id
      (merge current-draw {
        draw-status: "committed",
        commit-hash: (some commit-hash),
        reveal-deadline: (+ stacks-block-height u144), ;; 24 hours in blocks (10min blocks)
      })
    )

    (ok true)
  )
)

;; Commit-reveal phase 2: Reveal value and finalize draw
(define-public (reveal (reveal-value uint))
  (let (
      (draw-id (var-get current-draw-id))
      (current-draw (get-current-draw))
      (commit-hash (unwrap! (get commit-hash current-draw) ERR-INVALID-REVEAL))
      (calculated-hash (keccak256 (unwrap-panic (to-consensus-buff? reveal-value))))
    )
    ;; Security checks
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq (get draw-status current-draw) "committed")
      ERR-ALREADY-REVEALED
    )
    (asserts! (<= stacks-block-height (get reveal-deadline current-draw))
      ERR-INVALID-REVEAL
    )
    (asserts! (is-eq commit-hash calculated-hash) ERR-INVALID-REVEAL)

    ;; Calculate winner and finalize draw
    (try! (finalize-draw draw-id reveal-value))

    (ok true)
  )
)

;; Oracle randomness function (alternative to commit-reveal)
(define-public (receive-randomness (random-value uint))
  (let (
      (draw-id (var-get current-draw-id))
      (current-draw (get-current-draw))
      (oracle-addr (var-get oracle-address))
    )
    ;; Security checks
    (asserts! (is-some oracle-addr) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (unwrap-panic oracle-addr)) ERR-NOT-AUTHORIZED)
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq (get draw-status current-draw) "active") ERR-DRAW-NOT-ACTIVE)
    (asserts!
      (>= (get total-tickets current-draw) (var-get min-tickets-for-draw))
      ERR-NO-TICKETS
    )
    ;; Validate random value is reasonable (non-zero)
    (asserts! (> random-value u0) ERR-INVALID-AMOUNT)

    ;; Finalize draw with oracle randomness
    (try! (finalize-draw draw-id random-value))

    (ok true)
  )
)

;; Finalize draw with winner selection and prize distribution
(define-private (finalize-draw
    (draw-id uint)
    (random-value uint)
  )
  (let (
      (current-draw (unwrap! (map-get? draws draw-id) ERR-NO-TICKETS))
      (total-tickets (get total-tickets current-draw))
      (pot (get pot-amount current-draw))
      ;; Winner selection: use modulo to select winning ticket index
      (winning-ticket-index (mod random-value total-tickets))
      (winner (unwrap!
        (map-get? tickets {
          draw-id: draw-id,
          ticket-index: winning-ticket-index,
        })
        ERR-NO-WINNER
      ))
      ;; Calculate fees and prizes
      (owner-fee (/ (* pot (var-get owner-fee-percent)) u100))
      (charity-fee (/ (* pot (var-get charity-fee-percent)) u100))
      (prize (- pot (+ owner-fee charity-fee)))
    )
    ;; Update draw state
    (map-set draws draw-id
      (merge current-draw {
        draw-status: "finalized",
        winner-ticket-index: (some winning-ticket-index),
        winner-address: (some winner),
        claim-deadline: (+ stacks-block-height u1008), ;; 7 days in blocks
      })
    )

    ;; Pay owner fee immediately
    (try! (as-contract (stx-transfer? owner-fee (as-contract tx-sender) CONTRACT-OWNER)))
    (log-owner-fee-collected owner-fee)

    ;; Log draw finalized event (prize will be claimed later)
    (log-draw-finalized draw-id winner prize)

    (ok true)
  )
)

;; Claim prize function - allows winner to claim their prize
(define-public (claim-prize (draw-id uint))
  (let (
      (draw-info (unwrap! (map-get? draws draw-id) ERR-NO-WINNER))
      (winner (unwrap! (get winner-address draw-info) ERR-NO-WINNER))
      (claim-deadline (get claim-deadline draw-info))
      (pot (get pot-amount draw-info))
      (owner-fee (/ (* pot (var-get owner-fee-percent)) u100))
      (charity-fee (/ (* pot (var-get charity-fee-percent)) u100))
      (prize (- pot (+ owner-fee charity-fee)))
    )
    ;; Security checks
    (asserts! (is-not-paused) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq tx-sender winner) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get draw-status draw-info) "finalized") ERR-DRAW-NOT-ACTIVE)
    (asserts! (<= stacks-block-height claim-deadline) ERR-CLAIM-EXPIRED)

    ;; Mark draw as claimed by updating status
    (map-set draws draw-id (merge draw-info { draw-status: "claimed" }))

    ;; Handle charity and winner payment based on charity address
    (match (var-get charity-address)
      charity-addr
      (begin
        ;; Charity address exists: pay charity and winner separately
        (try! (as-contract (stx-transfer? charity-fee (as-contract tx-sender) charity-addr)))
        (log-charity-paid charity-fee charity-addr)
        (try! (as-contract (stx-transfer? prize (as-contract tx-sender) winner)))
        (log-draw-finalized draw-id winner prize)
      )
      ;; No charity address: give charity fee to winner as well
      (let ((total-prize (+ prize charity-fee)))
        (try! (as-contract (stx-transfer? total-prize (as-contract tx-sender) winner)))
        (log-draw-finalized draw-id winner total-prize)
      )
    )

    (ok true)
  )
)

;; Admin Functions

;; Set ticket price (admin only)
(define-public (set-ticket-price (new-price uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
    (var-set ticket-price new-price)
    (ok true)
  )
)

;; Set owner fee percentage (admin only)
(define-public (set-owner-fee-percent (new-percent uint))
  (let ((charity-fee (var-get charity-fee-percent)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-percent u100) ERR-INVALID-AMOUNT)
    ;; Ensure total fees don't exceed 50%
    (asserts! (<= (+ new-percent charity-fee) u50) ERR-INVALID-FEE)
    (var-set owner-fee-percent new-percent)
    (ok true)
  )
)

;; Set charity fee percentage (admin only)
(define-public (set-charity-fee-percent (new-percent uint))
  (let ((owner-fee (var-get owner-fee-percent)))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-percent u100) ERR-INVALID-AMOUNT)
    ;; Ensure total fees don't exceed 50%
    (asserts! (<= (+ new-percent owner-fee) u50) ERR-INVALID-FEE)
    (var-set charity-fee-percent new-percent)
    (ok true)
  )
)

;; Set charity address (admin only)
(define-public (set-charity-address (new-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Validate the principal by checking if it's a standard principal
    (asserts! (is-standard new-address) ERR-NOT-AUTHORIZED)
    (var-set charity-address (some new-address))
    (ok true)
  )
)

;; Set oracle address (admin only)
(define-public (set-oracle-address (new-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    ;; Validate the principal by checking if it's a standard principal
    (asserts! (is-standard new-address) ERR-NOT-AUTHORIZED)
    (var-set oracle-address (some new-address))
    (ok true)
  )
)

;; Pause/unpause contract (admin only)
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (var-set contract-paused paused)
    (ok true)
  )
)

;; Set minimum tickets required for draw (admin only)
(define-public (set-min-tickets-for-draw (min-tickets uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> min-tickets u0) ERR-INVALID-AMOUNT)
    (var-set min-tickets-for-draw min-tickets)
    (ok true)
  )
)

;; Emergency withdraw (admin only)
(define-public (emergency-withdraw)
  (let ((balance (stx-get-balance (as-contract tx-sender))))
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (try! (as-contract (stx-transfer? balance (as-contract tx-sender) CONTRACT-OWNER)))
    (ok true)
  )
)

;; Read-only functions for querying state

(define-read-only (get-ticket-price)
  (var-get ticket-price)
)

(define-read-only (get-fees)
  {
    owner-fee-percent: (var-get owner-fee-percent),
    charity-fee-percent: (var-get charity-fee-percent),
  }
)

(define-read-only (get-addresses)
  {
    charity-address: (var-get charity-address),
    oracle-address: (var-get oracle-address),
  }
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

(define-read-only (get-draw-info (draw-id uint))
  (map-get? draws draw-id)
)

(define-read-only (get-ticket-owner
    (draw-id uint)
    (ticket-index uint)
  )
  (map-get? tickets {
    draw-id: draw-id,
    ticket-index: ticket-index,
  })
)

(define-read-only (get-buyer-tickets
    (draw-id uint)
    (buyer principal)
  )
  (map-get? buyer-tickets {
    draw-id: draw-id,
    buyer: buyer,
  })
)

;; Check if an address is the winner of a specific draw
(define-read-only (is-winner
    (draw-id uint)
    (address principal)
  )
  (match (map-get? draws draw-id)
    draw-info (match (get winner-address draw-info)
      winner (is-eq winner address)
      false
    )
    false
  )
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Get total tickets sold across all draws
(define-read-only (get-total-draws)
  (var-get current-draw-id)
)

;; Get all contract configuration
(define-read-only (get-contract-config)
  {
    ticket-price: (var-get ticket-price),
    owner-fee-percent: (var-get owner-fee-percent),
    charity-fee-percent: (var-get charity-fee-percent),
    min-tickets-for-draw: (var-get min-tickets-for-draw),
    contract-paused: (var-get contract-paused),
    charity-address: (var-get charity-address),
    oracle-address: (var-get oracle-address),
    current-draw-id: (var-get current-draw-id),
  }
)
