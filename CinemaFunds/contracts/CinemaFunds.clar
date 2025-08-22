;; CinemaFunds
;; A decentralized film production funding platform with episode-based releases and investor consensus

;; Constants (film production themed)
(define-constant EXECUTIVE_PRODUCER tx-sender)
(define-constant MIN_INVESTOR_CONTRIBUTION u500)
(define-constant PITCH_WINDOW u1440) ;; ~15 days in blocks
(define-constant INVESTOR_MAJORITY u750) ;; 75.0% represented as 750/1000
(define-constant MAX_PRODUCTION_BUDGET u1200000000)
(define-constant MIN_SYNOPSIS_LENGTH u15)
(define-constant MIN_TREATMENT_LENGTH u40)

;; Error codes (film production semantics)
(define-constant ERR_PRODUCER_ONLY (err u600))
(define-constant ERR_INVALID_PRODUCTION (err u601))
(define-constant ERR_DUPLICATE_INVESTMENT (err u602))
(define-constant ERR_INSUFFICIENT_CONTRIBUTION (err u603))
(define-constant ERR_PITCH_EXPIRED (err u604))
(define-constant ERR_EPISODE_INVALID (err u605))
(define-constant ERR_PRODUCTION_NOT_GREENLIT (err u606))
(define-constant ERR_INVALID_BUDGET (err u607))
(define-constant ERR_INVALID_EPISODE_COUNT (err u608))
(define-constant ERR_INVALID_SYNOPSIS (err u609))
(define-constant ERR_INVALID_TREATMENT (err u610))

;; Data Maps and Variables
(define-map FilmProductions
    { production-id: uint }
    {
        director: principal,
        synopsis-title: (string-ascii 100),
        treatment-outline: (string-ascii 500),
        total-budget: uint,
        episode-count: uint,
        current-episode: uint,
        pitch-burn-block: uint,
        pitch-deadline: uint,
        status: (string-ascii 20),
        total-greenlit: uint,
        total-rejected: uint,
        total-investor-weight: uint
    }
)

(define-map ProductionEpisodes
    { production-id: uint, episode-id: uint }
    {
        episode-budget: uint,
        episode-script: (string-ascii 200),
        status: (string-ascii 20),
        footage-link: (optional (string-ascii 200))
    }
)

(define-map InvestorDecisions
    { production-id: uint, investor: principal }
    {
        contribution-amount: uint,
        greenlights-production: bool,
        committed-amount: uint
    }
)

(define-map InvestorPortfolios
    { investor: principal }
    { total-committed: uint }
)

(define-data-var production-counter uint u0)

;; Helper function to get current burn block height
(define-private (current-block)
    burn-block-height
)

;; Private functions
(define-private (is-executive-producer)
    (is-eq tx-sender EXECUTIVE_PRODUCER)
)

(define-private (voting-power-from-contribution (contribution-amount uint))
    ;; Direct-proportional voting power (can evolve later)
    contribution-amount
)

(define-private (is-valid-production-id (production-id uint))
    (and (> production-id u0) (<= production-id (var-get production-counter)))
)

(define-private (is-valid-episode-id (episode-id uint) (episode-count uint))
    (< episode-id episode-count)
)

(define-private (is-valid-budget (amount uint))
    (and (> amount u0) (<= amount MAX_PRODUCTION_BUDGET))
)

(define-private (valid-synopsis (synopsis (string-ascii 100)))
    (>= (len synopsis) MIN_SYNOPSIS_LENGTH)
)

(define-private (valid-treatment (treatment (string-ascii 500)))
    (>= (len treatment) MIN_TREATMENT_LENGTH)
)

(define-private (validate-decision (greenlights bool))
    (if greenlights true false)
)

(define-private (accumulate-investors (greenlights bool) (power uint) (production-snapshot (tuple (total-greenlit uint) (total-rejected uint) (total-investor-weight uint))))
    (let (
        (safe-decision (validate-decision greenlights))
        (greenlit (get total-greenlit production-snapshot))
        (rejected (get total-rejected production-snapshot))
        (total-power (get total-investor-weight production-snapshot))
    )
        {
            total-greenlit: (if safe-decision (+ greenlit power) greenlit),
            total-rejected: (if safe-decision rejected (+ rejected power)),
            total-investor-weight: (+ total-power power)
        }
    )
)

