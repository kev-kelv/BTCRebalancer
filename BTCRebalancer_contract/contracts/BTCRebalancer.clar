
;; title: BTCRebalancer
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool for automated Bitcoin portfolio rebalancing
;; description: A decentralized liquidity pool that enables automated rebalancing of Bitcoin-based assets across different chains

;; traits
(define-trait sip-010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; token definitions
(define-fungible-token btc-rebalancer-token)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1001))
(define-constant ERR_INSUFFICIENT_BALANCE (err u1002))
(define-constant ERR_INVALID_AMOUNT (err u1003))
(define-constant ERR_POOL_NOT_FOUND (err u1004))
(define-constant ERR_SLIPPAGE_EXCEEDED (err u1005))
(define-constant ERR_INSUFFICIENT_LIQUIDITY (err u1006))
(define-constant ERR_INVALID_RATIO (err u1007))
(define-constant ERR_REBALANCE_THRESHOLD_NOT_MET (err u1008))

;; Pool configuration constants
(define-constant PRECISION u1000000) ;; 6 decimal precision
(define-constant MIN_LIQUIDITY u1000)
(define-constant REBALANCE_THRESHOLD u50000) ;; 5% threshold (50000/1000000)
(define-constant FEE_RATE u3000) ;; 0.3% fee (3000/1000000)

;; data vars
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var total-value-locked uint u0)
(define-data-var rebalance-enabled bool true)
(define-data-var emergency-shutdown bool false)

;; data maps
(define-map pools
  { pool-id: uint }
  {
    token-a: principal,
    token-b: principal,
    reserve-a: uint,
    reserve-b: uint,
    total-shares: uint,
    last-rebalance: uint,
    target-ratio: uint ;; ratio of token-a to total pool (in PRECISION units)
  }
)

(define-map liquidity-providers
  { pool-id: uint, provider: principal }
  { shares: uint }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-map rebalance-history
  { pool-id: uint, rebalance-block: uint }
  {
    old-ratio: uint,
    new-ratio: uint,
    amount-swapped: uint,
    timestamp: uint
  }
)

;; Pool counter
(define-data-var next-pool-id uint u1)

;; private functions

