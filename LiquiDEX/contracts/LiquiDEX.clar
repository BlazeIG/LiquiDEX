;; LiquiDEX - Bitcoin-Secured Decentralized Exchange Protocol
;; Automated market maker implementation on Stacks blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-pool-exists (err u306))
(define-constant err-pool-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant fee-denominator u1000)
(define-constant trading-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var pool-counter uint u0)

;; Storage Maps
(define-map trading-pools
  { pool-id: uint }
  {
    asset-x: principal,
    asset-y: principal,
    balance-x: uint,
    balance-y: uint,
    total-supply: uint
  }
)

(define-map provider-stakes
  { pool-id: uint, provider: principal }
  { stake-amount: uint }
)

(define-map pool-registry
  { owner: principal, asset-x: principal, asset-y: principal }
  { pool-id: uint }
)

;; Read-only Functions

(define-read-only (get-pool-data (pool-id uint))
  (map-get? trading-pools { pool-id: pool-id })
)

(define-read-only (get-stake-amount (pool-id uint) (provider principal))
  (default-to 
    { stake-amount: u0 }
    (map-get? provider-stakes { pool-id: pool-id, provider: provider })
  )
)

(define-read-only (lookup-pool (asset-x principal) (asset-y principal))
  (map-get? pool-registry { owner: contract-owner, asset-x: asset-x, asset-y: asset-y })
)

