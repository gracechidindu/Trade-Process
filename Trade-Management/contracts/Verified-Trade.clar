;; Fair Trade Product Certification Platform Smart Contract
;; A blockchain-based system for transparent management of fair trade certifications
;; Enables product registration, certification issuance, compliance auditing, and renewal workflows
;; with full traceability and decentralized verification

;; Access control and validation error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u401))
(define-constant ERR-CERTIFIER-NOT-AUTHORIZED (err u403))
(define-constant ERR-PRODUCT-NOT-FOUND (err u404))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u409))
(define-constant ERR-CERTIFICATION-EXPIRED (err u410))
(define-constant ERR-INVALID-PARAMETERS (err u400))
(define-constant ERR-INSUFFICIENT-DOCUMENTATION (err u422))
(define-constant ERR-VERIFICATION-FAILED (err u423))
(define-constant ERR-PRODUCT-NOT-CERTIFIED (err u424))
(define-constant ERR-RENEWAL-TOO-EARLY (err u425))
(define-constant ERR-INVALID-CERTIFICATION-LEVEL (err u426))
(define-constant ERR-INVALID-INPUT-LENGTH (err u427))
(define-constant ERR-INVALID-PRINCIPAL (err u428))

;; Contract administrator with full system privileges
(define-constant contract-administrator tx-sender)

;; Certification lifecycle status codes
(define-constant certification-status-pending u0)
(define-constant certification-status-approved u1)
(define-constant certification-status-rejected u2)
(define-constant certification-status-expired u3)
(define-constant certification-status-suspended u4)

;; Fair trade certification tier levels
(define-constant certification-level-basic u1)
(define-constant certification-level-premium u2)
(define-constant certification-level-gold u3)

;; Time-based constants for certification lifecycle (in blocks, ~10 minutes each)
(define-constant certification-validity-period-blocks u52560)
(define-constant certification-renewal-window-blocks u5256)

;; Input validation length constraints
(define-constant minimum-allowed-string-length u1)
(define-constant maximum-product-id-length u64)
(define-constant maximum-product-name-length u128)
(define-constant maximum-category-length u64)
(define-constant maximum-country-length u32)
(define-constant maximum-organization-name-length u128)
(define-constant maximum-accreditation-id-length u64)
(define-constant maximum-document-hash-length u128)
(define-constant maximum-comment-length u256)
(define-constant maximum-findings-length u512)
(define-constant maximum-recommendations-length u512)

;; Core data storage: Products registered in the certification system
(define-map registered-products
  { product-id: (string-ascii 64) }
  {
    producer-address: principal,
    product-name: (string-ascii 128),
    product-category: (string-ascii 64),
    origin-country: (string-ascii 32),
    registration-height: uint,
    last-modified-height: uint
  }
)

;; Core data storage: Active and historical product certifications
(define-map product-certifications
  { product-id: (string-ascii 64) }
  {
    certification-level: uint,
    certification-status: uint,
    certifier-address: principal,
    issued-at-height: uint,
    expires-at-height: uint,
    compliance-score: uint,
    documentation-hash: (string-ascii 128),
    certifier-notes: (string-ascii 256)
  }
)

;; Core data storage: Authorized certification organizations
(define-map authorized-certification-bodies
  { certifier-address: principal }
  {
    organization-name: (string-ascii 128),
    accreditation-number: (string-ascii 64),
    authorized-at-height: uint,
    is-active: bool
  }
)

;; Core data storage: Compliance audit records
(define-map product-compliance-audits
  { audit-id: uint }
  {
    product-id: (string-ascii 64),
    auditor-address: principal,
    audit-height: uint,
    compliance-score: uint,
    findings: (string-ascii 512),
    recommendations: (string-ascii 512)
  }
)

