;; title: CarbonFlow
;; version: 1.0.0
;; summary: Continuous carbon credit streaming and real-time offset calculations
;; description: Enables automated climate impact tracking through carbon credit streams

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-stream-not-found (err u102))
(define-constant err-insufficient-credits (err u103))
(define-constant err-stream-already-exists (err u104))
(define-constant err-invalid-parameters (err u105))
(define-constant err-stream-inactive (err u106))

;; Conversion factor: 1 carbon credit = 1,000,000 micro-credits (for precision)
(define-constant micro-credit-factor u1000000)

;; data vars
(define-data-var stream-nonce uint u0)
(define-data-var total-credits-offset uint u0)

;; data maps
;; Stream configuration: maps stream-id to stream details
(define-map streams
    { stream-id: uint }
    {
        emitter: principal,
        rate-per-block: uint,  ;; micro-credits per block
        start-block: uint,
        end-block: uint,
        total-allocated: uint,  ;; total micro-credits allocated
        total-consumed: uint,   ;; total micro-credits consumed
        active: bool,
        metadata: (string-ascii 256)
    }
)

;; User carbon credit balances (in micro-credits)
(define-map credit-balances
    { user: principal }
    { balance: uint }
)

;; Offset records: track carbon offset transactions
(define-map offset-records
    { offset-id: uint }
    {
        user: principal,
        amount: uint,  ;; micro-credits
        block-height: uint,
        stream-id: uint,
        description: (string-ascii 256)
    }
)

(define-data-var offset-nonce uint u0)

;; Stream authorization: who can consume from a stream
(define-map stream-authorizations
    { stream-id: uint, user: principal }
    { authorized: bool }
)

;; read only functions

;; Get stream details
(define-read-only (get-stream (stream-id uint))
    (map-get? streams { stream-id: stream-id })
)

;; Get user's credit balance
(define-read-only (get-balance (user principal))
    (default-to { balance: u0 } (map-get? credit-balances { user: user }))
)

;; Calculate available credits from a stream at current block
(define-read-only (calculate-stream-credits (stream-id uint))
    (match (map-get? streams { stream-id: stream-id })
        stream-data
        (let
            (
                (current-block stacks-block-height)
                (elapsed-blocks (if (>= current-block (get start-block stream-data))
                                    (- current-block (get start-block stream-data))
                                    u0))
                (end-elapsed (if (> current-block (get end-block stream-data))
                                 (- (get end-block stream-data) (get start-block stream-data))
                                 elapsed-blocks))
                (accrued-credits (* (get rate-per-block stream-data) end-elapsed))
                (available-credits (if (<= accrued-credits (get total-allocated stream-data))
                                      accrued-credits
                                      (get total-allocated stream-data)))
                (remaining-credits (- available-credits (get total-consumed stream-data)))
            )
            (ok remaining-credits)
        )
        err-stream-not-found
    )
)

;; Get total credits offset globally
(define-read-only (get-total-offsets)
    (ok (var-get total-credits-offset))
)

;; Get offset record
(define-read-only (get-offset-record (offset-id uint))
    (map-get? offset-records { offset-id: offset-id })
)

;; Check if user is authorized for a stream
(define-read-only (is-authorized (stream-id uint) (user principal))
    (default-to { authorized: false }
        (map-get? stream-authorizations { stream-id: stream-id, user: user }))
)

;; Convert micro-credits to full credits (for display)
(define-read-only (micro-to-credits (micro-amount uint))
    (ok (/ micro-amount micro-credit-factor))
)

;; public functions

;; Create a new carbon credit stream
(define-public (create-stream
    (rate-per-block uint)
    (duration-blocks uint)
    (total-credits uint)
    (metadata (string-ascii 256)))
    (let
        (
            (stream-id (var-get stream-nonce))
            (start-block stacks-block-height)
            (end-block (+ start-block duration-blocks))
            (total-micro-credits (* total-credits micro-credit-factor))
        )
        ;; Validate parameters
        (asserts! (> rate-per-block u0) err-invalid-parameters)
        (asserts! (> duration-blocks u0) err-invalid-parameters)
        (asserts! (> total-credits u0) err-invalid-parameters)

        ;; Create the stream
        (map-set streams
            { stream-id: stream-id }
            {
                emitter: tx-sender,
                rate-per-block: rate-per-block,
                start-block: start-block,
                end-block: end-block,
                total-allocated: total-micro-credits,
                total-consumed: u0,
                active: true,
                metadata: metadata
            }
        )

        ;; Increment nonce
        (var-set stream-nonce (+ stream-id u1))

        (ok stream-id)
    )
)

