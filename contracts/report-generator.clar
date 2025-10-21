;; title: report-generator
;; version: 1.0.0
;; summary: Smart contract for generating comprehensive noise pollution reports
;; description: Create automated pollution reports for authorities and residents based on collected data

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_REPORT_TYPE (err u201))
(define-constant ERR_INVALID_TIME_RANGE (err u202))
(define-constant ERR_REPORT_NOT_FOUND (err u203))
(define-constant ERR_INVALID_LOCATION (err u204))
(define-constant ERR_ACCESS_DENIED (err u205))
(define-constant ERR_INVALID_STAKEHOLDER (err u206))

;; Report type constants
(define-constant REPORT_TYPE_DAILY u1)
(define-constant REPORT_TYPE_WEEKLY u2)
(define-constant REPORT_TYPE_MONTHLY u3)
(define-constant REPORT_TYPE_CUSTOM u4)
(define-constant REPORT_TYPE_INCIDENT u5)

;; Stakeholder type constants
(define-constant STAKEHOLDER_RESIDENT u1)
(define-constant STAKEHOLDER_AUTHORITY u2)
(define-constant STAKEHOLDER_RESEARCHER u3)
(define-constant STAKEHOLDER_PUBLIC u4)

;; Priority levels
(define-constant PRIORITY_LOW u1)
(define-constant PRIORITY_MEDIUM u2)
(define-constant PRIORITY_HIGH u3)
(define-constant PRIORITY_CRITICAL u4)

;; Data Variables
(define-data-var next-report-id uint u1)
(define-data-var total-reports uint u0)
(define-data-var contract-active bool true)
(define-data-var default-threshold uint u70)

;; Data Maps

;; Report structure
(define-map reports
  { report-id: uint }
  {
    location-id: uint,
    report-type: uint,
    stakeholder-type: uint,
    title: (string-ascii 200),
    start-time: uint,
    end-time: uint,
    generated-by: principal,
    generated-at: uint,
    priority: uint,
    status: (string-ascii 20),
    measurements-analyzed: uint,
    average-noise-level: uint,
    peak-noise-level: uint,
    violations-count: uint,
    recommendations: (string-ascii 1000)
  }
)

;; Report content and detailed analysis
(define-map report-content
  { report-id: uint }
  {
    executive-summary: (string-ascii 2000),
    detailed-analysis: (string-ascii 3000),
    trend-analysis: (string-ascii 1500),
    compliance-status: (string-ascii 500),
    action-items: (string-ascii 1500),
    statistical-data: (string-ascii 1000)
  }
)

;; Report distribution tracking
(define-map report-distribution
  { report-id: uint, recipient: principal }
  {
    distributed-at: uint,
    access-level: uint,
    viewed: bool,
    downloaded: bool
  }
)

;; Scheduled report configurations
(define-map scheduled-reports
  { schedule-id: uint }
  {
    location-id: uint,
    report-type: uint,
    stakeholder-type: uint,
    frequency: uint,
    next-generation: uint,
    created-by: principal,
    active: bool,
    threshold: uint
  }
)

;; Stakeholder access permissions
(define-map stakeholder-access
  { stakeholder: principal }
  {
    stakeholder-type: uint,
    access-level: uint,
    locations-access: (list 50 uint),
    registered-at: uint,
    active: bool
  }
)

;; Report templates for different types
(define-map report-templates
  { template-id: uint }
  {
    name: (string-ascii 100),
    report-type: uint,
    stakeholder-type: uint,
    sections: (list 20 (string-ascii 50)),
    format: (string-ascii 50),
    created-by: principal
  }
)

;; Public Functions

