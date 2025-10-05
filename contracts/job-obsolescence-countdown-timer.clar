;; Job Obsolescence Countdown Timer
;; Calculates exactly when your career will become irrelevant with pessimistic precision

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROFESSION (err u101))
(define-constant ERR-CAREER-ALREADY-DEAD (err u102))
(define-constant ERR-INVALID-MULTIPLIER (err u103))
(define-constant ERR-EXISTENTIAL-CRISIS-OVERFLOW (err u105))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var ai-advancement-multiplier uint u100)
(define-data-var global-obsolescence-rate uint u5)
(define-data-var total-careers-doomed uint u0)

;; Career doom registry
(define-map career-doom-registry
  { user: principal }
  {
    profession: (string-ascii 50),
    doom-start-date: uint,
    years-predicted: uint,
    days-remaining: uint,
    despair-level: uint,
    is-obsolete: bool
  }
)

;; Profession risk factors (higher = more doomed)
(define-map profession-risk-factors
  { profession: (string-ascii 50) }
  { risk-multiplier: uint }
)

;; AI progress tracking
(define-map ai-capabilities
  { capability: (string-ascii 50) }
  {
    human-benchmark: uint,
    ai-performance: uint,
    improvement-rate: uint,
    last-updated: uint
  }
)

;; Initialize profession risk factors
(map-set profession-risk-factors { profession: "software-engineer" } { risk-multiplier: u200 })
(map-set profession-risk-factors { profession: "data-analyst" } { risk-multiplier: u180 })
(map-set profession-risk-factors { profession: "graphic-designer" } { risk-multiplier: u150 })
(map-set profession-risk-factors { profession: "writer" } { risk-multiplier: u130 })
(map-set profession-risk-factors { profession: "teacher" } { risk-multiplier: u80 })
(map-set profession-risk-factors { profession: "doctor" } { risk-multiplier: u60 })
(map-set profession-risk-factors { profession: "lawyer" } { risk-multiplier: u120 })
(map-set profession-risk-factors { profession: "accountant" } { risk-multiplier: u190 })
(map-set profession-risk-factors { profession: "translator" } { risk-multiplier: u220 })
(map-set profession-risk-factors { profession: "photographer" } { risk-multiplier: u140 })

;; Initialize AI capabilities
(map-set ai-capabilities { capability: "image-generation" } 
  { human-benchmark: u70, ai-performance: u85, improvement-rate: u15, last-updated: u1 })
(map-set ai-capabilities { capability: "text-generation" } 
  { human-benchmark: u75, ai-performance: u80, improvement-rate: u20, last-updated: u1 })
(map-set ai-capabilities { capability: "code-generation" } 
  { human-benchmark: u80, ai-performance: u75, improvement-rate: u25, last-updated: u1 })
(map-set ai-capabilities { capability: "data-analysis" } 
  { human-benchmark: u85, ai-performance: u90, improvement-rate: u10, last-updated: u1 })

;; Public functions

;; Initialize career doom for a user
(define-public (initialize-career-doom (years uint) (profession (string-ascii 50)))
  (let (
    (risk-data (default-to { risk-multiplier: u100 } 
                           (map-get? profession-risk-factors { profession: profession })))
    (base-days (* years u365))
    (risk-adjusted-days (/ (* base-days u100) (get risk-multiplier risk-data)))
    (ai-adjusted-days (/ (* risk-adjusted-days u100) (var-get ai-advancement-multiplier)))
    (final-days (if (< ai-adjusted-days u30) u30 ai-adjusted-days))
    (initial-despair (calculate-initial-despair profession years))
  )
    (asserts! (> (len profession) u0) ERR-INVALID-PROFESSION)
    (asserts! (> years u0) ERR-INVALID-PROFESSION)
    (asserts! (< initial-despair u1000) ERR-EXISTENTIAL-CRISIS-OVERFLOW)
    
    (map-set career-doom-registry 
      { user: tx-sender }
      {
        profession: profession,
        doom-start-date: stacks-block-height,
        years-predicted: years,
        days-remaining: final-days,
        despair-level: initial-despair,
        is-obsolete: false
      }
    )
    
    (var-set total-careers-doomed (+ (var-get total-careers-doomed) u1))
    (ok final-days)
  )
)

;; Get days until career obsolescence
(define-read-only (get-days-until-obsolescence (user principal))
  (match (map-get? career-doom-registry { user: user })
    career-data (some (get days-remaining career-data))
    none
  )
)