;; Calculate square root using a simplified approach
(define-private (sqrt (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      (/ (+ (/ n u10) u10) u2) ;; Approximation for larger numbers
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; public functions

;; Initialize a new liquidity pool
(define-public (create-pool (token-a principal) (token-b principal) (initial-a uint) (initial-b uint) (target-ratio uint))
  (let
    (
      (pool-id (var-get next-pool-id))
      (caller tx-sender)
    )
    (asserts! (> initial-a u0) ERR_INVALID_AMOUNT)
    (asserts! (> initial-b u0) ERR_INVALID_AMOUNT)
    (asserts! (<= target-ratio PRECISION) ERR_INVALID_RATIO)
    (asserts! (> target-ratio u0) ERR_INVALID_RATIO)
    (asserts! (not (var-get emergency-shutdown)) ERR_UNAUTHORIZED)

    ;; Calculate initial shares based on geometric mean
    (let
      (
        (initial-shares (sqrt (* initial-a initial-b)))
      )
      ;; Create the pool
      (map-set pools
        { pool-id: pool-id }
        {
          token-a: token-a,
          token-b: token-b,
          reserve-a: initial-a,
          reserve-b: initial-b,
          total-shares: initial-shares,
          last-rebalance: block-height,
          target-ratio: target-ratio
        }
      )

      ;; Set initial liquidity provider shares
      (map-set liquidity-providers
        { pool-id: pool-id, provider: caller }
        { shares: initial-shares }
      )

      ;; Update pool counter
      (var-set next-pool-id (+ pool-id u1))

      ;; Update TVL
      (var-set total-value-locked (+ (var-get total-value-locked) initial-a initial-b))

      (ok pool-id)
    )
  )
)

;; Add liquidity to an existing pool
(define-public (add-liquidity (pool-id uint) (amount-a uint) (amount-b uint) (min-shares uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (caller tx-sender)
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (total-shares (get total-shares pool))
    )
    (asserts! (> amount-a u0) ERR_INVALID_AMOUNT)
    (asserts! (> amount-b u0) ERR_INVALID_AMOUNT)
    (asserts! (not (var-get emergency-shutdown)) ERR_UNAUTHORIZED)

    ;; Calculate shares to mint based on proportion
    (let
      (
        (shares-from-a (/ (* amount-a total-shares) reserve-a))
        (shares-from-b (/ (* amount-b total-shares) reserve-b))
        (shares-to-mint (if (<= shares-from-a shares-from-b) shares-from-a shares-from-b))
      )
      (asserts! (>= shares-to-mint min-shares) ERR_SLIPPAGE_EXCEEDED)

      ;; Update pool reserves
      (map-set pools
        { pool-id: pool-id }
        (merge pool {
          reserve-a: (+ reserve-a amount-a),
          reserve-b: (+ reserve-b amount-b),
          total-shares: (+ total-shares shares-to-mint)
        })
      )

      ;; Update liquidity provider shares
      (let
        (
          (current-shares (default-to u0 (get shares (map-get? liquidity-providers { pool-id: pool-id, provider: caller }))))
        )
        (map-set liquidity-providers
          { pool-id: pool-id, provider: caller }
          { shares: (+ current-shares shares-to-mint) }
        )
      )

      ;; Update TVL
      (var-set total-value-locked (+ (var-get total-value-locked) amount-a amount-b))

      (ok shares-to-mint)
    )
  )
)

;; Remove liquidity from a pool
(define-public (remove-liquidity (pool-id uint) (shares uint) (min-amount-a uint) (min-amount-b uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (caller tx-sender)
      (user-shares (default-to u0 (get shares (map-get? liquidity-providers { pool-id: pool-id, provider: caller }))))
      (reserve-a (get reserve-a pool))
      (reserve-b (get reserve-b pool))
      (total-shares (get total-shares pool))
    )
    (asserts! (> shares u0) ERR_INVALID_AMOUNT)
    (asserts! (>= user-shares shares) ERR_INSUFFICIENT_BALANCE)
    (asserts! (not (var-get emergency-shutdown)) ERR_UNAUTHORIZED)

    ;; Calculate amounts to return
    (let
      (
        (amount-a (/ (* shares reserve-a) total-shares))
        (amount-b (/ (* shares reserve-b) total-shares))
      )
      (asserts! (>= amount-a min-amount-a) ERR_SLIPPAGE_EXCEEDED)
      (asserts! (>= amount-b min-amount-b) ERR_SLIPPAGE_EXCEEDED)

      ;; Update pool reserves
      (map-set pools
        { pool-id: pool-id }
        (merge pool {
          reserve-a: (- reserve-a amount-a),
          reserve-b: (- reserve-b amount-b),
          total-shares: (- total-shares shares)
        })
      )

      ;; Update liquidity provider shares
      (map-set liquidity-providers
        { pool-id: pool-id, provider: caller }
        { shares: (- user-shares shares) }
      )

      ;; Update TVL
      (var-set total-value-locked (- (var-get total-value-locked) amount-a amount-b))

      (ok { amount-a: amount-a, amount-b: amount-b })
    )
  )
)

;; Swap tokens in a pool
(define-public (swap (pool-id uint) (token-in principal) (amount-in uint) (min-amount-out uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (caller tx-sender)
    )
    (asserts! (> amount-in u0) ERR_INVALID_AMOUNT)
    (asserts! (not (var-get emergency-shutdown)) ERR_UNAUTHORIZED)

    (let
      (
        (token-a (get token-a pool))
        (token-b (get token-b pool))
        (reserve-a (get reserve-a pool))
        (reserve-b (get reserve-b pool))
      )
      (if (is-eq token-in token-a)
        ;; Swapping token-a for token-b
        (let
          (
            (amount-in-with-fee (- amount-in (/ (* amount-in FEE_RATE) PRECISION)))
            (amount-out (/ (* amount-in-with-fee reserve-b) (+ reserve-a amount-in-with-fee)))
          )
          (asserts! (>= amount-out min-amount-out) ERR_SLIPPAGE_EXCEEDED)
          (asserts! (< amount-out reserve-b) ERR_INSUFFICIENT_LIQUIDITY)

          ;; Update pool reserves
          (map-set pools
            { pool-id: pool-id }
            (merge pool {
              reserve-a: (+ reserve-a amount-in),
              reserve-b: (- reserve-b amount-out)
            })
          )

          (ok amount-out)
        )
        ;; Swapping token-b for token-a
        (if (is-eq token-in token-b)
          (let
            (
              (amount-in-with-fee (- amount-in (/ (* amount-in FEE_RATE) PRECISION)))
              (amount-out (/ (* amount-in-with-fee reserve-a) (+ reserve-b amount-in-with-fee)))
            )
            (asserts! (>= amount-out min-amount-out) ERR_SLIPPAGE_EXCEEDED)
            (asserts! (< amount-out reserve-a) ERR_INSUFFICIENT_LIQUIDITY)

            ;; Update pool reserves
            (map-set pools
              { pool-id: pool-id }
              (merge pool {
                reserve-a: (- reserve-a amount-out),
                reserve-b: (+ reserve-b amount-in)
              })
            )

            (ok amount-out)
          )
          ERR_INVALID_AMOUNT
        )
      )
    )
  )
)

;; Trigger rebalancing for a pool
(define-public (rebalance-pool (pool-id uint))
  (let
    (
      (pool (unwrap! (map-get? pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
      (caller tx-sender)
    )
    (asserts! (var-get rebalance-enabled) ERR_UNAUTHORIZED)
    (asserts! (not (var-get emergency-shutdown)) ERR_UNAUTHORIZED)

    (let
      (
        (reserve-a (get reserve-a pool))
        (reserve-b (get reserve-b pool))
        (target-ratio (get target-ratio pool))
        (total-value (+ reserve-a reserve-b))
        (current-ratio (/ (* reserve-a PRECISION) total-value))
        (ratio-diff (if (>= current-ratio target-ratio)
                      (- current-ratio target-ratio)
                      (- target-ratio current-ratio)))
      )

      ;; Check if rebalancing is needed
      (asserts! (>= ratio-diff REBALANCE_THRESHOLD) ERR_REBALANCE_THRESHOLD_NOT_MET)

      ;; Calculate rebalancing amounts
      (let
        (
          (target-amount-a (/ (* total-value target-ratio) PRECISION))
          (amount-to-swap (if (> reserve-a target-amount-a)
                           (- reserve-a target-amount-a)
                           (- target-amount-a reserve-a)))
        )

        ;; Perform internal swap for rebalancing
        (if (> reserve-a target-amount-a)
          ;; Swap excess token-a for token-b
          (let
            (
              (amount-out (/ (* amount-to-swap reserve-b) (+ reserve-a amount-to-swap)))
            )
            (map-set pools
              { pool-id: pool-id }
              (merge pool {
                reserve-a: (- reserve-a amount-to-swap),
                reserve-b: (+ reserve-b amount-out),
                last-rebalance: block-height
              })
            )

            ;; Record rebalance history
            (map-set rebalance-history
              { pool-id: pool-id, rebalance-block: block-height }
              {
                old-ratio: current-ratio,
                new-ratio: target-ratio,
                amount-swapped: amount-to-swap,
                timestamp: block-height
              }
            )

            (ok amount-to-swap)
          )
          ;; Swap token-b for token-a
          (let
            (
              (amount-out (/ (* amount-to-swap reserve-a) (+ reserve-b amount-to-swap)))
            )
            (map-set pools
              { pool-id: pool-id }
              (merge pool {
                reserve-a: (+ reserve-a amount-out),
                reserve-b: (- reserve-b amount-to-swap),
                last-rebalance: block-height
              })
            )

            ;; Record rebalance history
            (map-set rebalance-history
              { pool-id: pool-id, rebalance-block: block-height }
              {
                old-ratio: current-ratio,
                new-ratio: target-ratio,
                amount-swapped: amount-to-swap,
                timestamp: block-height
              }
            )

            (ok amount-to-swap)
          )
        )
      )
    )
  )
)

;; Emergency functions (only contract owner)
(define-public (set-emergency-shutdown (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (var-set emergency-shutdown enabled)
    (ok enabled)
  )
)

(define-public (set-rebalance-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (var-set rebalance-enabled enabled)
    (ok enabled)
  )
)

;; read only functions

(define-read-only (get-pool-info (pool-id uint))
  (map-get? pools { pool-id: pool-id })
)

(define-read-only (get-user-shares (pool-id uint) (user principal))
  (default-to u0 (get shares (map-get? liquidity-providers { pool-id: pool-id, provider: user })))
)

(define-read-only (get-total-value-locked)
  (var-get total-value-locked)
)

(define-read-only (calculate-swap-output (pool-id uint) (token-in principal) (amount-in uint))
  (match (map-get? pools { pool-id: pool-id })
    pool
    (let
      (
        (token-a (get token-a pool))
        (reserve-a (get reserve-a pool))
        (reserve-b (get reserve-b pool))
        (amount-in-with-fee (- amount-in (/ (* amount-in FEE_RATE) PRECISION)))
      )
      (if (is-eq token-in token-a)
        (ok (/ (* amount-in-with-fee reserve-b) (+ reserve-a amount-in-with-fee)))
        (ok (/ (* amount-in-with-fee reserve-a) (+ reserve-b amount-in-with-fee)))
      )
    )
    ERR_POOL_NOT_FOUND
  )
)

(define-read-only (get-pool-ratio (pool-id uint))
  (match (map-get? pools { pool-id: pool-id })
    pool
    (let
      (
        (reserve-a (get reserve-a pool))
        (reserve-b (get reserve-b pool))
        (total-value (+ reserve-a reserve-b))
      )
      (if (> total-value u0)
        (ok (/ (* reserve-a PRECISION) total-value))
        (ok u0)
      )
    )
    ERR_POOL_NOT_FOUND
  )
)

(define-read-only (needs-rebalancing (pool-id uint))
  (match (map-get? pools { pool-id: pool-id })
    pool
    (let
      (
        (reserve-a (get reserve-a pool))
        (reserve-b (get reserve-b pool))
        (target-ratio (get target-ratio pool))
        (total-value (+ reserve-a reserve-b))
        (current-ratio (/ (* reserve-a PRECISION) total-value))
        (ratio-diff (if (>= current-ratio target-ratio)
                      (- current-ratio target-ratio)
                      (- target-ratio current-ratio)))
      )
      (ok (>= ratio-diff REBALANCE_THRESHOLD))
    )
    ERR_POOL_NOT_FOUND
  )
)

(define-read-only (get-rebalance-history (pool-id uint) (rebalance-block uint))
  (map-get? rebalance-history { pool-id: pool-id, rebalance-block: rebalance-block })
)