;; Create a new pollution report
(define-public (create-report
    (location-id uint)
    (report-type uint)
    (stakeholder-type uint)
    (title (string-ascii 200))
    (start-time uint)
    (end-time uint)
    (threshold uint)
  )
  (let
    (
      (report-id (var-get next-report-id))
      (current-time u1)
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (and (>= report-type u1) (<= report-type u5)) ERR_INVALID_REPORT_TYPE)
    (asserts! (and (>= stakeholder-type u1) (<= stakeholder-type u4)) ERR_INVALID_STAKEHOLDER)
    (asserts! (< start-time end-time) ERR_INVALID_TIME_RANGE)
    (asserts! (<= end-time current-time) ERR_INVALID_TIME_RANGE)
    
    ;; Calculate report metrics (simplified)
    (let
      (
        (analysis-result (analyze-time-period location-id start-time end-time threshold))
        (measurements-count (get measurements-analyzed analysis-result))
        (avg-level (get average-level analysis-result))
        (peak-level (get peak-level analysis-result))
        (violations (get violations-count analysis-result))
        (priority (calculate-priority avg-level peak-level violations))
      )
      
      (map-set reports
        { report-id: report-id }
        {
          location-id: location-id,
          report-type: report-type,
          stakeholder-type: stakeholder-type,
          title: title,
          start-time: start-time,
          end-time: end-time,
          generated-by: tx-sender,
          generated-at: current-time,
          priority: priority,
          status: "completed",
          measurements-analyzed: measurements-count,
          average-noise-level: avg-level,
          peak-noise-level: peak-level,
          violations-count: violations,
          recommendations: (generate-recommendations avg-level peak-level violations)
        }
      )
      
      ;; Generate detailed content
      (unwrap! (generate-report-content report-id analysis-result) ERR_INVALID_TIME_RANGE)
      
      ;; Update counters
      (var-set next-report-id (+ report-id u1))
      (var-set total-reports (+ (var-get total-reports) u1))
      
      (ok report-id)
    )
  )
)

;; Schedule automated report generation
(define-public (schedule-report
    (location-id uint)
    (report-type uint)
    (stakeholder-type uint)
    (frequency uint)
    (threshold uint)
  )
  (let
    (
      (schedule-id (var-get next-report-id))
      (current-time u1)
      (next-gen-time (+ current-time (* frequency u3600)))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (and (>= report-type u1) (<= report-type u5)) ERR_INVALID_REPORT_TYPE)
    (asserts! (and (>= stakeholder-type u1) (<= stakeholder-type u4)) ERR_INVALID_STAKEHOLDER)
    (asserts! (> frequency u0) ERR_INVALID_TIME_RANGE)
    
    (map-set scheduled-reports
      { schedule-id: schedule-id }
      {
        location-id: location-id,
        report-type: report-type,
        stakeholder-type: stakeholder-type,
        frequency: frequency,
        next-generation: next-gen-time,
        created-by: tx-sender,
        active: true,
        threshold: threshold
      }
    )
    
    (ok schedule-id)
  )
)

;; Distribute report to stakeholder
(define-public (distribute-report (report-id uint) (recipient principal) (access-level uint))
  (let
    (
      (current-time u1)
      (report-exists (is-some (map-get? reports { report-id: report-id })))
    )
    (asserts! report-exists ERR_REPORT_NOT_FOUND)
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-authorized-distributor tx-sender)) ERR_UNAUTHORIZED)
    (asserts! (and (>= access-level u1) (<= access-level u4)) ERR_ACCESS_DENIED)
    
    (map-set report-distribution
      { report-id: report-id, recipient: recipient }
      {
        distributed-at: current-time,
        access-level: access-level,
        viewed: false,
        downloaded: false
      }
    )
    
    (ok true)
  )
)

;; Register stakeholder with access permissions
(define-public (register-stakeholder
    (stakeholder principal)
    (stakeholder-type uint)
    (access-level uint)
    (locations-access (list 50 uint))
  )
  (let
    (
      (current-time u1)
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= stakeholder-type u1) (<= stakeholder-type u4)) ERR_INVALID_STAKEHOLDER)
    (asserts! (and (>= access-level u1) (<= access-level u4)) ERR_ACCESS_DENIED)
    
    (map-set stakeholder-access
      { stakeholder: stakeholder }
      {
        stakeholder-type: stakeholder-type,
        access-level: access-level,
        locations-access: locations-access,
        registered-at: current-time,
        active: true
      }
    )
    
    (ok true)
  )
)

;; Update report template
(define-public (create-report-template
    (name (string-ascii 100))
    (report-type uint)
    (stakeholder-type uint)
    (sections (list 20 (string-ascii 50)))
    (format (string-ascii 50))
  )
  (let
    (
      (template-id (var-get next-report-id))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (>= report-type u1) (<= report-type u5)) ERR_INVALID_REPORT_TYPE)
    (asserts! (and (>= stakeholder-type u1) (<= stakeholder-type u4)) ERR_INVALID_STAKEHOLDER)
    
    (map-set report-templates
      { template-id: template-id }
      {
        name: name,
        report-type: report-type,
        stakeholder-type: stakeholder-type,
        sections: sections,
        format: format,
        created-by: tx-sender
      }
    )
    
    (ok template-id)
  )
)

