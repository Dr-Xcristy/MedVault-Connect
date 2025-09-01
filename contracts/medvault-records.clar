;; medvault-records.clar
;; A Clarity smart contract for a Decentralized Medical Records (DMR) system.
;; This contract focuses on access control for patient medical records, allowing
;; patients to manage who can view their health data. Actual sensitive data
;; would be stored off-chain (e.g., encrypted on IPFS/Arweave) with the hash
;; and encryption key reference stored here.

;; --- Constants ---

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-RECORD-NOT-FOUND (err u1002))
(define-constant ERR-ALREADY-GRANTED (err u1003))
(define-constant ERR-NO-PENDING-ACCESS (err u1004))
(define-constant ERR-NOT-RECORD-OWNER (err u1005))
(define-constant ERR-NO-ACTIVE-ACCESS (err u1006))
(define-constant ERR-INVALID-RECORD-ID (err u1007))
(define-constant ERR-PENDING-ACCESS-EXISTS (err u1008))
(define-constant ERR-INVALID-PROVIDER-ADDRESS (err u1009))
(define-constant ERR-SELF-GRANT (err u1010))
(define-constant ERR-INVALID-IPFS-HASH (err u1011))
(define-constant ERR-ACCESS-EXPIRED (err u1012))

;; Roles and Access Types
(define-constant ACCESS-TYPE-READ-ONLY u1)
(define-constant ACCESS-TYPE-FULL-ACCESS u2) ;; Placeholder for future extension

;; Validation constants
(define-constant MAX-TIMESTAMP u4294967295) ;; Max uint32 timestamp (year 2106)
(define-constant MIN-TIMESTAMP u1640995200) ;; Jan 1, 2022 as reasonable minimum

;; --- Data Maps and Variables ---

;; Map: patient-records
;; Stores information about each medical record.
;; Key: (record-id uint)
;; Value: {
;;   owner: principal,           ;; The patient's address who owns this record
;;   ipfs-hash: (string-ascii 256), ;; IPFS hash pointing to encrypted medical data
;;   creation-date: uint,        ;; Timestamp of record creation
;;   last-update-date: uint      ;; Timestamp of last record update
;; }
(define-map patient-records uint {
  owner: principal,
  ipfs-hash: (string-ascii 256),
  creation-date: uint,
  last-update-date: uint
})

;; Map: record-id-counter
;; Generates unique IDs for new medical records.
;; Value: (uint)
(define-data-var record-id-counter uint u0)

;; Map: granted-access
;; Stores active access grants for records.
;; Key: {record-id: uint, provider-address: principal}
;; Value: {
;;   granted-by: principal,    ;; The principal who granted the access (should be record owner)
;;   access-type: uint,        ;; Type of access (e.g., read-only)
;;   grant-date: uint,         ;; Timestamp when access was granted
;;   expiration-date: uint     ;; Optional: timestamp when access expires (u0 for indefinite)
;; }
(define-map granted-access {record-id: uint, provider-address: principal} {
  granted-by: principal,
  access-type: uint,
  grant-date: uint,
  expiration-date: uint
})

;; Map: pending-access-requests
;; Stores requests from providers to access a patient's record.
;; Key: {record-id: uint, provider-address: principal}
;; Value: {
;;   request-date: uint,      ;; Timestamp when request was made
;;   message: (string-ascii 256) ;; Optional message from provider
;; }
(define-map pending-access-requests {record-id: uint, provider-address: principal} {
  request-date: uint,
  message: (string-ascii 256)
})

;; --- Private Helper Functions ---

(define-read-only (get-record-owner (record-id uint))
  (match (map-get? patient-records record-id)
    record (ok (get owner record))
    ERR-RECORD-NOT-FOUND
  )
)

(define-private (is-record-owner (record-id uint))
  (match (get-record-owner record-id)
    ok-val (is-eq tx-sender ok-val)
    err-val false
  )
)

(define-private (is-valid-ipfs-hash (hash (string-ascii 256)))
  (and (> (len hash) u0) (<= (len hash) u256))
)

(define-private (is-valid-timestamp (timestamp uint))
  (and (>= timestamp MIN-TIMESTAMP) (<= timestamp MAX-TIMESTAMP))
)

(define-private (is-valid-message (message (string-ascii 256)))
  (<= (len message) u256)
)

