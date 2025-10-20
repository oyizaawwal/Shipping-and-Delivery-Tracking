;; Shipping and Delivery Tracking Smart Contract
;; A comprehensive system for managing shipments with multi-party verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-carrier (err u105))
(define-constant err-shipment-completed (err u106))
(define-constant err-invalid-rating (err u107))

;; Shipment Status Types
(define-constant status-created u0)
(define-constant status-picked-up u1)
(define-constant status-in-transit u2)
(define-constant status-out-for-delivery u3)
(define-constant status-delivered u4)
(define-constant status-failed u5)

;; Data Variables
(define-data-var shipment-nonce uint u0)
(define-data-var total-shipments uint u0)

;; Data Maps
(define-map shipments
  uint
  {
    sender: principal,
    recipient: principal,
    carrier: principal,
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    status: uint,
    created-at: uint,
    updated-at: uint,
    delivered-at: (optional uint),
    tracking-number: (string-ascii 50),
    weight: uint,
    declared-value: uint,
    is-insured: bool
  }
)

(define-map shipment-locations
  uint
  (list 20 {location: (string-ascii 100), timestamp: uint, note: (string-ascii 200)})
)

(define-map authorized-carriers principal bool)

(define-map carrier-ratings
  principal
  {total-deliveries: uint, total-rating: uint, rating-count: uint}
)

(define-map shipment-signatures
  uint
  {recipient-signature: (optional (string-ascii 100)), proof-of-delivery: (optional (string-ascii 200))}
)

;; Read-only functions
(define-read-only (get-shipment (shipment-id uint))
  (map-get? shipments shipment-id)
)

(define-read-only (get-shipment-locations (shipment-id uint))
  (default-to (list) (map-get? shipment-locations shipment-id))
)

(define-read-only (get-carrier-rating (carrier principal))
  (match (map-get? carrier-ratings carrier)
    rating-data (ok {
      average-rating: (if (> (get rating-count rating-data) u0)
        (/ (get total-rating rating-data) (get rating-count rating-data))
        u0),
      total-deliveries: (get total-deliveries rating-data)
    })
    (ok {average-rating: u0, total-deliveries: u0})
  )
)

(define-read-only (is-authorized-carrier (carrier principal))
  (default-to false (map-get? authorized-carriers carrier))
)

(define-read-only (get-total-shipments)
  (ok (var-get total-shipments))
)

(define-read-only (get-shipment-signature (shipment-id uint))
  (map-get? shipment-signatures shipment-id)
)

;; Private functions
(define-private (is-valid-status-transition (current-status uint) (new-status uint))
  (or
    (and (is-eq current-status status-created) (is-eq new-status status-picked-up))
    (and (is-eq current-status status-picked-up) (is-eq new-status status-in-transit))
    (and (is-eq current-status status-in-transit) (is-eq new-status status-out-for-delivery))
    (and (is-eq current-status status-out-for-delivery) (is-eq new-status status-delivered))
    (is-eq new-status status-failed)
  )
)

;; Public functions
(define-public (authorize-carrier (carrier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-carriers carrier true))
  )
)

(define-public (revoke-carrier (carrier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-carriers carrier))
  )
)

(define-public (create-shipment 
  (recipient principal)
  (carrier principal)
  (origin (string-ascii 100))
  (destination (string-ascii 100))
  (tracking-number (string-ascii 50))
  (weight uint)
  (declared-value uint)
  (is-insured bool))
  (let
    (
      (shipment-id (+ (var-get shipment-nonce) u1))
      (current-time block-height)
    )
    (asserts! (is-authorized-carrier carrier) err-invalid-carrier)
    (map-set shipments shipment-id {
      sender: tx-sender,
      recipient: recipient,
      carrier: carrier,
      origin: origin,
      destination: destination,
      status: status-created,
      created-at: current-time,
      updated-at: current-time,
      delivered-at: none,
      tracking-number: tracking-number,
      weight: weight,
      declared-value: declared-value,
      is-insured: is-insured
    })
    (map-set shipment-locations shipment-id 
      (list {location: origin, timestamp: current-time, note: "Shipment created"})
    )
    (var-set shipment-nonce shipment-id)
    (var-set total-shipments (+ (var-get total-shipments) u1))
    (ok shipment-id)
  )
)

(define-public (update-shipment-status 
  (shipment-id uint)
  (new-status uint)
  (location (string-ascii 100))
  (note (string-ascii 200)))
  (let
    (
      (shipment (unwrap! (map-get? shipments shipment-id) err-not-found))
      (current-locations (default-to (list) (map-get? shipment-locations shipment-id)))
    )
    (asserts! (is-eq tx-sender (get carrier shipment)) err-unauthorized)
    (asserts! (< (get status shipment) status-delivered) err-shipment-completed)
    (asserts! (is-valid-status-transition (get status shipment) new-status) err-invalid-status)
    (map-set shipments shipment-id
      (merge shipment {
        status: new-status,
        updated-at: block-height,
        delivered-at: (if (is-eq new-status status-delivered) (some block-height) (get delivered-at shipment))
      })
    )
    (map-set shipment-locations shipment-id
      (unwrap-panic (as-max-len? 
        (append current-locations {location: location, timestamp: block-height, note: note})
        u20
      ))
    )
    (ok true)
  )
)

(define-public (confirm-delivery 
  (shipment-id uint)
  (signature (string-ascii 100))
  (proof (string-ascii 200)))
  (let
    (
      (shipment (unwrap! (map-get? shipments shipment-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get recipient shipment)) err-unauthorized)
    (asserts! (is-eq (get status shipment) status-delivered) err-invalid-status)
    (map-set shipment-signatures shipment-id {
      recipient-signature: (some signature),
      proof-of-delivery: (some proof)
    })
    (ok true)
  )
)

(define-public (rate-carrier (shipment-id uint) (rating uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments shipment-id) err-not-found))
      (carrier (get carrier shipment))
      (carrier-data (default-to 
        {total-deliveries: u0, total-rating: u0, rating-count: u0}
        (map-get? carrier-ratings carrier)
      ))
    )
    (asserts! (is-eq tx-sender (get recipient shipment)) err-unauthorized)
    (asserts! (is-eq (get status shipment) status-delivered) err-invalid-status)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (map-set carrier-ratings carrier {
      total-deliveries: (+ (get total-deliveries carrier-data) u1),
      total-rating: (+ (get total-rating carrier-data) rating),
      rating-count: (+ (get rating-count carrier-data) u1)
    })
    (ok true)
  )
)

(define-public (report-issue 
  (shipment-id uint)
  (issue-location (string-ascii 100))
  (issue-note (string-ascii 200)))
  (let
    (
      (shipment (unwrap! (map-get? shipments shipment-id) err-not-found))
      (current-locations (default-to (list) (map-get? shipment-locations shipment-id)))
    )
    (asserts! 
      (or (is-eq tx-sender (get sender shipment)) 
          (is-eq tx-sender (get recipient shipment))
          (is-eq tx-sender (get carrier shipment)))
      err-unauthorized
    )
    (map-set shipment-locations shipment-id
      (unwrap-panic (as-max-len?
        (append current-locations {location: issue-location, timestamp: block-height, note: issue-note})
        u20
      ))
    )
    (ok true)
  )
)