;; title: ModDAO
;; version: 1.0.0
;; summary: Decentralized content moderation with community standards
;; description: A DAO-based content moderation system where community members can
;; create standards, report content, vote on moderation decisions, and manage moderators.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PARAMS (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-VOTING-CLOSED (err u105))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u106))
(define-constant ERR-ALREADY-MODERATOR (err u107))
(define-constant ERR-NOT-MODERATOR (err u108))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Reputation thresholds
(define-constant MIN-REPUTATION-TO-REPORT u10)
(define-constant MIN-REPUTATION-TO-VOTE u5)
(define-constant MIN-REPUTATION-TO-MODERATE u50)

;; Voting parameters
(define-constant VOTING-PERIOD u144) ;; ~24 hours in blocks (10 min per block)
(define-constant QUORUM-THRESHOLD u3) ;; Minimum votes required

;; data vars
;;

;; Counter for standards
(define-data-var standard-counter uint u0)

;; Counter for reports
(define-data-var report-counter uint u0)

;; data maps
;;

;; Community Standards: id -> standard details
(define-map community-standards
    { standard-id: uint }
    {
        title: (string-ascii 100),
        description: (string-utf8 500),
        severity: uint, ;; 1=low, 2=medium, 3=high
        creator: principal,
        active: bool,
        created-at: uint
    }
)

;; Content Reports: id -> report details
(define-map content-reports
    { report-id: uint }
    {
        content-hash: (buff 32), ;; Hash of the content being reported
        reporter: principal,
        standard-id: uint,
        reason: (string-utf8 500),
        status: (string-ascii 20), ;; "pending", "approved", "rejected"
        votes-for: uint,
        votes-against: uint,
        created-at: uint,
        voting-ends-at: uint,
        resolved-at: (optional uint)
    }
)

;; Report Votes: report-id + voter -> vote
(define-map report-votes
    { report-id: uint, voter: principal }
    { vote: bool } ;; true=approve, false=reject
)

;; User Reputation: principal -> reputation score
(define-map user-reputation
    { user: principal }
    { reputation: uint }
)

;; Moderators: principal -> moderator status
(define-map moderators
    { moderator: principal }
    {
        approved-by: principal,
        approved-at: uint,
        active: bool
    }
)

;; Moderation Actions: action-id -> action details
(define-map moderation-actions
    { action-id: uint }
    {
        moderator: principal,
        report-id: uint,
        action-taken: (string-ascii 50), ;; "removed", "warned", "no-action"
        notes: (string-utf8 500),
        timestamp: uint
    }
)

;; public functions
;;

;; Initialize contract with default reputation for owner
(define-public (initialize)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set user-reputation { user: CONTRACT-OWNER } { reputation: u100 })
        (ok true)
    )
)

;; Create a new community standard
(define-public (create-standard (title (string-ascii 100))
                                (description (string-utf8 500))
                                (severity uint))
    (let
        (
            (new-id (+ (var-get standard-counter) u1))
            (caller-reputation (default-to u0 (get reputation (map-get? user-reputation { user: tx-sender }))))
        )
        ;; Check minimum reputation
        (asserts! (>= caller-reputation MIN-REPUTATION-TO-REPORT) ERR-INSUFFICIENT-REPUTATION)
        ;; Validate severity
        (asserts! (and (>= severity u1) (<= severity u3)) ERR-INVALID-PARAMS)

        ;; Create standard
        (map-set community-standards
            { standard-id: new-id }
            {
                title: title,
                description: description,
                severity: severity,
                creator: tx-sender,
                active: true,
                created-at: stacks-block-height
            }
        )

        ;; Increment counter
        (var-set standard-counter new-id)

        ;; Award reputation for creating standard
        (add-reputation tx-sender u5)

        (ok new-id)
    )
)

