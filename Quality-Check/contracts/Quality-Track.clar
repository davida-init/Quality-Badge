;; Supplier Quality Verification Smart Contract V2
;; This contract manages supplier registration, quality assessments, and verification processes

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_SUPPLIER_NOT_FOUND (err u101))
(define-constant ERR_SUPPLIER_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_SCORE (err u103))
(define-constant ERR_ASSESSMENT_NOT_FOUND (err u104))
(define-constant ERR_SUPPLIER_SUSPENDED (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_INSUFFICIENT_ASSESSMENTS (err u107))
(define-constant ERR_CERTIFICATION_EXPIRED (err u108))
(define-constant ERR_INVALID_INPUT (err u109))
(define-constant ERR_INVALID_PRINCIPAL (err u110))

;; Data Variables
(define-data-var next-supplier-id uint u1)
(define-data-var next-assessment-id uint u1)
(define-data-var min-score-for-certification uint u80)
(define-data-var certification-validity-period uint u8760) ;; blocks (~6 months)

;; Data Maps
(define-map suppliers 
    { supplier-id: uint }
    {
        name: (string-ascii 100),
        contact-info: (string-ascii 200),
        registration-date: uint,
        status: (string-ascii 20), ;; "active", "suspended", "inactive"
        total-assessments: uint,
        average-score: uint,
        last-assessment-date: uint,
        certifications: (list 10 (string-ascii 50))
    }
)

(define-map supplier-by-name 
    { name: (string-ascii 100) }
    { supplier-id: uint }
)

(define-map quality-assessments 
    { assessment-id: uint }
    {
        supplier-id: uint,
        assessor: principal,
        assessment-date: uint,
        quality-score: uint, ;; 0-100
        compliance-score: uint, ;; 0-100
        delivery-score: uint, ;; 0-100
        overall-score: uint, ;; 0-100
        comments: (string-ascii 500),
        verified: bool
    }
)

(define-map supplier-assessments 
    { supplier-id: uint }
    { assessment-ids: (list 50 uint) }
)

(define-map authorized-assessors 
    { assessor: principal }
    { authorized: bool, added-by: principal, added-date: uint }
)

(define-map certifications 
    { supplier-id: uint, certification-type: (string-ascii 50) }
    {
        issued-date: uint,
        expiry-date: uint,
        issued-by: principal,
        status: (string-ascii 20) ;; "valid", "expired", "revoked"
    }
)

;; Helper Functions
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-authorized-assessor (assessor principal))
    (default-to false (get authorized (map-get? authorized-assessors { assessor: assessor })))
)

(define-private (calculate-overall-score (quality uint) (compliance uint) (delivery uint))
    (/ (+ quality compliance delivery) u3)
)

(define-private (is-valid-score (score uint))
    (and (<= score u100) (>= score u0))
)

(define-private (get-current-height)
    burn-block-height
)

(define-private (is-valid-principal (p principal))
    (not (is-eq p 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-supplier-id (supplier-id uint))
    (and (> supplier-id u0) (< supplier-id (var-get next-supplier-id)))
)

(define-private (is-valid-string (s (string-ascii 500)))
    (and (> (len s) u0) (<= (len s) u500))
)

(define-private (is-valid-contact-info (contact (string-ascii 200)))
    (and (> (len contact) u0) (<= (len contact) u200))
)

(define-private (is-valid-name (name (string-ascii 100)))
    (and (> (len name) u0) (<= (len name) u100))
)

(define-private (is-valid-cert-type (cert-type (string-ascii 50)))
    (and (> (len cert-type) u0) (<= (len cert-type) u50))
)

(define-private (update-supplier-stats (supplier-id uint) (new-score uint))
    (let (
        (supplier (unwrap! (map-get? suppliers { supplier-id: supplier-id }) (err u0)))
        (current-assessments (get total-assessments supplier))
        (current-avg (get average-score supplier))
        (new-total (+ current-assessments u1))
        (new-average (/ (+ (* current-avg current-assessments) new-score) new-total))
    )
    (map-set suppliers 
        { supplier-id: supplier-id }
        (merge supplier {
            total-assessments: new-total,
            average-score: new-average,
            last-assessment-date: (get-current-height)
        })
    )
    (ok new-average))
)

(define-private (add-assessment-to-supplier (supplier-id uint) (assessment-id uint))
    (let (
        (current-assessments (default-to 
            { assessment-ids: (list) } 
            (map-get? supplier-assessments { supplier-id: supplier-id })
        ))
        (current-list (get assessment-ids current-assessments))
    )
    (map-set supplier-assessments 
        { supplier-id: supplier-id }
        { assessment-ids: (unwrap! (as-max-len? (append current-list assessment-id) u50) (err u0)) }
    )
    (ok true))
)

;; Public Functions

;; Contract Management Functions
(define-public (authorize-assessor (assessor principal))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (asserts! (is-valid-principal assessor) ERR_INVALID_PRINCIPAL)
        (map-set authorized-assessors 
            { assessor: assessor }
            { authorized: true, added-by: tx-sender, added-date: (get-current-height) }
        )
        (ok true)
    )
)