(define-read-only (compute-output-amount (input-amount uint) (input-balance uint) (output-balance uint))
  (let
    (
      (amount-with-fee (- (* input-amount (- fee-denominator trading-fee)) u0))
      (numerator (* amount-with-fee output-balance))
      (denominator (+ (* input-balance fee-denominator) amount-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (quote-swap (pool-id uint) (input-asset principal) (input-amount uint))
  (let
    (
      (pool-data (unwrap! (get-pool-data pool-id) err-pool-not-found))
      (asset-x (get asset-x pool-data))
      (asset-y (get asset-y pool-data))
      (balance-x (get balance-x pool-data))
      (balance-y (get balance-y pool-data))
    )
    (if (is-eq input-asset asset-x)
      (compute-output-amount input-amount balance-x balance-y)
      (if (is-eq input-asset asset-y)
        (compute-output-amount input-amount balance-y balance-x)
        err-pool-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-uint (a uint) (b uint))
  (if (< a b) a b)
)

;; Public Functions

(define-public (initialize-pool (asset-x principal) (asset-y principal) (deposit-x uint) (deposit-y uint))
  (let
    (
      (pool-id (var-get pool-counter))
      (liquidity-tokens (sqrti (* deposit-x deposit-y)))
    )
    (asserts! (> deposit-x u0) err-zero-amount)
    (asserts! (> deposit-y u0) err-zero-amount)
    (asserts! (is-none (lookup-pool asset-x asset-y)) err-pool-exists)
    
    ;; Initialize trading pool
    (map-set trading-pools
      { pool-id: pool-id }
      {
        asset-x: asset-x,
        asset-y: asset-y,
        balance-x: deposit-x,
        balance-y: deposit-y,
        total-supply: liquidity-tokens
      }
    )
    
    ;; Register in pool registry
    (map-set pool-registry
      { owner: contract-owner, asset-x: asset-x, asset-y: asset-y }
      { pool-id: pool-id }
    )
    
    ;; Mint liquidity tokens to creator
    (map-set provider-stakes
      { pool-id: pool-id, provider: tx-sender }
      { stake-amount: liquidity-tokens }
    )
    
    ;; Increment pool counter
    (var-set pool-counter (+ pool-id u1))
    
    (ok pool-id)
  )
)

(define-public (add-liquidity (pool-id uint) (deposit-x uint) (deposit-y uint) (min-liquidity uint))
  (let
    (
      (pool-data (unwrap! (get-pool-data pool-id) err-pool-not-found))
      (balance-x (get balance-x pool-data))
      (balance-y (get balance-y pool-data))
      (total-supply (get total-supply pool-data))
      (liquidity-minted (min-uint 
        (/ (* deposit-x total-supply) balance-x)
        (/ (* deposit-y total-supply) balance-y)
      ))
      (current-stake (get stake-amount (get-stake-amount pool-id tx-sender)))
    )
    (asserts! (> deposit-x u0) err-zero-amount)
    (asserts! (> deposit-y u0) err-zero-amount)
    (asserts! (>= liquidity-minted min-liquidity) err-slippage-exceeded)
    
    ;; Update pool balances
    (map-set trading-pools
      { pool-id: pool-id }
      (merge pool-data {
        balance-x: (+ balance-x deposit-x),
        balance-y: (+ balance-y deposit-y),
        total-supply: (+ total-supply liquidity-minted)
      })
    )
    
    ;; Update provider stake
    (map-set provider-stakes
      { pool-id: pool-id, provider: tx-sender }
      { stake-amount: (+ current-stake liquidity-minted) }
    )
    
    (ok liquidity-minted)
  )
)

(define-public (withdraw-liquidity (pool-id uint) (liquidity-burned uint) (min-x uint) (min-y uint))
  (let
    (
      (pool-data (unwrap! (get-pool-data pool-id) err-pool-not-found))
      (balance-x (get balance-x pool-data))
      (balance-y (get balance-y pool-data))
      (total-supply (get total-supply pool-data))
      (current-stake (get stake-amount (get-stake-amount pool-id tx-sender)))
      (withdrawn-x (/ (* liquidity-burned balance-x) total-supply))
      (withdrawn-y (/ (* liquidity-burned balance-y) total-supply))
    )
    (asserts! (> liquidity-burned u0) err-zero-amount)
    (asserts! (>= current-stake liquidity-burned) err-insufficient-balance)
    (asserts! (>= withdrawn-x min-x) err-slippage-exceeded)
    (asserts! (>= withdrawn-y min-y) err-slippage-exceeded)
    
    ;; Update pool balances
    (map-set trading-pools
      { pool-id: pool-id }
      (merge pool-data {
        balance-x: (- balance-x withdrawn-x),
        balance-y: (- balance-y withdrawn-y),
        total-supply: (- total-supply liquidity-burned)
      })
    )
    
    ;; Update provider stake
    (map-set provider-stakes
      { pool-id: pool-id, provider: tx-sender }
      { stake-amount: (- current-stake liquidity-burned) }
    )
    
    (ok { withdrawn-x: withdrawn-x, withdrawn-y: withdrawn-y })
  )
)

(define-public (swap-x-for-y (pool-id uint) (amount-in uint) (min-amount-out uint))
  (let
    (
      (pool-data (unwrap! (get-pool-data pool-id) err-pool-not-found))
      (balance-x (get balance-x pool-data))
      (balance-y (get balance-y pool-data))
      (amount-out (unwrap! (compute-output-amount amount-in balance-x balance-y) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-amount-out) err-slippage-exceeded)
    
    ;; Update pool balances
    (map-set trading-pools
      { pool-id: pool-id }
      (merge pool-data {
        balance-x: (+ balance-x amount-in),
        balance-y: (- balance-y amount-out)
      })
    )
    
    (ok amount-out)
  )
)

(define-public (swap-y-for-x (pool-id uint) (amount-in uint) (min-amount-out uint))
  (let
    (
      (pool-data (unwrap! (get-pool-data pool-id) err-pool-not-found))
      (balance-x (get balance-x pool-data))
      (balance-y (get balance-y pool-data))
      (amount-out (unwrap! (compute-output-amount amount-in balance-y balance-x) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-amount-out) err-slippage-exceeded)
    
    ;; Update pool balances
    (map-set trading-pools
      { pool-id: pool-id }
      (merge pool-data {
        balance-x: (- balance-x amount-out),
        balance-y: (+ balance-y amount-in)
      })
    )
    
    (ok amount-out)
  )
)