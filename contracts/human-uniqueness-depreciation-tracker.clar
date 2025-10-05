;; Human Uniqueness Depreciation Tracker
;; Monitors which of your supposedly special skills AI just learned to do better

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SKILL-NOT-FOUND (err u103))
(define-constant ERR-AI-SUPREMACY-DETECTED (err u104))
(define-constant ERR-EXISTENTIAL-CRISIS-OVERFLOW (err u105))
(define-constant ERR-INVALID-COMPETENCY (err u106))
(define-constant ERR-SKILL-ALREADY-EXISTS (err u107))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var total-skills-tracked uint u0)
(define-data-var skills-surpassed-by-ai uint u0)
(define-data-var global-human-confidence uint u100)
(define-data-var ai-superiority-threshold uint u80)

;; Human skill registry
(define-map human-skills
  { skill: (string-ascii 50) }
  {
    creator: principal,
    human-competency: uint,
    ai-performance: uint,
    is-surpassed: bool,
    surpassed-date: uint,
    depreciation-rate: uint,
    uniqueness-score: uint,
    last-updated: uint
  }
)

;; User skill portfolios
(define-map user-skill-portfolios
  { user: principal }
  {
    total-skills: uint,
    obsolete-skills: uint,
    uniqueness-rating: uint,
    despair-coefficient: uint,
    last-assessment: uint
  }
)

;; User-specific skill tracking
(define-map user-skills
  { user: principal, skill: (string-ascii 50) }
  {
    proficiency: uint,
    years-experience: uint,
    confidence-level: uint,
    replacement-anxiety: uint,
    date-registered: uint
  }
)

;; AI capability milestones
(define-map ai-milestones
  { milestone-id: uint }
  {
    description: (string-ascii 100),
    skill-category: (string-ascii 50),
    human-benchmark: uint,
    ai-achievement: uint,
    impact-multiplier: uint,
    achievement-date: uint
  }
)

;; Skill categories with base depreciation rates
(define-map skill-categories
  { category: (string-ascii 50) }
  {
    base-depreciation-rate: uint,
    ai-threat-level: uint,
    human-defense-factor: uint
  }
)

;; Initialize skill categories
(map-set skill-categories { category: "creative" } 
  { base-depreciation-rate: u15, ai-threat-level: u120, human-defense-factor: u80 })
(map-set skill-categories { category: "analytical" } 
  { base-depreciation-rate: u25, ai-threat-level: u180, human-defense-factor: u60 })
(map-set skill-categories { category: "technical" } 
  { base-depreciation-rate: u30, ai-threat-level: u200, human-defense-factor: u50 })
(map-set skill-categories { category: "communication" } 
  { base-depreciation-rate: u10, ai-threat-level: u100, human-defense-factor: u90 })
(map-set skill-categories { category: "physical" } 
  { base-depreciation-rate: u5, ai-threat-level: u70, human-defense-factor: u120 })
(map-set skill-categories { category: "social" } 
  { base-depreciation-rate: u8, ai-threat-level: u85, human-defense-factor: u110 })

;; Initialize some AI milestones
(map-set ai-milestones { milestone-id: u1 }
  { description: "AI surpasses human image generation quality", 
    skill-category: "creative", human-benchmark: u75, ai-achievement: u85, 
    impact-multiplier: u150, achievement-date: u1000 })
(map-set ai-milestones { milestone-id: u2 }
  { description: "AI achieves human-level code generation", 
    skill-category: "technical", human-benchmark: u80, ai-achievement: u80, 
    impact-multiplier: u200, achievement-date: u1200 })
(map-set ai-milestones { milestone-id: u3 }
  { description: "AI surpasses human data analysis speed", 
    skill-category: "analytical", human-benchmark: u85, ai-achievement: u95, 
    impact-multiplier: u180, achievement-date: u1400 })

;; Public functions

;; Register a human skill
(define-public (register-human-skill (skill (string-ascii 50)) (competency uint))
  (let (
    (current-block stacks-block-height)
    (initial-uniqueness (calculate-initial-uniqueness skill competency))
  )
    (asserts! (> (len skill) u0) ERR-SKILL-NOT-FOUND)
    (asserts! (and (>= competency u1) (<= competency u100)) ERR-INVALID-COMPETENCY)
    (asserts! (is-none (map-get? human-skills { skill: skill })) ERR-SKILL-ALREADY-EXISTS)
    
    (map-set human-skills
      { skill: skill }
      {
        creator: tx-sender,
        human-competency: competency,
        ai-performance: u0,
        is-surpassed: false,
        surpassed-date: u0,
        depreciation-rate: u5,
        uniqueness-score: initial-uniqueness,
        last-updated: current-block
      }
    )
    
    (map-set user-skills
      { user: tx-sender, skill: skill }
      {
        proficiency: competency,
        years-experience: u1,
        confidence-level: u80,
        replacement-anxiety: u20,
        date-registered: current-block
      }
    )
    
    (var-set total-skills-tracked (+ (var-get total-skills-tracked) u1))
    (update-user-portfolio tx-sender)
    (ok true)
  )
)

