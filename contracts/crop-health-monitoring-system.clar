;; Crop Health Monitoring System
;; Analyzes drone imagery, monitors soil conditions, and tracks crop health

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))

;; Health status codes
(define-constant health-excellent u5)
(define-constant health-good u4)
(define-constant health-fair u3)
(define-constant health-poor u2)
(define-constant health-critical u1)

;; Data Variables
(define-data-var field-counter uint u0)
(define-data-var sensor-counter uint u0)
(define-data-var report-counter uint u0)

;; Data Maps
(define-map fields
  { field-id: uint }
  {
    owner: principal,
    location: (string-ascii 100),
    area-hectares: uint,
    crop-type: (string-ascii 50),
    planting-date: uint,
    active: bool
  }
)

(define-map field-health-data
  { field-id: uint, timestamp: uint }
  {
    health-score: uint,
    vegetation-index: uint,
    pest-level: uint,
    disease-level: uint,
    stress-level: uint,
    growth-stage: uint,
    predicted-yield: uint
  }
)

(define-map soil-sensors
  { sensor-id: uint }
  {
    field-id: uint,
    location: (string-ascii 100),
    moisture-level: uint,
    temperature: uint,
    ph-level: uint,
    nitrogen-ppm: uint,
    phosphorus-ppm: uint,
    potassium-ppm: uint,
    last-reading: uint,
    active: bool
  }
)

(define-map pest-detections
  { field-id: uint, detection-id: uint }
  {
    pest-type: (string-ascii 50),
    severity: uint,
    location: (string-ascii 100),
    detected-at: uint,
    resolved: bool
  }
)

(define-map disease-detections
  { field-id: uint, detection-id: uint }
  {
    disease-type: (string-ascii 50),
    severity: uint,
    affected-area: uint,
    detected-at: uint,
    resolved: bool
  }
)

(define-map field-reports
  { report-id: uint }
  {
    field-id: uint,
    report-type: (string-ascii 30),
    summary: (string-ascii 200),
    recommendations: (string-ascii 200),
    created-at: uint,
    created-by: principal
  }
)

;; Read-only functions
(define-read-only (get-field (field-id uint))
  (map-get? fields { field-id: field-id })
)

(define-read-only (get-field-health (field-id uint) (timestamp uint))
  (map-get? field-health-data { field-id: field-id, timestamp: timestamp })
)

(define-read-only (get-soil-sensor (sensor-id uint))
  (map-get? soil-sensors { sensor-id: sensor-id })
)

(define-read-only (get-pest-detection (field-id uint) (detection-id uint))
  (map-get? pest-detections { field-id: field-id, detection-id: detection-id })
)

(define-read-only (get-disease-detection (field-id uint) (detection-id uint))
  (map-get? disease-detections { field-id: field-id, detection-id: detection-id })
)

(define-read-only (get-report (report-id uint))
  (map-get? field-reports { report-id: report-id })
)

(define-read-only (get-field-counter)
  (ok (var-get field-counter))
)

(define-read-only (calculate-health-score (vegetation-index uint) (pest-level uint) (disease-level uint) (stress-level uint))
  (let
    (
      (base-score vegetation-index)
      (pest-penalty (* pest-level u10))
      (disease-penalty (* disease-level u15))
      (stress-penalty (* stress-level u5))
      (total-penalty (+ pest-penalty (+ disease-penalty stress-penalty)))
    )
    (if (>= base-score total-penalty)
      (ok (- base-score total-penalty))
      (ok u0)
    )
  )
)

;; Public functions
(define-public (register-field (location (string-ascii 100)) (area-hectares uint) (crop-type (string-ascii 50)) (planting-date uint))
  (let
    (
      (new-field-id (+ (var-get field-counter) u1))
    )
    (asserts! (> area-hectares u0) err-invalid-input)
    (map-set fields
      { field-id: new-field-id }
      {
        owner: tx-sender,
        location: location,
        area-hectares: area-hectares,
        crop-type: crop-type,
        planting-date: planting-date,
        active: true
      }
    )
    (var-set field-counter new-field-id)
    (ok new-field-id)
  )
)