(define-public (revoke-assessor (assessor principal))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (asserts! (is-valid-principal assessor) ERR_INVALID_PRINCIPAL)
        (map-delete authorized-assessors { assessor: assessor })
        (ok true)
    )
)

(define-public (set-min-certification-score (score uint))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (asserts! (is-valid-score score) ERR_INVALID_SCORE)
        (var-set min-score-for-certification score)
        (ok true)
    )
)

;; Supplier Management Functions
(define-public (register-supplier (name (string-ascii 100)) (contact-info (string-ascii 200)))
    (let (
        (supplier-id (var-get next-supplier-id))
    )
    (asserts! (is-valid-name name) ERR_INVALID_INPUT)
    (asserts! (is-valid-contact-info contact-info) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? supplier-by-name { name: name })) ERR_SUPPLIER_ALREADY_EXISTS)
    
    (map-set suppliers 
        { supplier-id: supplier-id }
        {
            name: name,
            contact-info: contact-info,
            registration-date: (get-current-height),
            status: "active",
            total-assessments: u0,
            average-score: u0,
            last-assessment-date: u0,
            certifications: (list)
        }
    )
    
    (map-set supplier-by-name 
        { name: name }
        { supplier-id: supplier-id }
    )
    
    (var-set next-supplier-id (+ supplier-id u1))
    (ok supplier-id))
)

(define-public (update-supplier-status (supplier-id uint) (new-status (string-ascii 20)))
    (let (
        (supplier (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR_SUPPLIER_NOT_FOUND))
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-valid-supplier-id supplier-id) ERR_INVALID_INPUT)
    (asserts! (or (is-eq new-status "active") 
                  (is-eq new-status "suspended") 
                  (is-eq new-status "inactive")) ERR_INVALID_STATUS)
    
    (map-set suppliers 
        { supplier-id: supplier-id }
        (merge supplier { status: new-status })
    )
    (ok true))
)

;; Quality Assessment Functions
(define-public (submit-assessment 
    (supplier-id uint) 
    (quality-score uint) 
    (compliance-score uint) 
    (delivery-score uint)
    (comments (string-ascii 500))
)
    (let (
        (assessment-id (var-get next-assessment-id))
        (supplier (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR_SUPPLIER_NOT_FOUND))
        (overall-score (calculate-overall-score quality-score compliance-score delivery-score))
    )
    (asserts! (is-authorized-assessor tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-valid-supplier-id supplier-id) ERR_INVALID_INPUT)
    (asserts! (is-eq (get status supplier) "active") ERR_SUPPLIER_SUSPENDED)
    (asserts! (is-valid-score quality-score) ERR_INVALID_SCORE)
    (asserts! (is-valid-score compliance-score) ERR_INVALID_SCORE)
    (asserts! (is-valid-score delivery-score) ERR_INVALID_SCORE)
    (asserts! (is-valid-string comments) ERR_INVALID_INPUT)
    
    (map-set quality-assessments 
        { assessment-id: assessment-id }
        {
            supplier-id: supplier-id,
            assessor: tx-sender,
            assessment-date: (get-current-height),
            quality-score: quality-score,
            compliance-score: compliance-score,
            delivery-score: delivery-score,
            overall-score: overall-score,
            comments: comments,
            verified: true
        }
    )
    
    (try! (add-assessment-to-supplier supplier-id assessment-id))
    (try! (update-supplier-stats supplier-id overall-score))
    
    (var-set next-assessment-id (+ assessment-id u1))
    (ok assessment-id))
)

;; Certification Functions
(define-public (issue-certification 
    (supplier-id uint) 
    (certification-type (string-ascii 50))
)
    (let (
        (supplier (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR_SUPPLIER_NOT_FOUND))
        (avg-score (get average-score supplier))
        (total-assessments (get total-assessments supplier))
        (current-height (get-current-height))
        (expiry-date (+ current-height (var-get certification-validity-period)))
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-valid-supplier-id supplier-id) ERR_INVALID_INPUT)
    (asserts! (is-valid-cert-type certification-type) ERR_INVALID_INPUT)
    (asserts! (is-eq (get status supplier) "active") ERR_SUPPLIER_SUSPENDED)
    (asserts! (>= total-assessments u3) ERR_INSUFFICIENT_ASSESSMENTS)
    (asserts! (>= avg-score (var-get min-score-for-certification)) ERR_INVALID_SCORE)
    
    (map-set certifications 
        { supplier-id: supplier-id, certification-type: certification-type }
        {
            issued-date: current-height,
            expiry-date: expiry-date,
            issued-by: tx-sender,
            status: "valid"
        }
    )
    
    ;; Update supplier certifications list
    (let (
        (current-certs (get certifications supplier))
        (new-certs (unwrap! (as-max-len? (append current-certs certification-type) u10) (err u0)))
    )
    (map-set suppliers 
        { supplier-id: supplier-id }
        (merge supplier { certifications: new-certs })
    )
    (ok true)))
)

