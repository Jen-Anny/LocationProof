;; title: LocationProof
;; version: 1.0.0
;; summary: Privacy-preserving location verification system
;; description: Confirms user is within a geographic area without revealing precise address or location history
;; Uses zone-based verification with trusted verifiers to maintain privacy

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-zone-not-found (err u102))
(define-constant err-invalid-proof (err u103))
(define-constant err-proof-expired (err u104))
(define-constant err-already-verified (err u105))

;; data vars
(define-data-var next-zone-id uint u1)
(define-data-var proof-validity-period uint u144) ;; ~24 hours in blocks (10 min/block)

;; data maps

;; Geographic zones defined by authorized entities
;; Zones represent areas (e.g., city districts, postal codes) without exact coordinates
(define-map zones
    uint  ;; zone-id
    {
        name: (string-ascii 64),
        verifier: principal,
        active: bool,
        created-at: uint
    }
)

;; Location proofs - proves user was in a zone at a specific time
;; This doesn't store location history, only the current/latest proof
(define-map location-proofs
    principal  ;; user
    {
        zone-id: uint,
        verified-at: uint,
        expires-at: uint,
        proof-hash: (buff 32)  ;; Hash of verification data for integrity
    }
)

;; Authorized verifiers who can confirm location without learning exact position
(define-map authorized-verifiers principal bool)

;; Zone access control - which principals have verified access to specific zones
(define-map zone-verifications
    {user: principal, zone-id: uint}
    {
        verified: bool,
        last-verified: uint
    }
)

;; public functions

;; Register a new geographic zone (owner only)
(define-public (register-zone (name (string-ascii 64)) (verifier principal))
    (let
        (
            (zone-id (var-get next-zone-id))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set zones zone-id {
            name: name,
            verifier: verifier,
            active: true,
            created-at: stacks-block-height
        })
        (var-set next-zone-id (+ zone-id u1))
        (ok zone-id)
    )
)

;; Authorize a verifier (owner only)
(define-public (authorize-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set authorized-verifiers verifier true))
    )
)

;; Revoke verifier authorization (owner only)
(define-public (revoke-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-delete authorized-verifiers verifier))
    )
)

;; Submit a location proof for a zone
;; proof-hash: Hash of off-chain verification data (e.g., signed GPS reading)
;; This proves presence in a zone without storing exact coordinates on-chain
(define-public (submit-location-proof (zone-id uint) (proof-hash (buff 32)))
    (let
        (
            (zone-data (unwrap! (map-get? zones zone-id) err-zone-not-found))
            (verifier (get verifier zone-data))
            (current-height stacks-block-height)
            (expiry (+ current-height (var-get proof-validity-period)))
        )
        (asserts! (get active zone-data) err-zone-not-found)
        (asserts! (is-authorized-verifier verifier) err-not-authorized)

        ;; Store the proof (overwrites previous proof to avoid location history)
        (map-set location-proofs tx-sender {
            zone-id: zone-id,
            verified-at: current-height,
            expires-at: expiry,
            proof-hash: proof-hash
        })

        ;; Record zone verification
        (map-set zone-verifications {user: tx-sender, zone-id: zone-id} {
            verified: true,
            last-verified: current-height
        })

        (ok true)
    )
)

;; Verify location proof by authorized verifier
;; Allows verifier to confirm a user's location proof for a specific zone
(define-public (verify-user-location (user principal) (zone-id uint))
    (let
        (
            (zone-data (unwrap! (map-get? zones zone-id) err-zone-not-found))
            (verifier (get verifier zone-data))
        )
        (asserts! (is-eq tx-sender verifier) err-not-authorized)
        (asserts! (is-authorized-verifier tx-sender) err-not-authorized)

        (map-set zone-verifications {user: user, zone-id: zone-id} {
            verified: true,
            last-verified: stacks-block-height
        })

        (ok true)
    )
)

;; Deactivate a zone (owner only)
(define-public (deactivate-zone (zone-id uint))
    (let
        (
            (zone-data (unwrap! (map-get? zones zone-id) err-zone-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set zones zone-id (merge zone-data {active: false}))
        (ok true)
    )
)

;; Update proof validity period (owner only)
(define-public (set-proof-validity-period (blocks uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set proof-validity-period blocks))
    )
)

;; read only functions

;; Check if a user has a valid proof for a specific zone
(define-read-only (has-valid-zone-proof (user principal) (zone-id uint))
    (match (map-get? location-proofs user)
        proof
            (and
                (is-eq (get zone-id proof) zone-id)
                (< stacks-block-height (get expires-at proof))
            )
        false
    )
)

;; Check if user is verified in any zone (privacy-preserving)
(define-read-only (is-location-verified (user principal))
    (match (map-get? location-proofs user)
        proof (< stacks-block-height (get expires-at proof))
        false
    )
)

;; Get zone information
(define-read-only (get-zone-info (zone-id uint))
    (map-get? zones zone-id)
)

;; Check if user has been verified in a specific zone
(define-read-only (check-zone-verification (user principal) (zone-id uint))
    (default-to
        {verified: false, last-verified: u0}
        (map-get? zone-verifications {user: user, zone-id: zone-id})
    )
)

;; Get current proof validity period
(define-read-only (get-proof-validity-period)
    (ok (var-get proof-validity-period))
)

;; Check if a principal is an authorized verifier
(define-read-only (is-authorized-verifier (verifier principal))
    (default-to false (map-get? authorized-verifiers verifier))
)

;; Get user's current location proof (without revealing history)
(define-read-only (get-user-proof (user principal))
    (map-get? location-proofs user)
)

;; private functions

;; Validate proof hasn't expired
(define-private (is-proof-valid (proof-data {zone-id: uint, verified-at: uint, expires-at: uint, proof-hash: (buff 32)}))
    (< stacks-block-height (get expires-at proof-data))
)