;; Report content for moderation
(define-public (report-content (content-hash (buff 32))
                               (standard-id uint)
                               (reason (string-utf8 500)))
    (let
        (
            (new-id (+ (var-get report-counter) u1))
            (caller-reputation (default-to u0 (get reputation (map-get? user-reputation { user: tx-sender }))))
            (standard (map-get? community-standards { standard-id: standard-id }))
        )
        ;; Check minimum reputation
        (asserts! (>= caller-reputation MIN-REPUTATION-TO-REPORT) ERR-INSUFFICIENT-REPUTATION)
        ;; Check standard exists and is active
        (asserts! (is-some standard) ERR-NOT-FOUND)
        (asserts! (get active (unwrap-panic standard)) ERR-INVALID-PARAMS)

        ;; Create report
        (map-set content-reports
            { report-id: new-id }
            {
                content-hash: content-hash,
                reporter: tx-sender,
                standard-id: standard-id,
                reason: reason,
                status: "pending",
                votes-for: u0,
                votes-against: u0,
                created-at: stacks-block-height,
                voting-ends-at: (+ stacks-block-height VOTING-PERIOD),
                resolved-at: none
            }
        )

        ;; Increment counter
        (var-set report-counter new-id)

        ;; Award reputation for reporting
        (add-reputation tx-sender u2)

        (ok new-id)
    )
)

;; Vote on a content report
(define-public (vote-on-report (report-id uint) (approve bool))
    (let
        (
            (report (map-get? content-reports { report-id: report-id }))
            (existing-vote (map-get? report-votes { report-id: report-id, voter: tx-sender }))
            (caller-reputation (default-to u0 (get reputation (map-get? user-reputation { user: tx-sender }))))
        )
        ;; Check minimum reputation
        (asserts! (>= caller-reputation MIN-REPUTATION-TO-VOTE) ERR-INSUFFICIENT-REPUTATION)
        ;; Check report exists
        (asserts! (is-some report) ERR-NOT-FOUND)
        ;; Check hasn't already voted
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)

        (let
            (
                (report-data (unwrap-panic report))
            )
            ;; Check voting is still open
            (asserts! (< stacks-block-height (get voting-ends-at report-data)) ERR-VOTING-CLOSED)
            (asserts! (is-eq (get status report-data) "pending") ERR-VOTING-CLOSED)

            ;; Record vote
            (map-set report-votes
                { report-id: report-id, voter: tx-sender }
                { vote: approve }
            )

            ;; Update vote counts
            (map-set content-reports
                { report-id: report-id }
                (merge report-data {
                    votes-for: (if approve (+ (get votes-for report-data) u1) (get votes-for report-data)),
                    votes-against: (if approve (get votes-against report-data) (+ (get votes-against report-data) u1))
                })
            )

            ;; Award reputation for voting
            (add-reputation tx-sender u1)

            (ok true)
        )
    )
)

;; Finalize a report after voting period
(define-public (finalize-report (report-id uint))
    (let
        (
            (report (map-get? content-reports { report-id: report-id }))
        )
        ;; Check report exists
        (asserts! (is-some report) ERR-NOT-FOUND)

        (let
            (
                (report-data (unwrap-panic report))
            )
            ;; Check voting period has ended
            (asserts! (>= stacks-block-height (get voting-ends-at report-data)) ERR-VOTING-CLOSED)
            ;; Check report is still pending
            (asserts! (is-eq (get status report-data) "pending") ERR-VOTING-CLOSED)
            ;; Check quorum reached
            (asserts! (>= (+ (get votes-for report-data) (get votes-against report-data)) QUORUM-THRESHOLD) ERR-INVALID-PARAMS)

            ;; Determine outcome
            (let
                (
                    (approved (> (get votes-for report-data) (get votes-against report-data)))
                )
                ;; Update report status
                (map-set content-reports
                    { report-id: report-id }
                    (merge report-data {
                        status: (if approved "approved" "rejected"),
                        resolved-at: (some stacks-block-height)
                    })
                )

                ;; Award/deduct reputation based on outcome
                (if approved
                    (begin
                        (add-reputation (get reporter report-data) u5)
                        (ok "approved")
                    )
                    (begin
                        (subtract-reputation (get reporter report-data) u3)
                        (ok "rejected")
                    )
                )
            )
        )
    )
)