(define-public (revoke-certification 
    (supplier-id uint) 
    (certification-type (string-ascii 50))
)
    (let (
        (cert (unwrap! (map-get? certifications 
            { supplier-id: supplier-id, certification-type: certification-type }) 
            ERR_ASSESSMENT_NOT_FOUND))
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-valid-supplier-id supplier-id) ERR_INVALID_INPUT)
    (asserts! (is-valid-cert-type certification-type) ERR_INVALID_INPUT)
    
    (map-set certifications 
        { supplier-id: supplier-id, certification-type: certification-type }
        (merge cert { status: "revoked" })
    )
    (ok true))
)

;; Read-only Functions
(define-read-only (get-supplier (supplier-id uint))
    (map-get? suppliers { supplier-id: supplier-id })
)

(define-read-only (get-supplier-by-name (name (string-ascii 100)))
    (let (
        (supplier-info (map-get? supplier-by-name { name: name }))
    )
    (if (is-some supplier-info)
        (map-get? suppliers { supplier-id: (get supplier-id (unwrap-panic supplier-info)) })
        none
    ))
)

(define-read-only (get-assessment (assessment-id uint))
    (map-get? quality-assessments { assessment-id: assessment-id })
)

(define-read-only (get-supplier-assessments (supplier-id uint))
    (map-get? supplier-assessments { supplier-id: supplier-id })
)

(define-read-only (is-supplier-certified 
    (supplier-id uint) 
    (certification-type (string-ascii 50))
)
    (let (
        (cert (map-get? certifications { supplier-id: supplier-id, certification-type: certification-type }))
    )
    (if (is-some cert)
        (let ((certificate (unwrap-panic cert)))
            (and (is-eq (get status certificate) "valid") 
                 (> (get expiry-date certificate) (get-current-height))))
        false
    ))
)

(define-read-only (get-certification-info 
    (supplier-id uint) 
    (certification-type (string-ascii 50))
)
    (map-get? certifications 
        { supplier-id: supplier-id, certification-type: certification-type })
)

(define-read-only (is-assessor-authorized (assessor principal))
    (is-authorized-assessor assessor)
)

(define-read-only (get-contract-info)
    {
        owner: CONTRACT_OWNER,
        next-supplier-id: (var-get next-supplier-id),
        next-assessment-id: (var-get next-assessment-id),
        min-certification-score: (var-get min-score-for-certification),
        certification-validity-period: (var-get certification-validity-period)
    }
)

(define-read-only (get-supplier-quality-summary (supplier-id uint))
    (let (
        (supplier (map-get? suppliers { supplier-id: supplier-id }))
    )
    (if (is-some supplier)
        (let ((supplier-data (unwrap-panic supplier)))
            (some {
                supplier-id: supplier-id,
                name: (get name supplier-data),
                status: (get status supplier-data),
                average-score: (get average-score supplier-data),
                total-assessments: (get total-assessments supplier-data),
                last-assessment-date: (get last-assessment-date supplier-data),
                certifications: (get certifications supplier-data)
            }))
        none
    ))
)

(define-read-only (verify-supplier-quality (supplier-id uint) (min-score uint))
    (let (
        (supplier (map-get? suppliers { supplier-id: supplier-id }))
    )
    (if (is-some supplier)
        (let ((supplier-data (unwrap-panic supplier)))
            (and 
                (is-eq (get status supplier-data) "active")
                (>= (get average-score supplier-data) min-score)
                (> (get total-assessments supplier-data) u0)
            ))
        false
    ))
)

(define-read-only (get-top-suppliers (min-assessments uint))
    ;; This is a simplified version - in practice, you might want to implement
    ;; a more sophisticated ranking system
    (ok "Top suppliers functionality requires off-chain indexing for efficiency")
)

;; Emergency Functions
(define-public (emergency-suspend-supplier (supplier-id uint))
    (let (
        (supplier (unwrap! (map-get? suppliers { supplier-id: supplier-id }) ERR_SUPPLIER_NOT_FOUND))
    )
    (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
    (asserts! (is-valid-supplier-id supplier-id) ERR_INVALID_INPUT)
    
    (map-set suppliers 
        { supplier-id: supplier-id }
        (merge supplier { status: "suspended" })
    )
    (ok true))
)

;; Contract initialization
(begin
    (try! (authorize-assessor CONTRACT_OWNER))
    (print "Supplier Quality Verification Contract V2 Deployed Successfully")
)