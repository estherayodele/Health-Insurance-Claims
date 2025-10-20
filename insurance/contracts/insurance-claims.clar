;; Health Insurance Claim Processing Smart Contract
;; Robust implementation with comprehensive features

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-CLAIM (err u400))
(define-constant ERR-CLAIM-NOT-FOUND (err u404))
(define-constant ERR-INVALID-AMOUNT (err u402))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u403))
(define-constant ERR-INSUFFICIENT-BALANCE (err u405))
(define-constant ERR-INVALID-PRINCIPAL (err u406))

;; Claim Status Enum
(define-constant STATUS-PENDING u0)
(define-constant STATUS-APPROVED u1)
(define-constant STATUS-REJECTED u2)
(define-constant STATUS-PAID u3)

;; Data Structures
(define-map claims
  { claim-id: uint }
  {
    patient: principal,
    provider: principal,
    amount: uint,
    status: uint,
    description: (string-ascii 256),
    created-at: uint,
    processed-at: uint,
    evidence-hash: (buff 32)
  }
)

(define-map claim-counter
  { key: bool }
  { count: uint }
)

(define-map insurer-balance
  { insurer: principal }
  { balance: uint }
)

(define-map patient-claims
  { patient: principal }
  { claim-ids: (list 100 uint) }
)

(define-map approved-insurers
  { insurer: principal }
  { approved: bool }
)

;; Initialize claim counter
(define-private (get-next-claim-id)
  (let ((current (default-to { count: u0 } (map-get? claim-counter { key: true }))))
    (begin
      (map-set claim-counter { key: true } { count: (+ (get count current) u1) })
      (get count current)
    )
  )
)

;; Register insurer (owner only)
(define-public (register-insurer (insurer principal) (initial-balance uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> initial-balance u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq insurer (as-contract tx-sender))) ERR-INVALID-PRINCIPAL)
    (map-set approved-insurers { insurer: insurer } { approved: true })
    (map-set insurer-balance { insurer: insurer } { balance: initial-balance })
    (ok true)
  )
)

;; Submit insurance claim
(define-public (submit-claim
  (provider principal)
  (amount uint)
  (description (string-ascii 256))
  (evidence-hash (buff 32))
)
  (let ((claim-id (get-next-claim-id)))
    (begin
      (asserts! (> amount u0) ERR-INVALID-AMOUNT)
      (asserts! (> (len description) u0) ERR-INVALID-CLAIM)
      (asserts! (not (is-eq provider (as-contract tx-sender))) ERR-INVALID-PRINCIPAL)
      (asserts! (> (len evidence-hash) u0) ERR-INVALID-CLAIM)
      (map-set claims
        { claim-id: claim-id }
        {
          patient: tx-sender,
          provider: provider,
          amount: amount,
          status: STATUS-PENDING,
          description: description,
          created-at: block-height,
          processed-at: u0,
          evidence-hash: evidence-hash
        }
      )
      (let ((existing (default-to { claim-ids: (list) } (map-get? patient-claims { patient: tx-sender }))))
        (map-set patient-claims
          { patient: tx-sender }
          { claim-ids: (unwrap! (as-max-len? (append (get claim-ids existing) claim-id) u100) ERR-INVALID-CLAIM) }
        )
      )
      (ok claim-id)
    )
  )
)

;; Approve claim (insurer only)
(define-public (approve-claim (claim-id uint) (insurer principal))
  (let ((claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (> claim-id u0) ERR-INVALID-CLAIM)
      (asserts! (not (is-eq insurer (as-contract tx-sender))) ERR-INVALID-PRINCIPAL)
      (asserts! (is-eq tx-sender insurer) ERR-UNAUTHORIZED)
      (asserts! (default-to false (get approved (map-get? approved-insurers { insurer: insurer }))) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status claim) STATUS-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
      (let ((insurer-bal (unwrap! (map-get? insurer-balance { insurer: insurer }) ERR-INSUFFICIENT-BALANCE)))
        (begin
          (asserts! (>= (get balance insurer-bal) (get amount claim)) ERR-INSUFFICIENT-BALANCE)
          (map-set claims
            { claim-id: claim-id }
            (merge claim { status: STATUS-APPROVED, processed-at: block-height })
          )
          (map-set insurer-balance
            { insurer: insurer }
            { balance: (- (get balance insurer-bal) (get amount claim)) }
          )
          (ok true)
        )
      )
    )
  )
)

;; Reject claim (insurer only)
(define-public (reject-claim (claim-id uint) (insurer principal))
  (let ((claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (> claim-id u0) ERR-INVALID-CLAIM)
      (asserts! (not (is-eq insurer (as-contract tx-sender))) ERR-INVALID-PRINCIPAL)
      (asserts! (is-eq tx-sender insurer) ERR-UNAUTHORIZED)
      (asserts! (default-to false (get approved (map-get? approved-insurers { insurer: insurer }))) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status claim) STATUS-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
      (map-set claims
        { claim-id: claim-id }
        (merge claim { status: STATUS-REJECTED, processed-at: block-height })
      )
      (ok true)
    )
  )
)

;; Mark claim as paid
(define-public (mark-claim-paid (claim-id uint))
  (let ((claim (unwrap! (map-get? claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (begin
      (asserts! (> claim-id u0) ERR-INVALID-CLAIM)
      (asserts! (is-eq tx-sender (get patient claim)) ERR-UNAUTHORIZED)
      (asserts! (is-eq (get status claim) STATUS-APPROVED) ERR-INVALID-CLAIM)
      (map-set claims
        { claim-id: claim-id }
        (merge claim { status: STATUS-PAID })
      )
      (ok true)
    )
  )
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id })
)

;; Get patient claims
(define-read-only (get-patient-claims (patient principal))
  (map-get? patient-claims { patient: patient })
)

;; Get insurer balance
(define-read-only (get-insurer-balance (insurer principal))
  (map-get? insurer-balance { insurer: insurer })
)

;; Get claim status
(define-read-only (get-claim-status (claim-id uint))
  (let ((claim (map-get? claims { claim-id: claim-id })))
    (match claim
      claim-data (ok (get status claim-data))
      ERR-CLAIM-NOT-FOUND
    )
  )
)

;; Add funds to insurer
(define-public (add-insurer-funds (insurer principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq insurer (as-contract tx-sender))) ERR-INVALID-PRINCIPAL)
    (asserts! (default-to false (get approved (map-get? approved-insurers { insurer: insurer }))) ERR-UNAUTHORIZED)
    (let ((current (unwrap! (map-get? insurer-balance { insurer: insurer }) ERR-INSUFFICIENT-BALANCE)))
      (begin
        (map-set insurer-balance
          { insurer: insurer }
          { balance: (+ (get balance current) amount) }
        )
        (ok true)
      )
    )
  )
)

;; Get total claims for patient
(define-read-only (get-patient-claim-count (patient principal))
  (let ((patient-data (map-get? patient-claims { patient: patient })))
    (match patient-data
      data (ok (len (get claim-ids data)))
      (ok u0)
    )
  )
)
