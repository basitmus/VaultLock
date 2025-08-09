;; VaultLock - Time-locked STX Vault Contract
;; Allows users to deposit STX tokens for a specified time period

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-VAULT-NOT-FOUND (err u101))
(define-constant ERR-VAULT-STILL-LOCKED (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-INVALID-DURATION (err u104))
(define-constant ERR-VAULT-ALREADY-EXISTS (err u105))
(define-constant ERR-ZERO-AMOUNT (err u106))
(define-constant MIN-LOCK-DURATION u144) ;; Minimum 1 day (144 blocks)
(define-constant MAX-LOCK-DURATION u52560) ;; Maximum 1 year (365 days)

;; Data Variables
(define-data-var vault-counter uint u0)
(define-data-var total-locked uint u0)

;; Data Maps
(define-map vaults
  { vault-id: uint }
  {
    owner: principal,
    amount: uint,
    lock-height: uint,
    unlock-height: uint,
    created-at: uint,
    is-active: bool
  }
)

(define-map user-vaults
  { user: principal }
  { vault-ids: (list 100 uint) }
)

(define-map vault-metadata
  { vault-id: uint }
  {
    name: (string-ascii 64),
    description: (string-ascii 256)
  }
)

;; Private Functions
(define-private (get-next-vault-id)
  (let ((current-id (var-get vault-counter)))
    (var-set vault-counter (+ current-id u1))
    current-id
  )
)

(define-private (add-vault-to-user (user principal) (vault-id uint))
  (let ((current-vaults (default-to { vault-ids: (list) } (map-get? user-vaults { user: user }))))
    (map-set user-vaults
      { user: user }
      { vault-ids: (unwrap! (as-max-len? (append (get vault-ids current-vaults) vault-id) u100) (err u999)) }
    )
    (ok true)
  )
)

;; Public Functions

;; Create a new time-locked vault
(define-public (create-vault (amount uint) (lock-duration uint) (name (string-ascii 64)) (description (string-ascii 256)))
  (let (
    (vault-id (get-next-vault-id))
    (current-height stacks-block-height)
    (unlock-height (+ current-height lock-duration))
    (sender tx-sender)
  )
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    (asserts! (>= lock-duration MIN-LOCK-DURATION) ERR-INVALID-DURATION)
    (asserts! (<= lock-duration MAX-LOCK-DURATION) ERR-INVALID-DURATION)
    (asserts! (>= (stx-get-balance sender) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount sender (as-contract tx-sender)))
    
    ;; Create vault record
    (map-set vaults
      { vault-id: vault-id }
      {
        owner: sender,
        amount: amount,
        lock-height: current-height,
        unlock-height: unlock-height,
        created-at: current-height,
        is-active: true
      }
    )
    
    ;; Set vault metadata
    (map-set vault-metadata
      { vault-id: vault-id }
      {
        name: name,
        description: description
      }
    )
    
    ;; Add vault to user's list
    (try! (add-vault-to-user sender vault-id))
    
    ;; Update total locked amount
    (var-set total-locked (+ (var-get total-locked) amount))
    
    (ok vault-id)
  )
)

;; Withdraw from an unlocked vault
(define-public (withdraw-vault (vault-id uint))
  (let (
    (vault-data (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
    (sender tx-sender)
  )
    (asserts! (is-eq (get owner vault-data) sender) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active vault-data) ERR-VAULT-NOT-FOUND)
    (asserts! (>= stacks-block-height (get unlock-height vault-data)) ERR-VAULT-STILL-LOCKED)
    
    ;; Transfer STX back to owner
    (try! (as-contract (stx-transfer? (get amount vault-data) tx-sender sender)))
    
    ;; Mark vault as inactive
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { is-active: false })
    )
    
    ;; Update total locked amount
    (var-set total-locked (- (var-get total-locked) (get amount vault-data)))
    
    (ok (get amount vault-data))
  )
)

;; Emergency withdraw (only contract owner)
(define-public (emergency-withdraw (vault-id uint))
  (let (
    (vault-data (unwrap! (map-get? vaults { vault-id: vault-id }) ERR-VAULT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active vault-data) ERR-VAULT-NOT-FOUND)
    
    ;; Transfer STX back to original owner
    (try! (as-contract (stx-transfer? (get amount vault-data) tx-sender (get owner vault-data))))
    
    ;; Mark vault as inactive
    (map-set vaults
      { vault-id: vault-id }
      (merge vault-data { is-active: false })
    )
    
    ;; Update total locked amount
    (var-set total-locked (- (var-get total-locked) (get amount vault-data)))
    
    (ok (get amount vault-data))
  )
)

;; Read-only Functions

;; Get vault information
(define-read-only (get-vault-info (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

;; Get vault metadata
(define-read-only (get-vault-metadata (vault-id uint))
  (map-get? vault-metadata { vault-id: vault-id })
)

;; Get user's vaults
(define-read-only (get-user-vaults (user principal))
  (map-get? user-vaults { user: user })
)

;; Check if vault is unlocked
(define-read-only (is-vault-unlocked (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault-data (>= stacks-block-height (get unlock-height vault-data))
    false
  )
)

;; Get time remaining for vault unlock
(define-read-only (get-time-remaining (vault-id uint))
  (match (map-get? vaults { vault-id: vault-id })
    vault-data 
      (if (>= stacks-block-height (get unlock-height vault-data))
        u0
        (- (get unlock-height vault-data) stacks-block-height)
      )
    u0
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-vaults: (var-get vault-counter),
    total-locked: (var-get total-locked),
    contract-balance: (stx-get-balance (as-contract tx-sender))
  }
)

;; Get vault count for user
(define-read-only (get-user-vault-count (user principal))
  (match (map-get? user-vaults { user: user })
    user-data (len (get vault-ids user-data))
    u0
  )
)

;; Check if user owns vault
(define-read-only (is-vault-owner (vault-id uint) (user principal))
  (match (map-get? vaults { vault-id: vault-id })
    vault-data (is-eq (get owner vault-data) user)
    false
  )
)