(define-private (is-valid-principal (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-access-type (access-type uint))
  (or (is-eq access-type ACCESS-TYPE-READ-ONLY) (is-eq access-type ACCESS-TYPE-FULL-ACCESS))
)

(define-private (is-access-expired (access-info {granted-by: principal, access-type: uint, grant-date: uint, expiration-date: uint}) (current-timestamp uint))
  (and (> (get expiration-date access-info) u0) (>= current-timestamp (get expiration-date access-info)))
)

;; --- Public Functions ---

;; @desc Creates a new medical record entry. The actual sensitive data would be stored off-chain.
;; @param ipfs-hash (string-ascii 256) - The IPFS hash pointing to the encrypted medical data.
;; @param current-timestamp uint - Current timestamp, provided by the calling dApp for determinism.
;; @returns (response uint uint) - OK with the new record ID, or an error.
(define-public (create-record (ipfs-hash (string-ascii 256)) (current-timestamp uint))
  (begin
    (asserts! (is-valid-ipfs-hash ipfs-hash) ERR-INVALID-IPFS-HASH)
    (asserts! (is-valid-timestamp current-timestamp) ERR-NOT-AUTHORIZED)

    (var-set record-id-counter (+ (var-get record-id-counter) u1))
    (let ((new-record-id (var-get record-id-counter)))
      (map-set patient-records new-record-id {
        owner: tx-sender,
        ipfs-hash: ipfs-hash,
        creation-date: current-timestamp,
        last-update-date: current-timestamp
      })
      (ok new-record-id)
    )
  )
)

;; @desc Updates the IPFS hash for an existing medical record. Only the owner can update.
;; @param record-id uint - The ID of the record to update.
;; @param new-ipfs-hash (string-ascii 256) - The new IPFS hash.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if updated, or an error.
(define-public (update-record-ipfs-hash (record-id uint) (new-ipfs-hash (string-ascii 256)) (current-timestamp uint))
  (begin
    (asserts! (is-valid-ipfs-hash new-ipfs-hash) ERR-INVALID-IPFS-HASH)
    (asserts! (is-valid-timestamp current-timestamp) ERR-NOT-AUTHORIZED)
    (asserts! (is-record-owner record-id) ERR-NOT-RECORD-OWNER)

    (match (map-get? patient-records record-id)
      record (begin
        (map-set patient-records record-id (merge record {
          ipfs-hash: new-ipfs-hash,
          last-update-date: current-timestamp
        }))
        (ok true)
      )
      ERR-RECORD-NOT-FOUND
    )
  )
)

;; @desc Requests access to a specific medical record from its owner.
;; @param record-id uint - The ID of the record to request access for.
;; @param message (string-ascii 256) - An optional message to the patient.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if request submitted, or an error.
(define-public (request-access (record-id uint) (message (string-ascii 256)) (current-timestamp uint))
  (begin
    (asserts! (is-valid-message message) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-timestamp current-timestamp) ERR-NOT-AUTHORIZED)

    (let ((record (unwrap! (map-get? patient-records record-id) ERR-RECORD-NOT-FOUND)))
      (asserts! (not (is-eq tx-sender (get owner record))) ERR-SELF-GRANT)
      (asserts! (is-none (map-get? granted-access {record-id: record-id, provider-address: tx-sender})) ERR-ALREADY-GRANTED)
      (asserts! (is-none (map-get? pending-access-requests {record-id: record-id, provider-address: tx-sender})) ERR-PENDING-ACCESS-EXISTS)

      (map-set pending-access-requests {record-id: record-id, provider-address: tx-sender} {
        request-date: current-timestamp,
        message: message
      })
      (ok true)
    )
  )
)