;; Report AI surpassing human capability
(define-public (ai-surpasses-human (skill (string-ascii 50)) (ai-performance uint))
  (match (map-get? human-skills { skill: skill })
    skill-data
      (let (
        (human-competency (get human-competency skill-data))
        (surpassed (>= ai-performance (var-get ai-superiority-threshold)))
        (new-depreciation-rate (if surpassed u50 (get depreciation-rate skill-data)))
        (current-block stacks-block-height)
      )
        (asserts! (<= ai-performance u100) ERR-INVALID-COMPETENCY)
        
        (map-set human-skills
          { skill: skill }
          (merge skill-data {
            ai-performance: ai-performance,
            is-surpassed: surpassed,
            surpassed-date: (if surpassed current-block (get surpassed-date skill-data)),
            depreciation-rate: new-depreciation-rate,
            uniqueness-score: (if surpassed u10 (get uniqueness-score skill-data)),
            last-updated: current-block
          })
        )
        
        (if surpassed
          (begin
            (var-set skills-surpassed-by-ai (+ (var-get skills-surpassed-by-ai) u1))
            (update-global-confidence)
            (update-user-anxiety (get creator skill-data) skill)
          )
          true
        )
        
        (if surpassed ERR-AI-SUPREMACY-DETECTED (ok true))
      )
    ERR-SKILL-NOT-FOUND
  )
)

;; Get skill obsolescence status
(define-read-only (get-skill-obsolescence-status (skill (string-ascii 50)))
  (map-get? human-skills { skill: skill })
)

;; Calculate user's uniqueness score
(define-read-only (calculate-uniqueness-score (user principal))
  (match (map-get? user-skill-portfolios { user: user })
    portfolio (some (get uniqueness-rating portfolio))
    none
  )
)

;; Get comprehensive skill analysis
(define-read-only (get-skill-analysis (skill (string-ascii 50)))
  (match (map-get? human-skills { skill: skill })
    skill-data
      (let (
        (human-perf (get human-competency skill-data))
        (ai-perf (get ai-performance skill-data))
        (threat-level (if (get is-surpassed skill-data) u100 
                         (if (> ai-perf human-perf) u80
                             (if (> ai-perf u50) u60 u30))))
        (time-to-obsolescence (calculate-time-to-obsolescence skill-data))
      )
        (some {
          skill: skill,
          human-performance: human-perf,
          ai-performance: ai-perf,
          threat-level: threat-level,
          is-obsolete: (get is-surpassed skill-data),
          estimated-days-remaining: time-to-obsolescence,
          uniqueness-remaining: (get uniqueness-score skill-data)
        })
      )
    none
  )
)

;; Update user skill proficiency
(define-public (update-skill-proficiency (skill (string-ascii 50)) (new-proficiency uint) (years-exp uint))
  (match (map-get? user-skills { user: tx-sender, skill: skill })
    user-skill-data
      (begin
        (asserts! (and (>= new-proficiency u1) (<= new-proficiency u100)) ERR-INVALID-COMPETENCY)
        (map-set user-skills
          { user: tx-sender, skill: skill }
          (merge user-skill-data {
            proficiency: new-proficiency,
            years-experience: years-exp,
            confidence-level: (if (< (+ new-proficiency u10) u100) (+ new-proficiency u10) u100)
          })
        )
        (update-user-portfolio tx-sender)
        (ok true)
      )
    ERR-SKILL-NOT-FOUND
  )
)

;; Get user's complete skill portfolio
(define-read-only (get-user-portfolio (user principal))
  (map-get? user-skill-portfolios { user: user })
)

;; Get global AI dominance statistics
(define-read-only (get-ai-dominance-stats)
  {
    total-skills: (var-get total-skills-tracked),
    ai-surpassed-skills: (var-get skills-surpassed-by-ai),
    human-confidence: (var-get global-human-confidence),
    dominance-percentage: (if (> (var-get total-skills-tracked) u0)
                             (/ (* (var-get skills-surpassed-by-ai) u100) 
                                (var-get total-skills-tracked))
                             u0)
  }
)