;; Core data storage: Certification renewal requests
(define-map pending-certification-renewals
  { product-id: (string-ascii 64) }
  {
    requested-at-height: uint,
    new-documentation-hash: (string-ascii 128),
    renewal-status: uint,
    assigned-certifier: (optional principal),
    processed-at-height: (optional uint)
  }
)

;; State variable: Sequential identifier for audit records
(define-data-var next-audit-id uint u0)

;; State variable: Sequential identifier for system events
(define-data-var next-event-id uint u0)

;; Validates that a string's length falls within specified bounds
(define-private (is-string-length-valid (input-string (string-ascii 512)) (min-length uint) (max-length uint))
  (let ((actual-length (len input-string)))
    (and (>= actual-length min-length) (<= actual-length max-length))))

;; Validates product identifier meets length requirements
(define-private (is-product-id-valid (product-id (string-ascii 64)))
  (is-string-length-valid product-id minimum-allowed-string-length maximum-product-id-length))

;; Validates product name meets length requirements
(define-private (is-product-name-valid (product-name (string-ascii 128)))
  (is-string-length-valid product-name minimum-allowed-string-length maximum-product-name-length))

;; Validates product category meets length requirements
(define-private (is-category-valid (product-category (string-ascii 64)))
  (is-string-length-valid product-category minimum-allowed-string-length maximum-category-length))

;; Validates country name meets length requirements
(define-private (is-country-valid (origin-country (string-ascii 32)))
  (is-string-length-valid origin-country minimum-allowed-string-length maximum-country-length))

;; Validates organization name meets length requirements
(define-private (is-organization-name-valid (organization-name (string-ascii 128)))
  (is-string-length-valid organization-name minimum-allowed-string-length maximum-organization-name-length))

;; Validates accreditation number meets length requirements
(define-private (is-accreditation-valid (accreditation-number (string-ascii 64)))
  (is-string-length-valid accreditation-number minimum-allowed-string-length maximum-accreditation-id-length))

;; Validates document hash meets length requirements
(define-private (is-document-hash-valid (documentation-hash (string-ascii 128)))
  (is-string-length-valid documentation-hash minimum-allowed-string-length maximum-document-hash-length))

;; Validates certifier notes meet length requirements
(define-private (is-comment-valid (certifier-notes (string-ascii 256)))
  (<= (len certifier-notes) maximum-comment-length))

;; Validates audit findings meet length requirements
(define-private (is-findings-valid (findings (string-ascii 512)))
  (<= (len findings) maximum-findings-length))

;; Validates recommendations meet length requirements
(define-private (is-recommendations-valid (recommendations (string-ascii 512)))
  (<= (len recommendations) maximum-recommendations-length))

;; Validates that principal address is not the burn address
(define-private (is-principal-valid (address-to-check principal))
  (not (is-eq address-to-check 'SP000000000000000000002Q6VF78)))

;; Checks if certification level is one of the valid tier options
(define-private (is-certification-level-valid (certification-level uint))
  (or (is-eq certification-level certification-level-basic)
      (or (is-eq certification-level certification-level-premium)
          (is-eq certification-level certification-level-gold))))

;; Determines if certification has passed its expiration block height
(define-private (is-certification-expired (expires-at-height uint))
  (> block-height expires-at-height))

;; Checks if given address is an active authorized certifier
(define-private (is-authorized-certifier (certifier-address principal))
  (match (map-get? authorized-certification-bodies { certifier-address: certifier-address })
    certifier-data (get is-active certifier-data)
    false))

;; Generates the next sequential audit identifier and increments counter
(define-private (get-next-audit-id)
  (let ((current-id (var-get next-audit-id)))
    (var-set next-audit-id (+ current-id u1))
    current-id))

;; Adds a new certification body to the authorized list (admin only)
(define-public (add-certification-body
  (certifier-address principal)
  (organization-name (string-ascii 128))
  (accreditation-number (string-ascii 64)))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-principal-valid certifier-address) ERR-INVALID-PRINCIPAL)
    (asserts! (is-organization-name-valid organization-name) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-accreditation-valid accreditation-number) ERR-INVALID-INPUT-LENGTH)
    (ok (map-set authorized-certification-bodies
      { certifier-address: certifier-address }
      {
        organization-name: organization-name,
        accreditation-number: accreditation-number,
        authorized-at-height: block-height,
        is-active: true
      }))))