;; Authorize a user to consume from a stream
(define-public (authorize-user (stream-id uint) (user principal))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-stream-not-found))
        )
        ;; Only stream emitter can authorize
        (asserts! (is-eq tx-sender (get emitter stream)) err-not-authorized)

        (map-set stream-authorizations
            { stream-id: stream-id, user: user }
            { authorized: true }
        )

        (ok true)
    )
)

;; Revoke user authorization
(define-public (revoke-authorization (stream-id uint) (user principal))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-stream-not-found))
        )
        ;; Only stream emitter can revoke
        (asserts! (is-eq tx-sender (get emitter stream)) err-not-authorized)

        (map-set stream-authorizations
            { stream-id: stream-id, user: user }
            { authorized: false }
        )

        (ok true)
    )
)

;; Claim credits from a stream
(define-public (claim-stream-credits (stream-id uint) (amount uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-stream-not-found))
            (available (unwrap! (calculate-stream-credits stream-id) err-stream-not-found))
            (current-balance (get balance (get-balance tx-sender)))
            (auth (get authorized (is-authorized stream-id tx-sender)))
        )
        ;; Check stream is active
        (asserts! (get active stream) err-stream-inactive)

        ;; Check authorization (emitter is always authorized)
        (asserts! (or (is-eq tx-sender (get emitter stream)) auth) err-not-authorized)

        ;; Check sufficient credits available
        (asserts! (<= amount available) err-insufficient-credits)

        ;; Update stream consumed amount
        (map-set streams
            { stream-id: stream-id }
            (merge stream { total-consumed: (+ (get total-consumed stream) amount) })
        )

        ;; Update user balance
        (map-set credit-balances
            { user: tx-sender }
            { balance: (+ current-balance amount) }
        )

        (ok amount)
    )
)

;; Record a carbon offset (consumes credits)
(define-public (record-offset
    (amount uint)
    (stream-id uint)
    (description (string-ascii 256)))
    (let
        (
            (offset-id (var-get offset-nonce))
            (current-balance (get balance (get-balance tx-sender)))
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-stream-not-found))
        )
        ;; Check sufficient balance
        (asserts! (>= current-balance amount) err-insufficient-credits)

        ;; Deduct from user balance
        (map-set credit-balances
            { user: tx-sender }
            { balance: (- current-balance amount) }
        )

        ;; Record the offset
        (map-set offset-records
            { offset-id: offset-id }
            {
                user: tx-sender,
                amount: amount,
                block-height: stacks-block-height,
                stream-id: stream-id,
                description: description
            }
        )

        ;; Update global offset counter
        (var-set total-credits-offset (+ (var-get total-credits-offset) amount))

        ;; Increment offset nonce
        (var-set offset-nonce (+ offset-id u1))

        (ok offset-id)
    )
)

;; Toggle stream active status (only emitter)
(define-public (toggle-stream-status (stream-id uint))
    (let
        (
            (stream (unwrap! (map-get? streams { stream-id: stream-id }) err-stream-not-found))
        )
        ;; Only emitter can toggle status
        (asserts! (is-eq tx-sender (get emitter stream)) err-not-authorized)

        (map-set streams
            { stream-id: stream-id }
            (merge stream { active: (not (get active stream)) })
        )

        (ok true)
    )
)

;; Direct credit transfer between users
(define-public (transfer-credits (amount uint) (recipient principal))
    (let
        (
            (sender-balance (get balance (get-balance tx-sender)))
            (recipient-balance (get balance (get-balance recipient)))
        )
        ;; Check sufficient balance
        (asserts! (>= sender-balance amount) err-insufficient-credits)
        (asserts! (> amount u0) err-invalid-parameters)

        ;; Update sender balance
        (map-set credit-balances
            { user: tx-sender }
            { balance: (- sender-balance amount) }
        )

        ;; Update recipient balance
        (map-set credit-balances
            { user: recipient }
            { balance: (+ recipient-balance amount) }
        )

        (ok true)
    )
)
