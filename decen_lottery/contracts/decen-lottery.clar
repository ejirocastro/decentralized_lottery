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
