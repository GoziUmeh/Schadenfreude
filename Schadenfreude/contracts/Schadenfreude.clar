;; Schadenfreude - Competitive Asset Pleasure Smart Contract
;; A subsidiary contract to GameAssets focusing on competitive gaming mechanics
;; and deriving pleasure from outperforming opponents with superior assets

;; Contract constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_NOT_FOUND (err u301))
(define-constant ERR_ALREADY_EXISTS (err u302))
(define-constant ERR_INVALID_COMPETITION (err u303))
(define-constant ERR_COMPETITION_ENDED (err u304))
(define-constant ERR_COMPETITION_ACTIVE (err u305))
(define-constant ERR_INSUFFICIENT_ASSETS (err u306))
(define-constant ERR_INVALID_PARTICIPANT (err u307))
(define-constant ERR_ALREADY_PARTICIPATED (err u308))
(define-constant ERR_INVALID_WAGER (err u309))
(define-constant ERR_COMPETITION_NOT_STARTED (err u310))
(define-constant ERR_INVALID_SCORE (err u311))
(define-constant ERR_ALREADY_CLAIMED (err u312))
(define-constant ERR_NO_REWARDS (err u313))
(define-constant ERR_INVALID_DURATION (err u314))
(define-constant ERR_ASSET_NOT_ELIGIBLE (err u315))