;; Removes authorization from a certification body (admin only)
(define-public (remove-certification-body (certifier-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-principal-valid certifier-address) ERR-INVALID-PRINCIPAL)
    (match (map-get? authorized-certification-bodies { certifier-address: certifier-address })
      certifier-data (ok (map-set authorized-certification-bodies
        { certifier-address: certifier-address }
        (merge certifier-data { is-active: false })))
      ERR-CERTIFIER-NOT-AUTHORIZED)))

;; Registers a new product into the certification system
(define-public (register-new-product
  (product-id (string-ascii 64))
  (product-name (string-ascii 128))
  (product-category (string-ascii 64))
  (origin-country (string-ascii 32)))
  (begin
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-product-name-valid product-name) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-category-valid product-category) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-country-valid origin-country) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-none (map-get? registered-products { product-id: product-id })) ERR-PRODUCT-ALREADY-EXISTS)
    (ok (map-set registered-products
      { product-id: product-id }
      {
        producer-address: tx-sender,
        product-name: product-name,
        product-category: product-category,
        origin-country: origin-country,
        registration-height: block-height,
        last-modified-height: block-height
      }))))

;; Submits a certification application for a registered product
(define-public (apply-for-certification
  (product-id (string-ascii 64))
  (certification-level uint)
  (documentation-hash (string-ascii 128)))
  (let ((product-data (unwrap! (map-get? registered-products { product-id: product-id }) ERR-PRODUCT-NOT-FOUND)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-eq (get producer-address product-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-certification-level-valid certification-level) ERR-INVALID-CERTIFICATION-LEVEL)
    (asserts! (is-document-hash-valid documentation-hash) ERR-INVALID-INPUT-LENGTH)
    (ok (map-set product-certifications
      { product-id: product-id }
      {
        certification-level: certification-level,
        certification-status: certification-status-pending,
        certifier-address: contract-administrator,
        issued-at-height: block-height,
        expires-at-height: u0,
        compliance-score: u0,
        documentation-hash: documentation-hash,
        certifier-notes: ""
      }))))

;; Reviews and approves or rejects a certification application
(define-public (review-certification-application
  (product-id (string-ascii 64))
  (approve bool)
  (compliance-score uint)
  (certifier-notes (string-ascii 256)))
  (let ((cert-data (unwrap! (map-get? product-certifications { product-id: product-id }) ERR-PRODUCT-NOT-FOUND)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-comment-valid certifier-notes) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-authorized-certifier tx-sender) ERR-CERTIFIER-NOT-AUTHORIZED)
    (asserts! (is-eq (get certification-status cert-data) certification-status-pending) ERR-VERIFICATION-FAILED)
    (asserts! (<= compliance-score u100) ERR-INVALID-PARAMETERS)
    (let ((new-status (if approve certification-status-approved certification-status-rejected))
          (expiry-height (if approve (+ block-height certification-validity-period-blocks) u0)))
      (ok (map-set product-certifications
        { product-id: product-id }
        (merge cert-data {
          certification-status: new-status,
          certifier-address: tx-sender,
          issued-at-height: block-height,
          expires-at-height: expiry-height,
          compliance-score: compliance-score,
          certifier-notes: certifier-notes
        }))))))