(define-private (merge-production-tallies (production {
        director: principal,
        synopsis-title: (string-ascii 100),
        treatment-outline: (string-ascii 500),
        total-budget: uint,
        episode-count: uint,
        current-episode: uint,
        pitch-burn-block: uint,
        pitch-deadline: uint,
        status: (string-ascii 20),
        total-greenlit: uint,
        total-rejected: uint,
        total-investor-weight: uint
    })
    (updates {
        total-greenlit: uint,
        total-rejected: uint,
        total-investor-weight: uint
    }))
    (merge production
        {
            total-greenlit: (get total-greenlit updates),
            total-rejected: (get total-rejected updates),
            total-investor-weight: (get total-investor-weight updates)
        }
    )
)

;; Public entrypoints

(define-public (pitch-production (synopsis-title (string-ascii 100))
                                 (treatment-outline (string-ascii 500))
                                 (total-budget uint)
                                 (episode-count uint))
    (begin
        (asserts! (valid-synopsis synopsis-title) ERR_INVALID_SYNOPSIS)
        (asserts! (valid-treatment treatment-outline) ERR_INVALID_TREATMENT)
        (asserts! (is-valid-budget total-budget) ERR_INVALID_BUDGET)
        (asserts! (and (> episode-count u0) (<= episode-count u8)) ERR_INVALID_EPISODE_COUNT)

        (let (
              (new-id (+ (var-get production-counter) u1))
              (current-height (current-block))
        )
            (map-set FilmProductions
                { production-id: new-id }
                {
                    director: tx-sender,
                    synopsis-title: synopsis-title,
                    treatment-outline: treatment-outline,
                    total-budget: total-budget,
                    episode-count: episode-count,
                    current-episode: u0,
                    pitch-burn-block: current-height,
                    pitch-deadline: (+ current-height PITCH_WINDOW),
                    status: "PITCHING",
                    total-greenlit: u0,
                    total-rejected: u0,
                    total-investor-weight: u0
                }
            )
            (var-set production-counter new-id)
            (ok new-id)
        )
    )
)

(define-public (script-episode (production-id uint)
                               (episode-id uint)
                               (episode-budget uint)
                               (episode-script (string-ascii 200)))
    (begin
        (asserts! (>= (len episode-script) MIN_TREATMENT_LENGTH) ERR_INVALID_TREATMENT)
        (let ((production (unwrap! (map-get? FilmProductions {production-id: production-id}) ERR_INVALID_PRODUCTION)))
            (asserts! (is-valid-production-id production-id) ERR_INVALID_PRODUCTION)
            (asserts! (is-valid-budget episode-budget) ERR_INVALID_BUDGET)
            (asserts! (is-valid-episode-id episode-id (get episode-count production)) ERR_EPISODE_INVALID)
            (asserts! (is-eq (get director production) tx-sender) ERR_PRODUCER_ONLY)

            (map-set ProductionEpisodes
                { production-id: production-id, episode-id: episode-id }
                {
                    episode-budget: episode-budget,
                    episode-script: episode-script,
                    status: "PRE_PRODUCTION",
                    footage-link: none
                }
            )
            (ok true)
        )
    )
)

(define-public (cast-investor-vote (production-id uint) (greenlight bool) (contribution-amount uint))
    (let (
        (production (unwrap! (map-get? FilmProductions {production-id: production-id}) ERR_INVALID_PRODUCTION))
        (current-height (current-block))
        (power (voting-power-from-contribution contribution-amount))
        (decision (validate-decision greenlight))
    )
        (asserts! (is-valid-production-id production-id) ERR_INVALID_PRODUCTION)
        (asserts! (>= contribution-amount MIN_INVESTOR_CONTRIBUTION) ERR_INSUFFICIENT_CONTRIBUTION)
        (asserts! (<= current-height (get pitch-deadline production)) ERR_PITCH_EXPIRED)
        (asserts! (is-none (map-get? InvestorDecisions {production-id: production-id, investor: tx-sender})) ERR_DUPLICATE_INVESTMENT)

        (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))

        (map-set InvestorDecisions
            {production-id: production-id, investor: tx-sender}
            {
                contribution-amount: contribution-amount,
                greenlights-production: decision,
                committed-amount: contribution-amount
            }
        )

        (let (
            (tallies (accumulate-investors
                decision
                power
                {
                    total-greenlit: (get total-greenlit production),
                    total-rejected: (get total-rejected production),
                    total-investor-weight: (get total-investor-weight production)
                }
            ))
        )
            (map-set FilmProductions
                {production-id: production-id}
                (merge-production-tallies production tallies)
            )
            (ok true)
        )
    )
)