(define-public (update-field-health 
  (field-id uint) 
  (timestamp uint)
  (vegetation-index uint)
  (pest-level uint)
  (disease-level uint)
  (stress-level uint)
  (growth-stage uint)
  (predicted-yield uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
      (health-score-result (unwrap! (calculate-health-score vegetation-index pest-level disease-level stress-level) err-invalid-input))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (asserts! (get active field) err-invalid-input)
    (map-set field-health-data
      { field-id: field-id, timestamp: timestamp }
      {
        health-score: health-score-result,
        vegetation-index: vegetation-index,
        pest-level: pest-level,
        disease-level: disease-level,
        stress-level: stress-level,
        growth-stage: growth-stage,
        predicted-yield: predicted-yield
      }
    )
    (ok health-score-result)
  )
)

(define-public (register-soil-sensor 
  (field-id uint)
  (location (string-ascii 100))
  (moisture-level uint)
  (temperature uint)
  (ph-level uint)
  (nitrogen-ppm uint)
  (phosphorus-ppm uint)
  (potassium-ppm uint)
  (timestamp uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
      (new-sensor-id (+ (var-get sensor-counter) u1))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (map-set soil-sensors
      { sensor-id: new-sensor-id }
      {
        field-id: field-id,
        location: location,
        moisture-level: moisture-level,
        temperature: temperature,
        ph-level: ph-level,
        nitrogen-ppm: nitrogen-ppm,
        phosphorus-ppm: phosphorus-ppm,
        potassium-ppm: potassium-ppm,
        last-reading: timestamp,
        active: true
      }
    )
    (var-set sensor-counter new-sensor-id)
    (ok new-sensor-id)
  )
)

(define-public (update-soil-sensor
  (sensor-id uint)
  (moisture-level uint)
  (temperature uint)
  (ph-level uint)
  (nitrogen-ppm uint)
  (phosphorus-ppm uint)
  (potassium-ppm uint)
  (timestamp uint))
  (let
    (
      (sensor (unwrap! (get-soil-sensor sensor-id) err-not-found))
      (field (unwrap! (get-field (get field-id sensor)) err-not-found))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (asserts! (get active sensor) err-invalid-input)
    (map-set soil-sensors
      { sensor-id: sensor-id }
      (merge sensor {
        moisture-level: moisture-level,
        temperature: temperature,
        ph-level: ph-level,
        nitrogen-ppm: nitrogen-ppm,
        phosphorus-ppm: phosphorus-ppm,
        potassium-ppm: potassium-ppm,
        last-reading: timestamp
      })
    )
    (ok true)
  )
)

(define-public (report-pest-detection
  (field-id uint)
  (detection-id uint)
  (pest-type (string-ascii 50))
  (severity uint)
  (location (string-ascii 100))
  (timestamp uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (asserts! (<= severity u10) err-invalid-input)
    (map-set pest-detections
      { field-id: field-id, detection-id: detection-id }
      {
        pest-type: pest-type,
        severity: severity,
        location: location,
        detected-at: timestamp,
        resolved: false
      }
    )
    (ok true)
  )
)

(define-public (report-disease-detection
  (field-id uint)
  (detection-id uint)
  (disease-type (string-ascii 50))
  (severity uint)
  (affected-area uint)
  (timestamp uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (asserts! (<= severity u10) err-invalid-input)
    (map-set disease-detections
      { field-id: field-id, detection-id: detection-id }
      {
        disease-type: disease-type,
        severity: severity,
        affected-area: affected-area,
        detected-at: timestamp,
        resolved: false
      }
    )
    (ok true)
  )
)

(define-public (create-field-report
  (field-id uint)
  (report-type (string-ascii 30))
  (summary (string-ascii 200))
  (recommendations (string-ascii 200))
  (timestamp uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
      (new-report-id (+ (var-get report-counter) u1))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (map-set field-reports
      { report-id: new-report-id }
      {
        field-id: field-id,
        report-type: report-type,
        summary: summary,
        recommendations: recommendations,
        created-at: timestamp,
        created-by: tx-sender
      }
    )
    (var-set report-counter new-report-id)
    (ok new-report-id)
  )
)

(define-public (deactivate-field (field-id uint))
  (let
    (
      (field (unwrap! (get-field field-id) err-not-found))
    )
    (asserts! (is-eq (get owner field) tx-sender) err-unauthorized)
    (map-set fields
      { field-id: field-id }
      (merge field { active: false })
    )
    (ok true)
  )
)


;; title: crop-health-monitoring-system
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