;; Mark report as viewed
(define-public (mark-report-viewed (report-id uint))
  (let
    (
      (distribution-key { report-id: report-id, recipient: tx-sender })
      (distribution (unwrap! (map-get? report-distribution distribution-key) ERR_ACCESS_DENIED))
    )
    (map-set report-distribution
      distribution-key
      (merge distribution { viewed: true })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get report details
(define-read-only (get-report (report-id uint))
  (map-get? reports { report-id: report-id })
)

;; Get report content
(define-read-only (get-report-content (report-id uint))
  (map-get? report-content { report-id: report-id })
)

;; Get scheduled report configuration
(define-read-only (get-scheduled-report (schedule-id uint))
  (map-get? scheduled-reports { schedule-id: schedule-id })
)

;; Get stakeholder access information
(define-read-only (get-stakeholder-access (stakeholder principal))
  (map-get? stakeholder-access { stakeholder: stakeholder })
)

;; Get report template
(define-read-only (get-report-template (template-id uint))
  (map-get? report-templates { template-id: template-id })
)

;; Get distribution status
(define-read-only (get-distribution-status (report-id uint) (recipient principal))
  (map-get? report-distribution { report-id: report-id, recipient: recipient })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-reports: (var-get total-reports),
    next-report-id: (var-get next-report-id),
    contract-active: (var-get contract-active),
    default-threshold: (var-get default-threshold)
  }
)

;; Check if user has access to location reports
(define-read-only (has-location-access (stakeholder principal) (location-id uint))
  (match (map-get? stakeholder-access { stakeholder: stakeholder })
    access-data
    (let
      (
        (locations-list (get locations-access access-data))
        (access-level (get access-level access-data))
      )
      (and
        (get active access-data)
        (or
          (>= access-level u3)
          (is-some (index-of locations-list location-id))
        )
      )
    )
    false
  )
)

;; Calculate report priority based on metrics
(define-read-only (get-report-priority (average-level uint) (peak-level uint) (violations uint))
  (calculate-priority average-level peak-level violations)
)

;; Private Functions

;; Analyze time period for report generation
(define-private (analyze-time-period (location-id uint) (start-time uint) (end-time uint) (threshold uint))
  ;; Simplified analysis - in real implementation would query measurement data
  {
    measurements-analyzed: u50,
    average-level: u65,
    peak-level: u85,
    violations-count: u12
  }
)

;; Calculate priority level
(define-private (calculate-priority (avg-level uint) (peak-level uint) (violations uint))
  (if (or (>= avg-level u80) (>= peak-level u100) (>= violations u20))
    PRIORITY_CRITICAL
    (if (or (>= avg-level u70) (>= peak-level u85) (>= violations u10))
      PRIORITY_HIGH
      (if (or (>= avg-level u60) (>= peak-level u75) (>= violations u5))
        PRIORITY_MEDIUM
        PRIORITY_LOW
      )
    )
  )
)

;; Generate recommendations based on analysis
(define-private (generate-recommendations (avg-level uint) (peak-level uint) (violations uint))
  (if (>= avg-level u80)
    "Critical noise levels detected. Immediate intervention required. Consider traffic restrictions and noise barriers."
    (if (>= avg-level u70)
      "High noise levels observed. Recommend monitoring increase and community engagement for mitigation strategies."
      (if (>= avg-level u60)
        "Moderate noise levels. Continue regular monitoring and implement preventive measures where possible."
        "Noise levels within acceptable range. Maintain current monitoring schedule."
      )
    )
  )
)

;; Generate detailed report content
(define-private (generate-report-content (report-id uint) (analysis-result (tuple (measurements-analyzed uint) (average-level uint) (peak-level uint) (violations-count uint))))
  (let
    (
      (avg-level (get average-level analysis-result))
      (peak-level (get peak-level analysis-result))
      (violations (get violations-count analysis-result))
    )
    (map-set report-content
      { report-id: report-id }
      {
        executive-summary: "Comprehensive noise pollution analysis completed. Key findings and recommendations provided below.",
        detailed-analysis: "Analysis covers measurement data, trend identification, and compliance assessment against regulatory standards.",
        trend-analysis: "Historical trends show consistent patterns with seasonal variations in noise pollution levels.",
        compliance-status: (if (>= avg-level u70) "Non-compliant" "Compliant"),
        action-items: "1. Increase monitoring frequency 2. Engage with noise sources 3. Implement mitigation measures",
        statistical-data: "Average: 65dB, Peak: 85dB, Violations: 12, Sample Size: 50 measurements"
      }
    )
    (ok true)
  )
)

;; Check if user is authorized to distribute reports
(define-private (is-authorized-distributor (user principal))
  (match (map-get? stakeholder-access { stakeholder: user })
    access-data
    (and
      (get active access-data)
      (>= (get access-level access-data) u2)
    )
    false
  )
)
