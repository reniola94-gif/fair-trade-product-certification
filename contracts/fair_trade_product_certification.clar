;; title: fair_trade_product_certification
;; version: 1.0.0
;; summary: Smart contract for Fair Trade Product Certification

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-ALREADY-CERTIFIED u409)
(define-constant ERR-INVALID-INPUT u400)
(define-constant ADMIN tx-sender)

(define-data-var total-certifications uint u0)
(define-data-var certification-fee uint u10000000)

(define-map products
  { product-id: uint }
  {
    name: (string-ascii 100),
    producer: principal,
    certification-status: (string-ascii 20),
    created-at: uint,
    verified-by: (optional principal)
  }
)

(define-map certifications
  { cert-id: uint }
  {
    product-id: uint,
    auditor: principal,
    audit-date: uint,
    compliance-score: uint,
    notes: (string-ascii 200)
  }
)

(define-map producer-products
  { producer: principal }
  { product-ids: (list 50 uint) }
)

(define-read-only (get-product (product-id uint))
  (map-get? products { product-id: product-id })
)

(define-read-only (get-certification (cert-id uint))
  (map-get? certifications { cert-id: cert-id })
)

(define-read-only (get-total-certifications)
  (ok (var-get total-certifications))
)

(define-public (register-product (product-id uint) (name (string-ascii 100)))
  (begin
    (asserts! (> (len name) u0) (err ERR-INVALID-INPUT))
    (asserts! (is-none (map-get? products { product-id: product-id })) (err ERR-ALREADY-CERTIFIED))
    (map-set products
      { product-id: product-id }
      {
        name: name,
        producer: tx-sender,
        certification-status: "pending",
        created-at: burn-block-height,
        verified-by: none
      }
    )
    (ok product-id)
  )
)

(define-public (submit-audit (product-id uint) (cert-id uint) (score uint) (notes (string-ascii 200)))
  (let ((product (map-get? products { product-id: product-id })))
    (asserts! (is-some product) (err ERR-NOT-FOUND))
    (asserts! (<= score u100) (err ERR-INVALID-INPUT))
    (map-set certifications
      { cert-id: cert-id }
      {
        product-id: product-id,
        auditor: tx-sender,
        audit-date: burn-block-height,
        compliance-score: score,
        notes: notes
      }
    )
    (var-set total-certifications (+ (var-get total-certifications) u1))
    (ok cert-id)
  )
)

(define-public (approve-certification (product-id uint) (score uint))
  (let ((product (map-get? products { product-id: product-id })))
    (asserts! (is-some product) (err ERR-NOT-FOUND))
    (asserts! (>= score u70) (err ERR-INVALID-INPUT))
    (map-set products
      { product-id: product-id }
      (merge (unwrap! product (err ERR-NOT-FOUND))
        {
          certification-status: "certified",
          verified-by: (some tx-sender)
        }
      )
    )
    (ok true)
  )
)

(define-public (revoke-certification (product-id uint))
  (let ((product (map-get? products { product-id: product-id })))
    (asserts! (is-some product) (err ERR-NOT-FOUND))
    (asserts! (is-eq tx-sender ADMIN) (err ERR-UNAUTHORIZED))
    (map-set products
      { product-id: product-id }
      (merge (unwrap! product (err ERR-NOT-FOUND))
        { certification-status: "revoked" }
      )
    )
    (ok true)
  )
)

(define-public (set-certification-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender ADMIN) (err ERR-UNAUTHORIZED))
    (var-set certification-fee new-fee)
    (ok new-fee)
  )
)
