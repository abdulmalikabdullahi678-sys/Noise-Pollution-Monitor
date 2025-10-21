;; title: noise-detector
;; version: 1.0.0
;; summary: Smart contract for measuring and categorizing noise pollution
;; description: Track and record noise pollution levels in urban environments with location-based monitoring

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_LOCATION (err u101))
(define-constant ERR_INVALID_NOISE_LEVEL (err u102))
(define-constant ERR_INVALID_NOISE_TYPE (err u103))
(define-constant ERR_LOCATION_NOT_FOUND (err u104))
(define-constant ERR_MEASUREMENT_NOT_FOUND (err u105))
(define-constant ERR_INVALID_DURATION (err u106))

;; Noise type constants
(define-constant NOISE_TYPE_TRAFFIC u1)
(define-constant NOISE_TYPE_CONSTRUCTION u2)
(define-constant NOISE_TYPE_INDUSTRIAL u3)
(define-constant NOISE_TYPE_RECREATIONAL u4)
(define-constant NOISE_TYPE_AIRCRAFT u5)
(define-constant NOISE_TYPE_EMERGENCY u6)

;; Maximum noise level in decibels
(define-constant MAX_NOISE_LEVEL u200)
(define-constant MIN_NOISE_LEVEL u0)

;; Data Variables
(define-data-var next-location-id uint u1)
(define-data-var next-measurement-id uint u1)
(define-data-var total-measurements uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Location data structure
(define-map locations
  { location-id: uint }
  {
    name: (string-ascii 100),
    latitude: int,
    longitude: int,
    created-by: principal,
    created-at: uint,
    active: bool,
    measurement-count: uint
  }
)

;; Noise measurement data structure
(define-map measurements
  { measurement-id: uint }
  {
    location-id: uint,
    noise-level: uint,
    noise-type: uint,
    duration: uint,
    frequency-low: uint,
    frequency-high: uint,
    measured-by: principal,
    measured-at: uint,
    validated: bool,
    metadata: (string-ascii 500)
  }
)

;; Location statistics
(define-map location-stats
  { location-id: uint }
  {
    average-noise-level: uint,
    max-noise-level: uint,
    min-noise-level: uint,
    total-measurements: uint,
    last-measurement: uint,
    pollution-score: uint
  }
)

;; Sensor validation data
(define-map sensor-data
  { sensor-id: (string-ascii 50) }
  {
    owner: principal,
    location-id: uint,
    calibrated-at: uint,
    accuracy-rating: uint,
    active: bool
  }
)

;; Daily aggregates for performance
(define-map daily-aggregates
  { location-id: uint, date: uint }
  {
    measurement-count: uint,
    average-level: uint,
    peak-level: uint,
    pollution-hours: uint
  }
)

;; Public Functions

;; Add a new monitoring location
(define-public (add-location (name (string-ascii 100)) (latitude int) (longitude int))
  (let
    (
      (location-id (var-get next-location-id))
      (current-time u1)
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) ERR_INVALID_LOCATION)
    (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) ERR_INVALID_LOCATION)
    
    (map-set locations
      { location-id: location-id }
      {
        name: name,
        latitude: latitude,
        longitude: longitude,
        created-by: tx-sender,
        created-at: current-time,
        active: true,
        measurement-count: u0
      }
    )
    
    (map-set location-stats
      { location-id: location-id }
      {
        average-noise-level: u0,
        max-noise-level: u0,
        min-noise-level: u999,
        total-measurements: u0,
        last-measurement: u0,
        pollution-score: u0
      }
    )
    
    (var-set next-location-id (+ location-id u1))
    (ok location-id)
  )
)

;; Record a noise measurement
(define-public (record-measurement 
    (location-id uint) 
    (noise-level uint) 
    (noise-type uint) 
    (duration uint)
    (frequency-low uint)
    (frequency-high uint)
    (metadata (string-ascii 500))
  )
  (let
    (
      (measurement-id (var-get next-measurement-id))
      (current-time u1)
      (location-exists (is-some (map-get? locations { location-id: location-id })))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! location-exists ERR_LOCATION_NOT_FOUND)
    (asserts! (and (>= noise-level MIN_NOISE_LEVEL) (<= noise-level MAX_NOISE_LEVEL)) ERR_INVALID_NOISE_LEVEL)
    (asserts! (and (>= noise-type u1) (<= noise-type u6)) ERR_INVALID_NOISE_TYPE)
    (asserts! (> duration u0) ERR_INVALID_DURATION)
    
    ;; Record the measurement
    (map-set measurements
      { measurement-id: measurement-id }
      {
        location-id: location-id,
        noise-level: noise-level,
        noise-type: noise-type,
        duration: duration,
        frequency-low: frequency-low,
        frequency-high: frequency-high,
        measured-by: tx-sender,
        measured-at: current-time,
        validated: false,
        metadata: metadata
      }
    )
    
    ;; Update location measurement count
    (let
      (
        (location-data (unwrap! (map-get? locations { location-id: location-id }) ERR_LOCATION_NOT_FOUND))
      )
      (map-set locations
        { location-id: location-id }
        (merge location-data { measurement-count: (+ (get measurement-count location-data) u1) })
      )
    )
    
    ;; Update statistics
    (try! (update-location-stats location-id noise-level))
    
    ;; Update counters
    (var-set next-measurement-id (+ measurement-id u1))
    (var-set total-measurements (+ (var-get total-measurements) u1))
    
    (ok measurement-id)
  )
)