(define-public (deliver-footage (production-id uint) (episode-id uint) (footage (string-ascii 200)))
    (let (
        (production (unwrap! (map-get? FilmProductions {production-id: production-id}) ERR_INVALID_PRODUCTION))
        (episode (unwrap! (map-get? ProductionEpisodes {production-id: production-id, episode-id: episode-id}) ERR_EPISODE_INVALID))
    )
        (asserts! (is-valid-production-id production-id) ERR_INVALID_PRODUCTION)
        (asserts! (is-valid-episode-id episode-id (get episode-count production)) ERR_EPISODE_INVALID)
        (asserts! (is-eq (get director production) tx-sender) ERR_PRODUCER_ONLY)
        (asserts! (is-eq episode-id (get current-episode production)) ERR_EPISODE_INVALID)

        (map-set ProductionEpisodes
            {production-id: production-id, episode-id: episode-id}
            (merge episode
                {
                    status: "POST_PRODUCTION",
                    footage-link: (some footage)
                }
            )
        )
        (ok true)
    )
)

(define-public (approve-episode-payment (production-id uint) (episode-id uint))
    (let (
        (production (unwrap! (map-get? FilmProductions {production-id: production-id}) ERR_INVALID_PRODUCTION))
        (episode (unwrap! (map-get? ProductionEpisodes {production-id: production-id, episode-id: episode-id}) ERR_EPISODE_INVALID))
    )
        (asserts! (is-valid-production-id production-id) ERR_INVALID_PRODUCTION)
        (asserts! (is-valid-episode-id episode-id (get episode-count production)) ERR_EPISODE_INVALID)
        (asserts! (is-executive-producer) ERR_PRODUCER_ONLY)

        (try! (as-contract (stx-transfer? (get episode-budget episode) tx-sender (get director production))))

        (map-set ProductionEpisodes
            {production-id: production-id, episode-id: episode-id}
            (merge episode {status: "COMPLETED"})
        )

        (map-set FilmProductions
            {production-id: production-id}
            (merge production
                {
                    current-episode: (+ episode-id u1),
                    status: (if (>= (+ episode-id u1) (get episode-count production))
                        "WRAPPED"
                        "PRODUCTION"
                    )
                }
            )
        )
        (ok true)
    )
)

;; Read-only view functions
(define-read-only (get-production (production-id uint))
    (map-get? FilmProductions {production-id: production-id})
)

(define-read-only (get-episode (production-id uint) (episode-id uint))
    (map-get? ProductionEpisodes {production-id: production-id, episode-id: episode-id})
)

(define-read-only (get-investor-decision (production-id uint) (investor principal))
    (map-get? InvestorDecisions {production-id: production-id, investor: investor})
)

(define-read-only (get-production-verdict (production-id uint))
    (let ((production (unwrap! (map-get? FilmProductions {production-id: production-id}) ERR_INVALID_PRODUCTION))
          (current-height (current-block)))
        (asserts! (is-valid-production-id production-id) ERR_INVALID_PRODUCTION)
        (if (>= current-height (get pitch-deadline production))
            (let (
                (total-power (get total-investor-weight production))
                (greenlit (get total-greenlit production))
            )
                (if (and
                    (> total-power u0)
                    (>= (* greenlit u1000) (* total-power INVESTOR_MAJORITY))
                )
                    (ok "GREENLIT")
                    (ok "SHELVED")
                )
            )
            (ok "PITCH_ACTIVE")
        )
    )
)

(define-read-only (get-production-counter)
    (var-get production-counter)
)

(define-read-only (get-investor-portfolio (investor principal))
    (default-to { total-committed: u0 } (map-get? InvestorPortfolios { investor: investor }))
)