;; Conducts and records a compliance audit for a certified product
(define-public (perform-compliance-audit
  (product-id (string-ascii 64))
  (compliance-score uint)
  (findings (string-ascii 512))
  (recommendations (string-ascii 512)))
  (let ((product-data (unwrap! (map-get? registered-products { product-id: product-id }) ERR-PRODUCT-NOT-FOUND))
        (audit-id (get-next-audit-id)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-findings-valid findings) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-recommendations-valid recommendations) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-authorized-certifier tx-sender) ERR-CERTIFIER-NOT-AUTHORIZED)
    (asserts! (<= compliance-score u100) ERR-INVALID-PARAMETERS)
    (begin
      (map-set product-compliance-audits
        { audit-id: audit-id }
        {
          product-id: product-id,
          auditor-address: tx-sender,
          audit-height: block-height,
          compliance-score: compliance-score,
          findings: findings,
          recommendations: recommendations
        })
      (match (map-get? product-certifications { product-id: product-id })
        cert-data (map-set product-certifications
          { product-id: product-id }
          (merge cert-data { compliance-score: compliance-score }))
        true)
      (ok audit-id))))

;; Initiates a certification renewal request for an expiring certification
(define-public (request-renewal
  (product-id (string-ascii 64))
  (new-documentation-hash (string-ascii 128)))
  (let ((product-data (unwrap! (map-get? registered-products { product-id: product-id }) ERR-PRODUCT-NOT-FOUND))
        (cert-data (unwrap! (map-get? product-certifications { product-id: product-id }) ERR-PRODUCT-NOT-CERTIFIED)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-document-hash-valid new-documentation-hash) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-eq (get producer-address product-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get certification-status cert-data) certification-status-approved) ERR-PRODUCT-NOT-CERTIFIED)
    (asserts! (<= (- (get expires-at-height cert-data) block-height) certification-renewal-window-blocks) ERR-RENEWAL-TOO-EARLY)
    (ok (map-set pending-certification-renewals
      { product-id: product-id }
      {
        requested-at-height: block-height,
        new-documentation-hash: new-documentation-hash,
        renewal-status: certification-status-pending,
        assigned-certifier: none,
        processed-at-height: none
      }))))

;; Processes a pending renewal request with approval or rejection
(define-public (process-renewal-request
  (product-id (string-ascii 64))
  (approve bool)
  (new-compliance-score uint))
  (let ((renewal-data (unwrap! (map-get? pending-certification-renewals { product-id: product-id }) ERR-PRODUCT-NOT-FOUND))
        (cert-data (unwrap! (map-get? product-certifications { product-id: product-id }) ERR-PRODUCT-NOT-CERTIFIED)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-authorized-certifier tx-sender) ERR-CERTIFIER-NOT-AUTHORIZED)
    (asserts! (is-eq (get renewal-status renewal-data) certification-status-pending) ERR-VERIFICATION-FAILED)
    (asserts! (<= new-compliance-score u100) ERR-INVALID-PARAMETERS)
    (begin
      (map-set pending-certification-renewals
        { product-id: product-id }
        (merge renewal-data {
          renewal-status: (if approve certification-status-approved certification-status-rejected),
          assigned-certifier: (some tx-sender),
          processed-at-height: (some block-height)
        }))
      (if approve
        (map-set product-certifications
          { product-id: product-id }
          (merge cert-data {
            issued-at-height: block-height,
            expires-at-height: (+ block-height certification-validity-period-blocks),
            compliance-score: new-compliance-score,
            documentation-hash: (get new-documentation-hash renewal-data)
          }))
        true)
      (ok approve))))

;; Suspends an active certification due to compliance violations
(define-public (suspend-product-certification (product-id (string-ascii 64)))
  (let ((cert-data (unwrap! (map-get? product-certifications { product-id: product-id }) ERR-PRODUCT-NOT-CERTIFIED)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-authorized-certifier tx-sender) ERR-CERTIFIER-NOT-AUTHORIZED)
    (asserts! (is-eq (get certification-status cert-data) certification-status-approved) ERR-PRODUCT-NOT-CERTIFIED)
    (ok (map-set product-certifications
      { product-id: product-id }
      (merge cert-data { certification-status: certification-status-suspended })))))