;; Contract variables
(define-data-var contract-owner principal CONTRACT_OWNER)
(define-data-var total-competitions uint u0)
(define-data-var total-participants uint u0)
(define-data-var global-competition-id uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% platform fee
(define-data-var minimum-wager uint u1000000) ;; 1 STX minimum wager
(define-data-var schadenfreude-multiplier uint u150) ;; 1.5x multiplier for pleasure points

;; Competition types enum
(define-constant COMP_TYPE_ASSET_BATTLE u1)
(define-constant COMP_TYPE_COLLECTION_RACE u2)
(define-constant COMP_TYPE_RARITY_CONTEST u3)
(define-constant COMP_TYPE_USAGE_CHALLENGE u4)
(define-constant COMP_TYPE_TRADING_TOURNAMENT u5)
(define-constant COMP_TYPE_ENDURANCE_TEST u6)

;; Competition status enum
(define-constant STATUS_PENDING u1)
(define-constant STATUS_ACTIVE u2)
(define-constant STATUS_COMPLETED u3)
(define-constant STATUS_CANCELLED u4)

;; Pleasure types enum for schadenfreude mechanics
(define-constant PLEASURE_TYPE_DOMINATION u1)
(define-constant PLEASURE_TYPE_HUMILIATION u2)
(define-constant PLEASURE_TYPE_SUPERIORITY u3)
(define-constant PLEASURE_TYPE_VINDICATION u4)

;; Data structures
(define-map competitions
  { competition-id: uint }
  {
    creator: principal,
    name: (string-ascii 64),
    description: (string-ascii 256),
    competition-type: uint,
    entry-fee: uint,
    prize-pool: uint,
    max-participants: uint,
    current-participants: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    winner: (optional principal),
    required-asset-types: (list 10 uint),
    minimum-asset-rarity: uint,
    created-at: uint,
    pleasure-multiplier: uint,
    is-winner-takes-all: bool
  }
)

(define-map competition-participants
  { competition-id: uint, participant: principal }
  {
    assets-entered: (list 20 uint),
    entry-timestamp: uint,
    score: uint,
    rank: uint,
    pleasure-points: uint,
    has-claimed-rewards: bool,
    wager-amount: uint,
    battles-won: uint,
    battles-lost: uint,
    assets-dominated: uint,
    opponents-humiliated: uint,
    superiority-moments: uint
  }
)

(define-map participant-stats
  { participant: principal }
  {
    total-competitions: uint,
    competitions-won: uint,
    total-pleasure-points: uint,
    current-streak: uint,
    best-streak: uint,
    total-earnings: uint,
    total-losses: uint,
    schadenfreude-level: uint
  }
)

(define-map competition-leaderboard
  { competition-id: uint, rank: uint }
  {
    participant: principal,
    score: uint,
    pleasure-points: uint,
    final-rank: uint
  }
)

(define-map asset-battle-history
  { competition-id: uint, battle-id: uint }
  {
    attacker: principal,
    defender: principal,
    attacker-asset: uint,
    defender-asset: uint,
    winner: principal,
    battle-score: uint,
    pleasure-gained: uint,
    battle-timestamp: uint,
    battle-type: (string-ascii 32)
  }
)

(define-map competition-rewards
  { competition-id: uint }
  {
    first-place: uint,
    second-place: uint,
    third-place: uint,
    participation-reward: uint,
    pleasure-point-bonus: uint
  }
)

(define-map schadenfreude-achievements
  { participant: principal, achievement-id: uint }
  {
    achievement-name: (string-ascii 64),
    description: (string-ascii 128),
    unlocked-at: uint,
    pleasure-points-awarded: uint,
    rarity-level: uint
  }
)

;; Read-only functions

(define-read-only (get-competition (competition-id uint))
  (map-get? competitions { competition-id: competition-id })
)

(define-read-only (get-participant-data (competition-id uint) (participant principal))
  (map-get? competition-participants { competition-id: competition-id, participant: participant })
)

(define-read-only (get-participant-stats (participant principal))
  (map-get? participant-stats { participant: participant })
)

(define-read-only (get-leaderboard-entry (competition-id uint) (rank uint))
  (map-get? competition-leaderboard { competition-id: competition-id, rank: rank })
)

(define-read-only (get-battle-history (competition-id uint) (battle-id uint))
  (map-get? asset-battle-history { competition-id: competition-id, battle-id: battle-id })
)

(define-read-only (is-competition-active (competition-id uint))
  (match (map-get? competitions { competition-id: competition-id })
    comp-data 
      (and 
        (is-eq (get status comp-data) STATUS_ACTIVE)
        (>= stacks-block-height (get start-block comp-data))
        (< stacks-block-height (get end-block comp-data))
      )
    false
  )
)

(define-read-only (can-participate (competition-id uint) (participant principal))
  (match (map-get? competitions { competition-id: competition-id })
    comp-data
      (and
        (is-eq (get status comp-data) STATUS_PENDING)
        (< (get current-participants comp-data) (get max-participants comp-data))
        (is-none (map-get? competition-participants { competition-id: competition-id, participant: participant }))
      )
    false
  )
)

(define-read-only (calculate-pleasure-points (base-score uint) (competition-type uint) (performance-bonus uint))
  (let (
    (type-multiplier (if (is-eq competition-type COMP_TYPE_ASSET_BATTLE) u200 u100))
    (base-pleasure (* base-score type-multiplier))
    (bonus-pleasure (* performance-bonus (var-get schadenfreude-multiplier)))
  )
    (/ (+ base-pleasure bonus-pleasure) u100)
  )
)

(define-read-only (get-schadenfreude-level (participant principal))
  (match (map-get? participant-stats { participant: participant })
    stats (get schadenfreude-level stats)
    u0
  )
)

(define-read-only (get-total-competitions)
  (var-get total-competitions)
)

(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

(define-read-only (get-competition-rewards (competition-id uint))
  (map-get? competition-rewards { competition-id: competition-id })
)

;; Private functions

(define-private (generate-competition-id)
  (let ((new-id (+ (var-get global-competition-id) u1)))
    (var-set global-competition-id new-id)
    new-id
  )
)

(define-private (validate-competition-type (comp-type uint))
  (and
    (>= comp-type COMP_TYPE_ASSET_BATTLE)
    (<= comp-type COMP_TYPE_ENDURANCE_TEST)
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-rate)) u10000)
)

(define-private (get-pleasure-bonus (bonus-type uint))
  (if (is-eq bonus-type PLEASURE_TYPE_DOMINATION)
    u50
    (if (is-eq bonus-type PLEASURE_TYPE_HUMILIATION)
      u75
      (if (is-eq bonus-type PLEASURE_TYPE_SUPERIORITY)
        u25
        (if (is-eq bonus-type PLEASURE_TYPE_VINDICATION)
          u100
          u0
        )
      )
    )
  )
)

(define-private (calculate-best-streak (current-best uint) (new-streak uint))
  (if (> new-streak current-best) new-streak current-best)
)