;; Record AI milestone achievement
(define-public (record-ai-milestone (milestone-id uint) (description (string-ascii 100)) 
                                    (category (string-ascii 50)) (achievement-score uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= achievement-score u100) ERR-INVALID-COMPETENCY)
    
    (map-set ai-milestones
      { milestone-id: milestone-id }
      {
        description: description,
        skill-category: category,
        human-benchmark: u75,
        ai-achievement: achievement-score,
        impact-multiplier: u150,
        achievement-date: stacks-block-height
      }
    )
    
    (update-category-threat-levels category achievement-score)
    (ok true)
  )
)

;; Calculate despair coefficient for user
(define-read-only (calculate-user-despair (user principal))
  (match (map-get? user-skill-portfolios { user: user })
    portfolio
      (let (
        (total-skills (get total-skills portfolio))
        (obsolete-skills (get obsolete-skills portfolio))
        (uniqueness (get uniqueness-rating portfolio))
        (base-despair (if (> total-skills u0) 
                         (/ (* obsolete-skills u100) total-skills) 
                         u0))
        (uniqueness-modifier (- u100 uniqueness))
        (final-despair (+ base-despair (/ uniqueness-modifier u2)))
      )
        (some (if (< final-despair u999) final-despair u999))
      )
    none
  )
)

;; Private helper functions

;; Calculate initial uniqueness score for a skill
(define-private (calculate-initial-uniqueness (skill (string-ascii 50)) (competency uint))
  (let (
    (base-score u100)
    (competency-bonus (/ competency u2))
    (skill-length-bonus (if (< (len skill) u20) (len skill) u20))
  )
    (let ((total-score (+ base-score competency-bonus skill-length-bonus)))
      (if (< total-score u999) total-score u999))
  )
)

;; Update user's skill portfolio summary
(define-private (update-user-portfolio (user principal))
  (let (
    (current-portfolio (default-to 
      { total-skills: u0, obsolete-skills: u0, uniqueness-rating: u100, 
        despair-coefficient: u0, last-assessment: u0 }
      (map-get? user-skill-portfolios { user: user })))
    (updated-portfolio (merge current-portfolio {
      total-skills: (+ (get total-skills current-portfolio) u1),
      uniqueness-rating: (if (> (- (get uniqueness-rating current-portfolio) u5) u1) (- (get uniqueness-rating current-portfolio) u5) u1),
      last-assessment: stacks-block-height
    }))
  )
    (map-set user-skill-portfolios { user: user } updated-portfolio)
    true
  )
)

;; Update global human confidence based on AI advances
(define-private (update-global-confidence)
  (let (
    (current-confidence (var-get global-human-confidence))
    (decline-amount u3)
    (new-confidence (if (> current-confidence decline-amount) 
                       (- current-confidence decline-amount) 
                       u1))
  )
    (var-set global-human-confidence new-confidence)
    true
  )
)

;; Update user anxiety when their skill is surpassed
(define-private (update-user-anxiety (user principal) (skill (string-ascii 50)))
  (match (map-get? user-skills { user: user, skill: skill })
    user-skill
      (begin
        (map-set user-skills
          { user: user, skill: skill }
          (merge user-skill {
            replacement-anxiety: u95,
            confidence-level: u10
          })
        )
        true
      )
    false
  )
)

;; Calculate estimated time until skill obsolescence
(define-private (calculate-time-to-obsolescence (skill-data (tuple (creator principal) (human-competency uint) (ai-performance uint) (is-surpassed bool) (surpassed-date uint) (depreciation-rate uint) (uniqueness-score uint) (last-updated uint))))
  (let (
    (human-perf (get human-competency skill-data))
    (ai-perf (get ai-performance skill-data))
    (depreciation (get depreciation-rate skill-data))
    (performance-gap (if (> human-perf ai-perf) (- human-perf ai-perf) u0))
    (days-remaining (if (> depreciation u0) (/ (* performance-gap u365) depreciation) u9999))
  )
    (if (get is-surpassed skill-data) u0 days-remaining)
  )
)

;; Update threat levels for skill categories
(define-private (update-category-threat-levels (category (string-ascii 50)) (ai-score uint))
  (match (map-get? skill-categories { category: category })
    category-data
      (let (
        (new-threat (+ (get ai-threat-level category-data) u10))
        (new-defense (if (> (- (get human-defense-factor category-data) u5) u10) (- (get human-defense-factor category-data) u5) u10))
      )
        (map-set skill-categories
          { category: category }
          (merge category-data {
            ai-threat-level: (if (< new-threat u300) new-threat u300),
            human-defense-factor: new-defense
          })
        )
        true
      )
    false
  )
)

;; Emergency reset for user portfolio (testing purposes)
(define-public (emergency-reset-user-portfolio (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-delete user-skill-portfolios { user: user })
    (ok true)
  )
)

;; title: human-uniqueness-depreciation-tracker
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