;; @desc Grants access to a medical record. Only the record owner can grant access.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the healthcare provider to grant access to.
;; @param access-type uint - The type of access (e.g., ACCESS-TYPE-READ-ONLY).
;; @param expiration-date uint - Optional: Expiration timestamp for access (u0 for indefinite).
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if access granted, or an error.
(define-public (grant-access (record-id uint) (provider-address principal) (access-type uint) (expiration-date uint) (current-timestamp uint))
  (begin
    (asserts! (is-valid-access-type access-type) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-timestamp current-timestamp) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq expiration-date u0) (> expiration-date current-timestamp)) ERR-NOT-AUTHORIZED)
    (asserts! (is-record-owner record-id) ERR-NOT-RECORD-OWNER)
    (asserts! (not (is-eq provider-address tx-sender)) ERR-SELF-GRANT)
    (asserts! (is-some (map-get? pending-access-requests {record-id: record-id, provider-address: provider-address})) ERR-NO-PENDING-ACCESS)
    (asserts! (is-none (map-get? granted-access {record-id: record-id, provider-address: provider-address})) ERR-ALREADY-GRANTED)

    ;; Remove pending request
    (map-delete pending-access-requests {record-id: record-id, provider-address: provider-address})

    ;; Grant active access
    (map-set granted-access {record-id: record-id, provider-address: provider-address} {
      granted-by: tx-sender,
      access-type: access-type,
      grant-date: current-timestamp,
      expiration-date: expiration-date
    })
    (ok true)
  )
)

;; @desc Revokes active access to a medical record. Only the record owner can revoke.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the healthcare provider whose access is being revoked.
;; @returns (response bool uint) - OK true if access revoked, or an error.
(define-public (revoke-access (record-id uint) (provider-address principal))
  (begin
    (asserts! (is-valid-principal provider-address) ERR-INVALID-PROVIDER-ADDRESS)
    (asserts! (is-record-owner record-id) ERR-NOT-RECORD-OWNER)
    (asserts! (is-some (map-get? granted-access {record-id: record-id, provider-address: provider-address})) ERR-NO-ACTIVE-ACCESS)

    (map-delete granted-access {record-id: record-id, provider-address: provider-address})
    (ok true)
  )
)

;; @desc Allows a patient to deny a pending access request.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the provider whose request is being denied.
;; @returns (response bool uint) - OK true if denied, or an error.
(define-public (deny-access-request (record-id uint) (provider-address principal))
  (begin
    (asserts! (is-valid-principal provider-address) ERR-INVALID-PROVIDER-ADDRESS)
    (asserts! (is-record-owner record-id) ERR-NOT-RECORD-OWNER)
    (asserts! (is-some (map-get? pending-access-requests {record-id: record-id, provider-address: provider-address})) ERR-NO-PENDING-ACCESS)

    (map-delete pending-access-requests {record-id: record-id, provider-address: provider-address})
    (ok true)
  )
)

;; --- Read-Only Functions ---

;; @desc Retrieves information about a specific medical record.
;; @param record-id uint - The ID of the record.
;; @returns (response (tuple (owner principal) (ipfs-hash (string-ascii 256)) (creation-date uint) (last-update-date uint)) uint)
(define-read-only (get-record (record-id uint))
  (match (map-get? patient-records record-id)
    record (ok record)
    ERR-RECORD-NOT-FOUND
  )
)

;; @desc Checks if a provider has active access to a record and validates expiration.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the provider.
;; @param current-timestamp uint - Current timestamp to check expiration.
;; @returns (response (optional (tuple (granted-by principal) (access-type uint) (grant-date uint) (expiration-date uint))) uint)
(define-read-only (check-access (record-id uint) (provider-address principal) (current-timestamp uint))
  (match (map-get? granted-access {record-id: record-id, provider-address: provider-address})
    access-info (if (is-access-expired access-info current-timestamp)
                   (ok none)
                   (ok (some access-info)))
    (ok none)
  )
)

;; @desc Checks for a pending access request from a provider for a record.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the provider.
;; @returns (response (optional (tuple (request-date uint) (message (string-ascii 256)))) uint)
(define-read-only (check-pending-request (record-id uint) (provider-address principal))
  (ok (map-get? pending-access-requests {record-id: record-id, provider-address: provider-address}))
)

;; @desc Retrieves the current record ID counter.
;; @returns (response uint uint)
(define-read-only (get-record-id-counter)
  (ok (var-get record-id-counter))
)

;; @desc Checks if a provider has valid (non-expired) access to a record.
;; @param record-id uint - The ID of the record.
;; @param provider-address principal - The address of the provider.
;; @param current-timestamp uint - Current timestamp to check expiration.
;; @returns (response bool uint) - OK true if access is valid, false otherwise.
(define-read-only (has-valid-access (record-id uint) (provider-address principal) (current-timestamp uint))
  (match (map-get? granted-access {record-id: record-id, provider-address: provider-address})
    access-info (ok (not (is-access-expired access-info current-timestamp)))
    (ok false)
  )
)