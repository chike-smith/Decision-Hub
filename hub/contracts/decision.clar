;; DecisionHub: A decentralized decision-making system
;; Constants
(define-constant ADMIN_ADDRESS tx-sender)
(define-constant ERROR_UNAUTHORIZED (err u100))
(define-constant ERROR_DUPLICATE_BALLOT (err u101))
(define-constant ERROR_MOTION_NOT_EXISTS (err u102))
(define-constant ERROR_POLLING_ENDED (err u103))
(define-constant ERROR_INVALID_SUBJECT (err u104))
(define-constant ERROR_INVALID_DETAILS (err u105))
(define-constant ERROR_INVALID_TIMESPAN (err u106))

;; Data maps
(define-map motions
  { motion-id: uint }
  { 
    subject: (string-ascii 50),
    details: (string-ascii 280),
    author: principal,
    support-count: uint,
    oppose-count: uint,
    deadline-block: uint
  }
)

(define-map ballots
  { participant: principal, motion-id: uint }
  { choice: bool }
)

;; Variables
(define-data-var motion-counter uint u0)

;; Read-only functions
(define-read-only (get-motion (motion-id uint))
  (map-get? motions { motion-id: motion-id })
)

(define-read-only (get-ballot (participant principal) (motion-id uint))
  (map-get? ballots { participant: participant, motion-id: motion-id })
)

(define-read-only (is-polling-active (motion-id uint))
  (let ((motion (unwrap! (get-motion motion-id) false)))
    (< block-height (get deadline-block motion))
  )
)

;; Private functions
(define-private (validate-text-length (text (string-ascii 280)) (minimum uint) (maximum uint))
  (let ((length (len text)))
    (and (>= length minimum) (<= length maximum))
  )
)

;; Public functions
(define-public (create-motion (subject (string-ascii 50)) (details (string-ascii 280)) (timespan uint))
  (let
    (
      (next-motion-id (+ (var-get motion-counter) u1))
      (deadline-block (+ block-height timespan))
    )
    ;; Input validation
    (asserts! (validate-text-length subject u1 u50) ERROR_INVALID_SUBJECT)
    (asserts! (validate-text-length details u1 u280) ERROR_INVALID_DETAILS)
    (asserts! (and (> timespan u0) (<= timespan u10000)) ERROR_INVALID_TIMESPAN)
    
    (map-set motions
      { motion-id: next-motion-id }
      {
        subject: subject,
        details: details,
        author: tx-sender,
        support-count: u0,
        oppose-count: u0,
        deadline-block: deadline-block
      }
    )
    (var-set motion-counter next-motion-id)
    (ok next-motion-id)
  )
)

(define-public (cast-ballot (motion-id uint) (choice-bool bool))
  (let
    (
      (motion (unwrap! (get-motion motion-id) ERROR_MOTION_NOT_EXISTS))
    )
    (asserts! (is-polling-active motion-id) ERROR_POLLING_ENDED)
    (asserts! (is-none (get-ballot tx-sender motion-id)) ERROR_DUPLICATE_BALLOT)
    
    (map-set ballots
      { participant: tx-sender, motion-id: motion-id }
      { choice: choice-bool }
    )
    
    (if choice-bool
      (map-set motions
        { motion-id: motion-id }
        (merge motion { support-count: (+ (get support-count motion) u1) })
      )
      (map-set motions
        { motion-id: motion-id }
        (merge motion { oppose-count: (+ (get oppose-count motion) u1) })
      )
    )
    (ok true)
  )
)

;; Admin functions
(define-public (end-polling (motion-id uint))
  (let
    (
      (motion (unwrap! (get-motion motion-id) ERROR_MOTION_NOT_EXISTS))
    )
    (asserts! (is-eq tx-sender ADMIN_ADDRESS) ERROR_UNAUTHORIZED)
    (asserts! (>= block-height (get deadline-block motion)) ERROR_POLLING_ENDED)
    
    (map-set motions
      { motion-id: motion-id }
      (merge motion { deadline-block: block-height })
    )
    (ok true)
  )
)