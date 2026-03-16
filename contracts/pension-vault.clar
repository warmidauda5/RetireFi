;; RetireFi Pension Vault Smart Contract
;; A decentralized pension system for long-term savings with vesting schedules

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u1000))
(define-constant ERR-VAULT-NOT-FOUND (err u1001))
(define-constant ERR-VAULT-ALREADY-EXISTS (err u1002))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1003))
(define-constant ERR-INVALID-AMOUNT (err u1004))
(define-constant ERR-INVALID-VESTING-PERIOD (err u1005))
(define-constant ERR-NOT-VESTED (err u1006))
(define-constant ERR-INVALID-BENEFICIARY (err u1007))
(define-constant ERR-TRANSFER-FAILED (err u1008))
(define-constant ERR-VAULT-ACTIVE (err u1009))
(define-constant ERR-NOT-BENEFICIARY (err u1010))

;; Configuration constants
(define-constant MIN-VESTING-MONTHS u12)     ;; Minimum 1 year
(define-constant MAX-VESTING-MONTHS u480)    ;; Maximum 40 years
(define-constant MIN-DEPOSIT u1000000)       ;; Minimum 1 STX (in microSTX)
(define-constant EMERGENCY-PENALTY-RATE u15) ;; 15% penalty for early withdrawal
(define-constant BLOCKS-PER-MONTH u4320)     ;; Approximate blocks per month (144 blocks/day * 30 days)
(define-constant INHERITANCE-DELAY-BLOCKS u144000) ;; ~1000 days for inheritance claim

;; ========================================
;; DATA STRUCTURES
;; ========================================

;; Vault structure to store user pension data
(define-map vaults principal {
  total-deposited: uint,
  creation-block: uint,
  vesting-months: uint,
  beneficiary: principal,
  last-activity-block: uint,
  is-active: bool
})

;; Track total deposits across all vaults
(define-data-var total-system-deposits uint u0)

;; Track contract owner for administrative functions
(define-data-var contract-owner principal tx-sender)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Calculate how much of the vault is vested based on time elapsed
(define-private (calculate-vested-amount (vault-data {total-deposited: uint, creation-block: uint, vesting-months: uint, beneficiary: principal, last-activity-block: uint, is-active: bool}))
  (let (
    (blocks-elapsed (- burn-block-height (get creation-block vault-data)))
    (total-vesting-blocks (* (get vesting-months vault-data) BLOCKS-PER-MONTH))
    (total-deposited (get total-deposited vault-data))
  )
    (if (>= blocks-elapsed total-vesting-blocks)
      total-deposited
      (/ (* total-deposited blocks-elapsed) total-vesting-blocks)
    )
  )
)

;; Calculate penalty for emergency withdrawal
(define-private (calculate-penalty-amount (amount uint))
  (/ (* amount EMERGENCY-PENALTY-RATE) u100)
)

;; Check if caller is vault owner
(define-private (is-vault-owner (owner principal))
  (is-eq tx-sender owner)
)

;; Validate vesting period
(define-private (is-valid-vesting-period (months uint))
  (and (>= months MIN-VESTING-MONTHS) (<= months MAX-VESTING-MONTHS))
)

;; Update last activity block for inheritance tracking
(define-private (update-last-activity (owner principal))
  (match (map-get? vaults owner)
    vault-data
    (begin
      (map-set vaults owner 
        (merge vault-data { last-activity-block: burn-block-height })
      )
      (ok true)
    )
    (err ERR-VAULT-NOT-FOUND)
  )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get vault information for a specific owner
(define-read-only (get-vault-info (owner principal))
  (map-get? vaults owner)
)

;; Get caller's vault information
(define-read-only (get-my-vault-info)
  (get-vault-info tx-sender)
)

;; Calculate how much the caller can withdraw
(define-read-only (get-my-vested-amount)
  (match (get-my-vault-info)
    vault-data (ok (calculate-vested-amount vault-data))
    (err ERR-VAULT-NOT-FOUND)
  )
)

;; Calculate vested amount for specific owner
(define-read-only (get-vested-amount (owner principal))
  (match (get-vault-info owner)
    vault-data (ok (calculate-vested-amount vault-data))
    (err ERR-VAULT-NOT-FOUND)
  )
)

;; Calculate penalty for emergency withdrawal
(define-read-only (calculate-penalty (amount uint))
  (ok (calculate-penalty-amount amount))
)

;; Get total system deposits
(define-read-only (get-total-system-deposits)
  (var-get total-system-deposits)
)

;; Check if account is inactive for inheritance
(define-read-only (is-account-inactive (owner principal))
  (match (get-vault-info owner)
    vault-data
    (> (- burn-block-height (get last-activity-block vault-data)) INHERITANCE-DELAY-BLOCKS)
    false
  )
)

;; Get contract version
(define-read-only (get-contract-version)
  "1.0.0"
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Create a new pension vault
(define-public (create-vault (vesting-months uint) (beneficiary principal))
  (let (
    (caller tx-sender)
  )
    ;; Validate inputs
    (asserts! (is-none (get-vault-info caller)) ERR-VAULT-ALREADY-EXISTS)
    (asserts! (is-valid-vesting-period vesting-months) ERR-INVALID-VESTING-PERIOD)
    (asserts! (not (is-eq caller beneficiary)) ERR-INVALID-BENEFICIARY)
    
    ;; Create vault
    (map-set vaults caller {
      total-deposited: u0,
      creation-block: burn-block-height,
      vesting-months: vesting-months,
      beneficiary: beneficiary,
      last-activity-block: burn-block-height,
      is-active: true
    })
    
    (ok true)
  )
)

;; Deposit funds into caller's vault
(define-public (deposit (amount uint))
  (let (
    (caller tx-sender)
  )
    ;; Validate inputs
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= amount MIN-DEPOSIT) ERR-INVALID-AMOUNT)
    
    ;; Get existing vault or create error
    (match (get-vault-info caller)
      vault-data
      (begin
        ;; Transfer STX from caller to contract
        (try! (stx-transfer? amount caller (as-contract tx-sender)))
        
        ;; Update vault data
        (map-set vaults caller
          (merge vault-data {
            total-deposited: (+ (get total-deposited vault-data) amount),
            last-activity-block: burn-block-height
          })
        )
        
        ;; Update total system deposits
        (var-set total-system-deposits (+ (var-get total-system-deposits) amount))
        
        (ok amount)
      )
      ERR-VAULT-NOT-FOUND
    )
  )
)