(define-private (update-participant-stats (participant principal) (competition-won bool) (pleasure-points uint) (earnings uint))
  (let (
    (current-stats (default-to 
      { 
        total-competitions: u0, 
        competitions-won: u0, 
        total-pleasure-points: u0, 
        current-streak: u0, 
        best-streak: u0, 
        total-earnings: u0, 
        total-losses: u0, 
        schadenfreude-level: u1 
      }
      (map-get? participant-stats { participant: participant })
    ))
    (new-competitions (+ (get total-competitions current-stats) u1))
    (new-wins (if competition-won (+ (get competitions-won current-stats) u1) (get competitions-won current-stats)))
    (new-pleasure (+ (get total-pleasure-points current-stats) pleasure-points))
    (new-streak (if competition-won (+ (get current-streak current-stats) u1) u0))
    (new-best-streak (calculate-best-streak (get best-streak current-stats) new-streak))
    (new-earnings (+ (get total-earnings current-stats) earnings))
    (new-level (+ (/ new-pleasure u1000) u1))
  )
    (map-set participant-stats
      { participant: participant }
      {
        total-competitions: new-competitions,
        competitions-won: new-wins,
        total-pleasure-points: new-pleasure,
        current-streak: new-streak,
        best-streak: new-best-streak,
        total-earnings: new-earnings,
        total-losses: (get total-losses current-stats),
        schadenfreude-level: new-level
      }
    )
  )
)

(define-private (award-pleasure-points (participant principal) (competition-id uint) (base-points uint) (bonus-type uint))
  (let (
    (bonus-amount (get-pleasure-bonus bonus-type))
    (total-points (+ base-points bonus-amount))
  )
    ;; Update participant pleasure points in competition
    (match (map-get? competition-participants { competition-id: competition-id, participant: participant })
      participant-data
        (map-set competition-participants
          { competition-id: competition-id, participant: participant }
          (merge participant-data { pleasure-points: (+ (get pleasure-points participant-data) total-points) })
        )
      false
    )
    total-points
  )
)

(define-private (distribute-first-place-prize (competition-id uint) (amount uint))
  (match (map-get? competition-leaderboard { competition-id: competition-id, rank: u1 })
    leaderboard-entry
      (stx-transfer? amount (as-contract tx-sender) (get participant leaderboard-entry))
    (ok true)
  )
)

(define-private (distribute-second-place-prize (competition-id uint) (amount uint))
  (match (map-get? competition-leaderboard { competition-id: competition-id, rank: u2 })
    leaderboard-entry
      (stx-transfer? amount (as-contract tx-sender) (get participant leaderboard-entry))
    (ok true)
  )
)

(define-private (distribute-third-place-prize (competition-id uint) (amount uint))
  (match (map-get? competition-leaderboard { competition-id: competition-id, rank: u3 })
    leaderboard-entry
      (stx-transfer? amount (as-contract tx-sender) (get participant leaderboard-entry))
    (ok true)
  )
)

;; Administrative functions

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)

(define-public (set-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (<= new-rate u1000) ERR_INVALID_WAGER) ;; Max 10% fee
    (var-set platform-fee-rate new-rate)
    (ok true)
  )
)