;; Assign a moderator (only contract owner or existing moderators)
(define-public (assign-moderator (new-moderator principal))
    (let
        (
            (existing-moderator (map-get? moderators { moderator: new-moderator }))
            (caller-is-owner (is-eq tx-sender CONTRACT-OWNER))
            (caller-is-moderator (is-moderator tx-sender))
            (candidate-reputation (default-to u0 (get reputation (map-get? user-reputation { user: new-moderator }))))
        )
        ;; Check authorization
        (asserts! (or caller-is-owner caller-is-moderator) ERR-NOT-AUTHORIZED)
        ;; Check not already a moderator
        (asserts! (is-none existing-moderator) ERR-ALREADY-MODERATOR)
        ;; Check candidate has sufficient reputation
        (asserts! (>= candidate-reputation MIN-REPUTATION-TO-MODERATE) ERR-INSUFFICIENT-REPUTATION)

        ;; Assign moderator
        (map-set moderators
            { moderator: new-moderator }
            {
                approved-by: tx-sender,
                approved-at: stacks-block-height,
                active: true
            }
        )

        (ok true)
    )
)

;; Remove a moderator (only contract owner)
(define-public (remove-moderator (moderator-to-remove principal))
    (let
        (
            (existing-moderator (map-get? moderators { moderator: moderator-to-remove }))
        )
        ;; Check authorization
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        ;; Check moderator exists
        (asserts! (is-some existing-moderator) ERR-NOT-MODERATOR)

        ;; Deactivate moderator
        (map-set moderators
            { moderator: moderator-to-remove }
            (merge (unwrap-panic existing-moderator) { active: false })
        )

        (ok true)
    )
)

;; Toggle standard active status (only creator or moderators)
(define-public (toggle-standard (standard-id uint))
    (let
        (
            (standard (map-get? community-standards { standard-id: standard-id }))
        )
        ;; Check standard exists
        (asserts! (is-some standard) ERR-NOT-FOUND)

        (let
            (
                (standard-data (unwrap-panic standard))
                (is-creator (is-eq tx-sender (get creator standard-data)))
                (is-mod (is-moderator tx-sender))
            )
            ;; Check authorization
            (asserts! (or is-creator is-mod) ERR-NOT-AUTHORIZED)

            ;; Toggle active status
            (map-set community-standards
                { standard-id: standard-id }
                (merge standard-data { active: (not (get active standard-data)) })
            )

            (ok true)
        )
    )
)

;; read only functions
;;

;; Get standard details
(define-read-only (get-standard (standard-id uint))
    (map-get? community-standards { standard-id: standard-id })
)

;; Get report details
(define-read-only (get-report (report-id uint))
    (map-get? content-reports { report-id: report-id })
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (default-to u0 (get reputation (map-get? user-reputation { user: user })))
)

;; Get vote for a report
(define-read-only (get-vote (report-id uint) (voter principal))
    (map-get? report-votes { report-id: report-id, voter: voter })
)

;; Check if user is moderator
(define-read-only (is-moderator (user principal))
    (match (map-get? moderators { moderator: user })
        moderator-data (get active moderator-data)
        false
    )
)

;; Get moderator details
(define-read-only (get-moderator-info (moderator principal))
    (map-get? moderators { moderator: moderator })
)

;; Get total standards count
(define-read-only (get-standards-count)
    (ok (var-get standard-counter))
)

;; Get total reports count
(define-read-only (get-reports-count)
    (ok (var-get report-counter))
)

;; private functions
;;

;; Add reputation to a user
(define-private (add-reputation (user principal) (amount uint))
    (let
        (
            (current-rep (default-to u0 (get reputation (map-get? user-reputation { user: user }))))
        )
        (map-set user-reputation
            { user: user }
            { reputation: (+ current-rep amount) }
        )
        true
    )
)

;; Subtract reputation from a user (minimum 0)
(define-private (subtract-reputation (user principal) (amount uint))
    (let
        (
            (current-rep (default-to u0 (get reputation (map-get? user-reputation { user: user }))))
        )
        (map-set user-reputation
            { user: user }
            { reputation: (if (>= current-rep amount) (- current-rep amount) u0) }
        )
        true
    )
)