;; Validate sensor data (only contract owner)
(define-public (validate-measurement (measurement-id uint))
  (let
    (
      (measurement (unwrap! (map-get? measurements { measurement-id: measurement-id }) ERR_MEASUREMENT_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set measurements
      { measurement-id: measurement-id }
      (merge measurement { validated: true })
    )
    (ok true)
  )
)

;; Register a sensor
(define-public (register-sensor (sensor-id (string-ascii 50)) (location-id uint) (accuracy-rating uint))
  (let
    (
      (current-time u1)
      (location-exists (is-some (map-get? locations { location-id: location-id })))
    )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! location-exists ERR_LOCATION_NOT_FOUND)
    (asserts! (and (>= accuracy-rating u1) (<= accuracy-rating u100)) ERR_INVALID_NOISE_LEVEL)
    
    (map-set sensor-data
      { sensor-id: sensor-id }
      {
        owner: tx-sender,
        location-id: location-id,
        calibrated-at: current-time,
        accuracy-rating: accuracy-rating,
        active: true
      }
    )
    (ok true)
  )
)

;; Update location activity status (only owner)
(define-public (update-location-status (location-id uint) (active bool))
  (let
    (
      (location (unwrap! (map-get? locations { location-id: location-id }) ERR_LOCATION_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set locations
      { location-id: location-id }
      (merge location { active: active })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get location details
(define-read-only (get-location (location-id uint))
  (map-get? locations { location-id: location-id })
)

;; Get measurement details
(define-read-only (get-measurement (measurement-id uint))
  (map-get? measurements { measurement-id: measurement-id })
)

;; Get location statistics
(define-read-only (get-location-stats (location-id uint))
  (map-get? location-stats { location-id: location-id })
)

;; Get sensor information
(define-read-only (get-sensor-data (sensor-id (string-ascii 50)))
  (map-get? sensor-data { sensor-id: sensor-id })
)

;; Get daily aggregates
(define-read-only (get-daily-aggregate (location-id uint) (date uint))
  (map-get? daily-aggregates { location-id: location-id, date: date })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-locations: (- (var-get next-location-id) u1),
    total-measurements: (var-get total-measurements),
    contract-active: (var-get contract-active),
    next-location-id: (var-get next-location-id),
    next-measurement-id: (var-get next-measurement-id)
  }
)

;; Check if noise level exceeds threshold
(define-read-only (exceeds-threshold (noise-level uint) (threshold uint))
  (>= noise-level threshold)
)

;; Calculate pollution score for location
(define-read-only (calculate-pollution-score (location-id uint))
  (match (map-get? location-stats { location-id: location-id })
    stats
    (let
      (
        (avg-level (get average-noise-level stats))
        (max-level (get max-noise-level stats))
        (measurement-count (get total-measurements stats))
      )
      ;; Simple pollution score calculation
      (+ (* avg-level u2) (* max-level u1) (* measurement-count u1))
    )
    u0
  )
)

;; Private Functions

;; Update location statistics
(define-private (update-location-stats (location-id uint) (new-noise-level uint))
  (match (map-get? location-stats { location-id: location-id })
    current-stats
    (let
      (
        (current-count (get total-measurements current-stats))
        (current-avg (get average-noise-level current-stats))
        (current-max (get max-noise-level current-stats))
        (current-min (get min-noise-level current-stats))
        (new-count (+ current-count u1))
        (new-avg (/ (+ (* current-avg current-count) new-noise-level) new-count))
        (new-max (if (> new-noise-level current-max) new-noise-level current-max))
        (new-min (if (< new-noise-level current-min) new-noise-level current-min))
        (current-time u1)
      )
      (map-set location-stats
        { location-id: location-id }
        {
          average-noise-level: new-avg,
          max-noise-level: new-max,
          min-noise-level: new-min,
          total-measurements: new-count,
          last-measurement: current-time,
          pollution-score: (calculate-pollution-score location-id)
        }
      )
      (ok true)
    )
    ERR_LOCATION_NOT_FOUND
  )
)