(define-public (set-minimum-wager (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (var-set minimum-wager new-minimum)
    (ok true)
  )
)

(define-public (set-schadenfreude-multiplier (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (and (>= new-multiplier u100) (<= new-multiplier u500)) ERR_INVALID_WAGER)
    (var-set schadenfreude-multiplier new-multiplier)
    (ok true)
  )
)

;; Competition management functions

(define-public (create-competition
  (name (string-ascii 64))
  (description (string-ascii 256))
  (competition-type uint)
  (entry-fee uint)
  (max-participants uint)
  (duration-blocks uint)
  (required-asset-types (list 10 uint))
  (minimum-asset-rarity uint)
  (pleasure-multiplier uint)
  (is-winner-takes-all bool)
)
  (let ((competition-id (generate-competition-id)))
    (asserts! (validate-competition-type competition-type) ERR_INVALID_COMPETITION)
    (asserts! (>= entry-fee (var-get minimum-wager)) ERR_INVALID_WAGER)
    (asserts! (and (> max-participants u1) (<= max-participants u100)) ERR_INVALID_COMPETITION)
    (asserts! (and (> duration-blocks u144) (<= duration-blocks u14400)) ERR_INVALID_DURATION) ;; 1 day to 100 days
    (asserts! (> (len name) u0) ERR_INVALID_COMPETITION)
    (asserts! (and (>= pleasure-multiplier u100) (<= pleasure-multiplier u500)) ERR_INVALID_COMPETITION)
    
    (map-set competitions
      { competition-id: competition-id }
      {
        creator: tx-sender,
        name: name,
        description: description,
        competition-type: competition-type,
        entry-fee: entry-fee,
        prize-pool: u0,
        max-participants: max-participants,
        current-participants: u0,
        start-block: u0,
        end-block: u0,
        status: STATUS_PENDING,
        winner: none,
        required-asset-types: required-asset-types,
        minimum-asset-rarity: minimum-asset-rarity,
        created-at: stacks-block-height,
        pleasure-multiplier: pleasure-multiplier,
        is-winner-takes-all: is-winner-takes-all
      }
    )
    
    ;; Set up reward structure
    (map-set competition-rewards
      { competition-id: competition-id }
      {
        first-place: u0,
        second-place: u0,
        third-place: u0,
        participation-reward: u0,
        pleasure-point-bonus: u0
      }
    )
    
    (var-set total-competitions (+ (var-get total-competitions) u1))
    (ok competition-id)
  )
)

(define-public (join-competition (competition-id uint) (asset-ids (list 20 uint)))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (entry-fee (get entry-fee comp-data))
    (current-participants (get current-participants comp-data))
  )
    (asserts! (can-participate competition-id tx-sender) ERR_INVALID_PARTICIPANT)
    (asserts! (> (len asset-ids) u0) ERR_INSUFFICIENT_ASSETS)
    (asserts! (<= (len asset-ids) u20) ERR_INSUFFICIENT_ASSETS)
    
    ;; Transfer entry fee to contract
    (try! (stx-transfer? entry-fee tx-sender (as-contract tx-sender)))
    
    ;; Add participant
    (map-set competition-participants
      { competition-id: competition-id, participant: tx-sender }
      {
        assets-entered: asset-ids,
        entry-timestamp: stacks-block-height,
        score: u0,
        rank: u0,
        pleasure-points: u0,
        has-claimed-rewards: false,
        wager-amount: entry-fee,
        battles-won: u0,
        battles-lost: u0,
        assets-dominated: u0,
        opponents-humiliated: u0,
        superiority-moments: u0
      }
    )
    
    ;; Update competition data
    (map-set competitions
      { competition-id: competition-id }
      (merge comp-data 
        { 
          current-participants: (+ current-participants u1),
          prize-pool: (+ (get prize-pool comp-data) entry-fee)
        }
      )
    )
    
    (var-set total-participants (+ (var-get total-participants) u1))
    (ok true)
  )
)

(define-public (start-competition (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator comp-data)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status comp-data) STATUS_PENDING) ERR_COMPETITION_ACTIVE)
    (asserts! (>= (get current-participants comp-data) u2) ERR_INSUFFICIENT_ASSETS)
    
    (let (
      (start-block (+ stacks-block-height u10))
      (duration (if (is-eq (get competition-type comp-data) COMP_TYPE_ENDURANCE_TEST) u14400 u1440))
      (prize-pool (get prize-pool comp-data))
    )
      (map-set competitions
        { competition-id: competition-id }
        (merge comp-data 
          { 
            status: STATUS_ACTIVE,
            start-block: start-block,
            end-block: (+ start-block duration)
          }
        )
      )
      
      ;; Set up rewards based on prize pool
      (map-set competition-rewards
        { competition-id: competition-id }
        {
          first-place: (/ (* prize-pool u50) u100),   ;; 50% to winner
          second-place: (/ (* prize-pool u30) u100),  ;; 30% to second
          third-place: (/ (* prize-pool u20) u100),   ;; 20% to third
          participation-reward: u0,
          pleasure-point-bonus: u100
        }
      )
    )
    
    (ok true)
  )
)

;; Battle and scoring functions