;; Withdraw vested funds
(define-public (withdraw (amount uint))
  (let (
    (caller tx-sender)
  )
    ;; Validate inputs
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Get vault data
    (match (get-vault-info caller)
      vault-data
      (let (
        (vested-amount (calculate-vested-amount vault-data))
        (current-deposited (get total-deposited vault-data))
      )
        ;; Validate withdrawal amount
        (asserts! (<= amount vested-amount) ERR-NOT-VESTED)
        (asserts! (<= amount current-deposited) ERR-INSUFFICIENT-BALANCE)
        
        ;; Transfer STX from contract to caller
        (try! (as-contract (stx-transfer? amount tx-sender caller)))
        
        ;; Update vault data
        (map-set vaults caller
          (merge vault-data {
            total-deposited: (- current-deposited amount),
            last-activity-block: burn-block-height
          })
        )
        
        ;; Update total system deposits
        (var-set total-system-deposits (- (var-get total-system-deposits) amount))
        
        (ok amount)
      )
      ERR-VAULT-NOT-FOUND
    )
  )
)

;; Emergency withdrawal with penalty
(define-public (emergency-withdraw (amount uint))
  (let (
    (caller tx-sender)
  )
    ;; Validate inputs
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Get vault data
    (match (get-vault-info caller)
      vault-data
      (let (
        (current-deposited (get total-deposited vault-data))
        (penalty (calculate-penalty-amount amount))
        (withdrawal-amount (- amount penalty))
      )
        ;; Validate withdrawal amount
        (asserts! (<= amount current-deposited) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer STX from contract to caller (minus penalty)
        (try! (as-contract (stx-transfer? withdrawal-amount tx-sender caller)))
        
        ;; Update vault data
        (map-set vaults caller
          (merge vault-data {
            total-deposited: (- current-deposited amount),
            last-activity-block: burn-block-height
          })
        )
        
        ;; Update total system deposits (penalty stays in contract)
        (var-set total-system-deposits (- (var-get total-system-deposits) withdrawal-amount))
        
        (ok { withdrawn: withdrawal-amount, penalty: penalty })
      )
      ERR-VAULT-NOT-FOUND
    )
  )
)

;; Update beneficiary
(define-public (update-beneficiary (new-beneficiary principal))
  (let (
    (caller tx-sender)
  )
    ;; Validate beneficiary
    (asserts! (not (is-eq caller new-beneficiary)) ERR-INVALID-BENEFICIARY)
    
    ;; Get vault data
    (match (get-vault-info caller)
      vault-data
      (begin
        ;; Update vault data
        (map-set vaults caller
          (merge vault-data {
            beneficiary: new-beneficiary,
            last-activity-block: burn-block-height
          })
        )
        
        (ok new-beneficiary)
      )
      ERR-VAULT-NOT-FOUND
    )
  )
)

;; Beneficiary can claim inheritance if account is inactive
(define-public (claim-inheritance (vault-owner principal))
  (let (
    (caller tx-sender)
  )
    ;; Get vault data
    (match (get-vault-info vault-owner)
      vault-data
      (let (
        (beneficiary (get beneficiary vault-data))
        (total-deposited (get total-deposited vault-data))
      )
        ;; Validate caller is beneficiary
        (asserts! (is-eq caller beneficiary) ERR-NOT-BENEFICIARY)
        
        ;; Validate account is inactive
        (asserts! (is-account-inactive vault-owner) ERR-VAULT-ACTIVE)
        
        ;; Validate there are funds to claim
        (asserts! (> total-deposited u0) ERR-INSUFFICIENT-BALANCE)
        
        ;; Transfer all funds to beneficiary
        (try! (as-contract (stx-transfer? total-deposited tx-sender caller)))
        
        ;; Mark vault as inactive and clear deposits
        (map-set vaults vault-owner
          (merge vault-data {
            total-deposited: u0,
            is-active: false
          })
        )
        
        ;; Update total system deposits
        (var-set total-system-deposits (- (var-get total-system-deposits) total-deposited))
        
        (ok total-deposited)
      )
      ERR-VAULT-NOT-FOUND
    )
  )
)

;; Ping function to update last activity (prevents inheritance claims)
(define-public (ping)
  (begin
    (try! (update-last-activity tx-sender))
    (ok true)
  )
)