;; Update AI advancement multiplier (only contract owner)
(define-public (update-ai-progress-multiplier (multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= multiplier u50) (<= multiplier u500)) ERR-INVALID-MULTIPLIER)
    (var-set ai-advancement-multiplier multiplier)
    (ok true)
  )
)

;; Calculate current despair level for user
(define-read-only (calculate-despair-level (user principal))
  (match (map-get? career-doom-registry { user: user })
    career-data 
      (let (
        (days-passed (- stacks-block-height (get doom-start-date career-data)))
        (total-predicted-days (* (get years-predicted career-data) u365))
        (progress-ratio (if (> total-predicted-days u0)
                           (/ (* days-passed u100) total-predicted-days)
                           u100))
        (base-despair (get despair-level career-data))
        (time-multiplier (+ u100 (* progress-ratio u2)))
        (current-despair (/ (* base-despair time-multiplier) u100))
      )
        (some (if (< current-despair u999) current-despair u999))
      )
    none
  )
)

;; Update career doom countdown (simulate passage of time)
(define-public (update-career-countdown (user principal) (days-elapsed uint))
  (match (map-get? career-doom-registry { user: user })
    career-data
      (let (
        (current-days (get days-remaining career-data))
        (new-days-remaining (if (> current-days days-elapsed)
                               (- current-days days-elapsed)
                               u0))
        (is-now-obsolete (is-eq new-days-remaining u0))
        (updated-despair (if is-now-obsolete u999 (get despair-level career-data)))
      )
        (map-set career-doom-registry 
          { user: user }
          (merge career-data {
            days-remaining: new-days-remaining,
            is-obsolete: is-now-obsolete,
            despair-level: updated-despair
          })
        )
        (ok new-days-remaining)
      )
    ERR-NOT-AUTHORIZED
  )
)

;; Get career doom status
(define-read-only (get-career-doom-status (user principal))
  (map-get? career-doom-registry { user: user })
)

;; Get AI advancement statistics
(define-read-only (get-ai-advancement-stats)
  {
    ai-multiplier: (var-get ai-advancement-multiplier),
    obsolescence-rate: (var-get global-obsolescence-rate),
    total-doomed-careers: (var-get total-careers-doomed)
  }
)

;; Update AI capability performance
(define-public (update-ai-capability (capability (string-ascii 50)) (new-performance uint) (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (<= new-performance u100) (<= new-rate u50)) ERR-INVALID-MULTIPLIER)
    
    (match (map-get? ai-capabilities { capability: capability })
      existing-data
        (begin
          (map-set ai-capabilities 
            { capability: capability }
            (merge existing-data {
              ai-performance: new-performance,
              improvement-rate: new-rate,
              last-updated: stacks-block-height
            })
          )
          (ok true)
        )
      (ok false)
    )
  )
)

;; Get profession risk assessment
(define-read-only (get-profession-risk (profession (string-ascii 50)))
  (default-to { risk-multiplier: u100 } 
             (map-get? profession-risk-factors { profession: profession }))
)

;; Calculate anxiety score based on multiple factors
(define-read-only (calculate-comprehensive-anxiety (user principal))
  (match (map-get? career-doom-registry { user: user })
    career-data
      (let (
        (base-despair (get despair-level career-data))
        (days-left (get days-remaining career-data))
        (profession (get profession career-data))
        (risk-factor (get risk-multiplier (get-profession-risk profession)))
        (time-pressure (if (< days-left u365) u150 u100))
        (ai-threat (var-get ai-advancement-multiplier))
        (composite-anxiety (/ (* base-despair risk-factor time-pressure ai-threat) u1000000))
      )
        (some (if (< composite-anxiety u999) composite-anxiety u999))
      )
    none
  )
)

;; Private helper functions

;; Calculate initial despair level based on profession and years
(define-private (calculate-initial-despair (profession (string-ascii 50)) (years uint))
  (let (
    (base-despair u50)
    (profession-modifier (get risk-multiplier (get-profession-risk profession)))
    (time-modifier (if (< years u5) u150 (if (< years u15) u100 u80)))
    (calculated-despair (/ (* base-despair profession-modifier time-modifier) u10000))
  )
    (if (< calculated-despair u999) calculated-despair u999)
  )
)

;; Emergency career reset (for testing purposes)
(define-public (emergency-reset-career (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-delete career-doom-registry { user: user })
    (ok true)
  )
)

;; title: job-obsolescence-countdown-timer
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