(define-public (conduct-asset-battle 
  (competition-id uint) 
  (attacker-asset uint) 
  (defender principal) 
  (defender-asset uint)
  (battle-id uint)
)
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (attacker-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: tx-sender }) ERR_INVALID_PARTICIPANT))
    (defender-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: defender }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-competition-active competition-id) ERR_COMPETITION_NOT_STARTED)
    (asserts! (is-some (index-of (get assets-entered attacker-data) attacker-asset)) ERR_ASSET_NOT_ELIGIBLE)
    (asserts! (is-some (index-of (get assets-entered defender-data) defender-asset)) ERR_ASSET_NOT_ELIGIBLE)
    
    ;; Simulate battle result (simplified deterministic logic)
    (let (
      (attacker-strength (+ attacker-asset (mod stacks-block-height u100)))
      (defender-strength (+ defender-asset (mod (+ stacks-block-height u1) u100)))
      (attacker-wins (> attacker-strength defender-strength))
      (battle-score (if attacker-wins u100 u0))
      (pleasure-points (if attacker-wins (award-pleasure-points tx-sender competition-id u50 PLEASURE_TYPE_DOMINATION) u0))
    )
      ;; Record battle
      (map-set asset-battle-history
        { competition-id: competition-id, battle-id: battle-id }
        {
          attacker: tx-sender,
          defender: defender,
          attacker-asset: attacker-asset,
          defender-asset: defender-asset,
          winner: (if attacker-wins tx-sender defender),
          battle-score: battle-score,
          pleasure-gained: pleasure-points,
          battle-timestamp: stacks-block-height,
          battle-type: "asset-battle"
        }
      )
      
      ;; Update participant scores and metrics
      (if attacker-wins
        (begin
          (try! (update-participant-score competition-id tx-sender battle-score))
          (try! (update-battle-metrics competition-id tx-sender "battles-won"))
          (try! (update-battle-metrics competition-id defender "battles-lost"))
        )
        (begin
          (try! (update-participant-score competition-id defender battle-score))
          (try! (update-battle-metrics competition-id defender "battles-won"))
          (try! (update-battle-metrics competition-id tx-sender "battles-lost"))
        )
      )
      
      (ok attacker-wins)
    )
  )
)

(define-public (update-participant-score (competition-id uint) (participant principal) (additional-score uint))
  (match (map-get? competition-participants { competition-id: competition-id, participant: participant })
    participant-data
      (let ((new-score (+ (get score participant-data) additional-score)))
        (map-set competition-participants
          { competition-id: competition-id, participant: participant }
          (merge participant-data { score: new-score })
        )
        (ok true)
      )
    ERR_INVALID_PARTICIPANT
  )
)

(define-public (update-battle-metrics (competition-id uint) (participant principal) (metric-type (string-ascii 32)))
  (match (map-get? competition-participants { competition-id: competition-id, participant: participant })
    participant-data
      (let (
        (updated-data 
          (if (is-eq metric-type "battles-won")
            (merge participant-data { battles-won: (+ (get battles-won participant-data) u1) })
            (if (is-eq metric-type "battles-lost")
              (merge participant-data { battles-lost: (+ (get battles-lost participant-data) u1) })
              (if (is-eq metric-type "assets-dominated")
                (merge participant-data { assets-dominated: (+ (get assets-dominated participant-data) u1) })
                (if (is-eq metric-type "opponents-humiliated")
                  (merge participant-data { opponents-humiliated: (+ (get opponents-humiliated participant-data) u1) })
                  (merge participant-data { superiority-moments: (+ (get superiority-moments participant-data) u1) })
                )
              )
            )
          )
        )
      )
        (map-set competition-participants
          { competition-id: competition-id, participant: participant }
          updated-data
        )
        (ok true)
      )
    ERR_INVALID_PARTICIPANT
  )
)

(define-public (end-competition (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
  )
    (asserts! 
      (or 
        (is-eq tx-sender (get creator comp-data))
        (is-eq tx-sender (var-get contract-owner))
        (>= stacks-block-height (get end-block comp-data))
      ) 
      ERR_UNAUTHORIZED
    )
    (asserts! (is-eq (get status comp-data) STATUS_ACTIVE) ERR_COMPETITION_ENDED)
    
    ;; Update competition status
    (map-set competitions
      { competition-id: competition-id }
      (merge comp-data { status: STATUS_COMPLETED })
    )
    
    ;; Distribute rewards
    (try! (distribute-competition-rewards competition-id))
    
    (ok true)
  )
)