;; Reinstates a suspended certification after compliance is restored
(define-public (reinstate-product-certification (product-id (string-ascii 64)))
  (let ((cert-data (unwrap! (map-get? product-certifications { product-id: product-id }) ERR-PRODUCT-NOT-CERTIFIED)))
    (asserts! (is-product-id-valid product-id) ERR-INVALID-INPUT-LENGTH)
    (asserts! (is-authorized-certifier tx-sender) ERR-CERTIFIER-NOT-AUTHORIZED)
    (asserts! (is-eq (get certification-status cert-data) certification-status-suspended) ERR-VERIFICATION-FAILED)
    (asserts! (not (is-certification-expired (get expires-at-height cert-data))) ERR-CERTIFICATION-EXPIRED)
    (ok (map-set product-certifications
      { product-id: product-id }
      (merge cert-data { certification-status: certification-status-approved })))))

;; Retrieves full product registration information
(define-read-only (get-product-details (product-id (string-ascii 64)))
  (if (is-product-id-valid product-id)
    (map-get? registered-products { product-id: product-id })
    none))

;; Retrieves certification details for a specific product
(define-read-only (get-certification-details (product-id (string-ascii 64)))
  (if (is-product-id-valid product-id)
    (map-get? product-certifications { product-id: product-id })
    none))

;; Checks if a product currently holds a valid certification
(define-read-only (check-certification-status (product-id (string-ascii 64)))
  (if (is-product-id-valid product-id)
    (match (map-get? product-certifications { product-id: product-id })
      cert-data (and 
        (is-eq (get certification-status cert-data) certification-status-approved)
        (not (is-certification-expired (get expires-at-height cert-data))))
      false)
    false))

;; Retrieves certification body information
(define-read-only (get-certifier-details (certifier-address principal))
  (if (is-principal-valid certifier-address)
    (map-get? authorized-certification-bodies { certifier-address: certifier-address })
    none))

;; Retrieves audit record by audit identifier
(define-read-only (get-audit-details (audit-id uint))
  (map-get? product-compliance-audits { audit-id: audit-id }))

;; Retrieves renewal request details for a product
(define-read-only (get-renewal-details (product-id (string-ascii 64)))
  (if (is-product-id-valid product-id)
    (map-get? pending-certification-renewals { product-id: product-id })
    none))

;; Verifies certification authenticity by comparing document hash
(define-read-only (verify-certification-document
  (product-id (string-ascii 64))
  (expected-hash (string-ascii 128)))
  (if (and (is-product-id-valid product-id) (is-document-hash-valid expected-hash))
    (match (map-get? product-certifications { product-id: product-id })
      cert-data (and
        (is-eq (get certification-status cert-data) certification-status-approved)
        (not (is-certification-expired (get expires-at-height cert-data)))
        (is-eq (get documentation-hash cert-data) expected-hash))
      false)
    false))

;; Calculates and returns certification expiration information
(define-read-only (get-expiration-details (product-id (string-ascii 64)))
  (if (is-product-id-valid product-id)
    (match (map-get? product-certifications { product-id: product-id })
      cert-data (let ((expiry-height (get expires-at-height cert-data))
                       (blocks-remaining (if (> expiry-height block-height) 
                                             (- expiry-height block-height) 
                                             u0)))
        (some {
          expires-at-height: expiry-height,
          blocks-remaining: blocks-remaining,
          is-expired: (is-certification-expired expiry-height),
          can-renew: (<= blocks-remaining certification-renewal-window-blocks)
        }))
      none)
    none))

;; Provides system-wide statistics and configuration parameters
(define-read-only (get-platform-statistics)
  {
    current-block-height: block-height,
    total-audits: (var-get next-audit-id),
    certification-validity: certification-validity-period-blocks,
    renewal-window: certification-renewal-window-blocks
  })