(define-public (distribute-competition-rewards (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (rewards (unwrap! (map-get? competition-rewards { competition-id: competition-id }) ERR_NOT_FOUND))
    (prize-pool (get prize-pool comp-data))
    (platform-fee (calculate-platform-fee prize-pool))
    (net-pool (- prize-pool platform-fee))
  )
    ;; Transfer platform fee to contract owner
    (try! (stx-transfer? platform-fee (as-contract tx-sender) (var-get contract-owner)))
    
    ;; Distribute prizes to top 3
    (try! (distribute-first-place-prize competition-id (get first-place rewards)))
    (try! (distribute-second-place-prize competition-id (get second-place rewards)))
    (try! (distribute-third-place-prize competition-id (get third-place rewards)))
    
    (ok true)
  )
)

(define-public (claim-rewards (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: tx-sender }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-eq (get status comp-data) STATUS_COMPLETED) ERR_COMPETITION_ACTIVE)
    (asserts! (not (get has-claimed-rewards participant-data)) ERR_ALREADY_CLAIMED)
    (asserts! (> (get rank participant-data) u0) ERR_NO_REWARDS)
    
    ;; Mark as claimed
    (map-set competition-participants
      { competition-id: competition-id, participant: tx-sender }
      (merge participant-data { has-claimed-rewards: true })
    )
    
    ;; Calculate and award pleasure points
    (let ((final-pleasure (calculate-pleasure-points (get score participant-data) (get competition-type comp-data) (get pleasure-points participant-data))))
      (update-participant-stats tx-sender (<= (get rank participant-data) u1) final-pleasure u0)
    )
    
    (ok true)
  )
)

(define-public (set-leaderboard-position (competition-id uint) (participant principal) (rank uint) (score uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: participant }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-eq tx-sender (get creator comp-data)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status comp-data) STATUS_COMPLETED) ERR_COMPETITION_ACTIVE)
    
    ;; Update leaderboard
    (map-set competition-leaderboard
      { competition-id: competition-id, rank: rank }
      {
        participant: participant,
        score: score,
        pleasure-points: (get pleasure-points participant-data),
        final-rank: rank
      }
    )
    
    ;; Update participant rank
    (map-set competition-participants
      { competition-id: competition-id, participant: participant }
      (merge participant-data { rank: rank })
    )
    
    (ok true)
  )
)

;; Emergency functions

(define-public (cancel-competition (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
  )
    (asserts! 
      (or 
        (is-eq tx-sender (get creator comp-data))
        (is-eq tx-sender (var-get contract-owner))
      ) 
      ERR_UNAUTHORIZED
    )
    (asserts! (not (is-eq (get status comp-data) STATUS_COMPLETED)) ERR_COMPETITION_ENDED)
    
    (map-set competitions
      { competition-id: competition-id }
      (merge comp-data { status: STATUS_CANCELLED })
    )
    
    (ok true)
  )
)

(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (try! (stx-transfer? amount (as-contract tx-sender) (var-get contract-owner)))
    (ok true)
  )
)

;; Achievement system functions

(define-public (unlock-achievement (participant principal) (achievement-id uint) (achievement-name (string-ascii 64)) (description (string-ascii 128)) (pleasure-points uint) (rarity uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? schadenfreude-achievements { participant: participant, achievement-id: achievement-id })) ERR_ALREADY_EXISTS)
    
    (map-set schadenfreude-achievements
      { participant: participant, achievement-id: achievement-id }
      {
        achievement-name: achievement-name,
        description: description,
        unlocked-at: stacks-block-height,
        pleasure-points-awarded: pleasure-points,
        rarity-level: rarity
      }
    )
    
    ;; Award pleasure points to participant
    (match (map-get? participant-stats { participant: participant })
      current-stats
        (map-set participant-stats
          { participant: participant }
          (merge current-stats 
            { 
              total-pleasure-points: (+ (get total-pleasure-points current-stats) pleasure-points),
              schadenfreude-level: (+ (/ (+ (get total-pleasure-points current-stats) pleasure-points) u1000) u1)
            }
          )
        )
      (map-set participant-stats
        { participant: participant }
        {
          total-competitions: u0,
          competitions-won: u0,
          total-pleasure-points: pleasure-points,
          current-streak: u0,
          best-streak: u0,
          total-earnings: u0,
          total-losses: u0,
          schadenfreude-level: (+ (/ pleasure-points u1000) u1)
        }
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-achievement (participant principal) (achievement-id uint))
  (map-get? schadenfreude-achievements { participant: participant, achievement-id: achievement-id })
)

;; Pleasure point bonus functions

(define-public (award-domination-bonus (competition-id uint) (participant principal) (dominated-count uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: participant }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-competition-active competition-id) ERR_COMPETITION_NOT_STARTED)
    (asserts! (> dominated-count u0) ERR_INVALID_SCORE)
    
    (let ((bonus-points (award-pleasure-points participant competition-id (* dominated-count u25) PLEASURE_TYPE_DOMINATION)))
      (try! (update-battle-metrics competition-id participant "assets-dominated"))
      (ok bonus-points)
    )
  )
)

(define-public (award-humiliation-bonus (competition-id uint) (participant principal) (humiliated-opponents uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: participant }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-competition-active competition-id) ERR_COMPETITION_NOT_STARTED)
    (asserts! (> humiliated-opponents u0) ERR_INVALID_SCORE)
    
    (let ((bonus-points (award-pleasure-points participant competition-id (* humiliated-opponents u50) PLEASURE_TYPE_HUMILIATION)))
      (try! (update-battle-metrics competition-id participant "opponents-humiliated"))
      (ok bonus-points)
    )
  )
)

(define-public (award-superiority-bonus (competition-id uint) (participant principal) (superiority-moments uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: participant }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-competition-active competition-id) ERR_COMPETITION_NOT_STARTED)
    (asserts! (> superiority-moments u0) ERR_INVALID_SCORE)
    
    (let ((bonus-points (award-pleasure-points participant competition-id (* superiority-moments u15) PLEASURE_TYPE_SUPERIORITY)))
      (try! (update-battle-metrics competition-id participant "superiority-moments"))
      (ok bonus-points)
    )
  )
)

(define-public (award-vindication-bonus (competition-id uint) (participant principal))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) ERR_NOT_FOUND))
    (participant-data (unwrap! (map-get? competition-participants { competition-id: competition-id, participant: participant }) ERR_INVALID_PARTICIPANT))
  )
    (asserts! (is-competition-active competition-id) ERR_COMPETITION_NOT_STARTED)
    
    (let ((bonus-points (award-pleasure-points participant competition-id u100 PLEASURE_TYPE_VINDICATION)))
      (ok bonus-points)
    )
  )
)

;; Analytics and reporting functions

(define-read-only (get-competition-statistics (competition-id uint))
  (let (
    (comp-data (unwrap! (map-get? competitions { competition-id: competition-id }) (err "Competition not found")))
  )
    (ok {
      competition-id: competition-id,
      name: (get name comp-data),
      type: (get competition-type comp-data),
      participants: (get current-participants comp-data),
      prize-pool: (get prize-pool comp-data),
      status: (get status comp-data),
      created-at: (get created-at comp-data),
      start-block: (get start-block comp-data),
      end-block: (get end-block comp-data)
    })
  )
)

(define-read-only (get-participant-performance (competition-id uint) (participant principal))
  (match (map-get? competition-participants { competition-id: competition-id, participant: participant })
    participant-data
      (ok {
        score: (get score participant-data),
        rank: (get rank participant-data),
        pleasure-points: (get pleasure-points participant-data),
        battles-won: (get battles-won participant-data),
        battles-lost: (get battles-lost participant-data),
        assets-dominated: (get assets-dominated participant-data),
        opponents-humiliated: (get opponents-humiliated participant-data),
        superiority-moments: (get superiority-moments participant-data),
        entry-timestamp: (get entry-timestamp participant-data)
      })
    (err "Participant not found")
  )
)

(define-read-only (get-global-leaderboard (participant principal))
  (match (map-get? participant-stats { participant: participant })
    stats
      (ok {
        participant: participant,
        total-competitions: (get total-competitions stats),
        competitions-won: (get competitions-won stats),
        total-pleasure-points: (get total-pleasure-points stats),
        current-streak: (get current-streak stats),
        best-streak: (get best-streak stats),
        schadenfreude-level: (get schadenfreude-level stats),
        win-rate: (if (> (get total-competitions stats) u0) 
          (/ (* (get competitions-won stats) u100) (get total-competitions stats)) 
          u0)
      })
    (err "Participant stats not found")
  )
)