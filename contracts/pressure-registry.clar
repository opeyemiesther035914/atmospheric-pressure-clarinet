;; Atmospheric Pressure Registry Contract
;; Manages atmospheric pressure data storage, retrieval, and validation

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-PRESSURE (err u101))
(define-constant ERR-INVALID-TEMPERATURE (err u102))
(define-constant ERR-INVALID-HUMIDITY (err u103))
(define-constant ERR-PRESSURE-NOT-FOUND (err u104))
(define-constant ERR-INVALID-COORDINATES (err u105))
(define-constant ERR-STATION-NOT-FOUND (err u106))

;; Pressure range constants (in pascals * 100)
(define-constant MIN-PRESSURE u8000000)  ;; 800 hPa
(define-constant MAX-PRESSURE u11000000) ;; 1100 hPa

;; Temperature range constants (in celsius * 10)
(define-constant MIN-TEMPERATURE -600) ;; -60C
(define-constant MAX-TEMPERATURE 600)  ;; 60C

;; Humidity range constants (percentage * 10)
(define-constant MAX-HUMIDITY u1000) ;; 100%

;; Coordinate range constants (degrees * 1000000)
(define-constant MIN-LATITUDE -90000000)  ;; -90 degrees
(define-constant MAX-LATITUDE 90000000)   ;; 90 degrees
(define-constant MIN-LONGITUDE -180000000) ;; -180 degrees
(define-constant MAX-LONGITUDE 180000000)  ;; 180 degrees

;; Data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var pressure-counter uint u0)
(define-data-var total-readings uint u0)

;; Data structure for pressure readings
(define-map pressure-readings
  { id: uint }
  {
    station-id: principal,
    pressure: uint,         ;; Pressure in pascals * 100
    temperature: int,       ;; Temperature in celsius * 10
    humidity: uint,         ;; Humidity percentage * 10
    timestamp: uint,        ;; Block height when recorded
    location-lat: int,      ;; Latitude * 1000000
    location-lon: int,      ;; Longitude * 1000000
    verified: bool
  }
)

;; Map station to their latest reading ID
(define-map station-latest-reading { station-id: principal } { reading-id: uint })

;; Map for pressure history by station (stores last 10 readings per station)
(define-map station-reading-history
  { station-id: principal, index: uint }
  { reading-id: uint, timestamp: uint }
)

;; Track reading count per station for history management
(define-map station-reading-count { station-id: principal } { count: uint })

;; Helper function to get minimum of two values
(define-private (min-uint (a uint) (b uint))
  (if (< a b) a b)
)

;; Helper function to validate pressure reading data
(define-private (validate-pressure-data
  (pressure uint)
  (temperature int)
  (humidity uint)
  (lat int)
  (lon int)
)
  (and
    (and (>= pressure MIN-PRESSURE) (<= pressure MAX-PRESSURE))
    (and (>= temperature MIN-TEMPERATURE) (<= temperature MAX-TEMPERATURE))
    (<= humidity MAX-HUMIDITY)
    (and (>= lat MIN-LATITUDE) (<= lat MAX-LATITUDE))
    (and (>= lon MIN-LONGITUDE) (<= lon MAX-LONGITUDE))
  )
)

;; Map to track authorized stations locally (will be synced with station-manager)
(define-map authorized-stations { station-id: principal } { authorized: bool })

;; Helper function to check if station is authorized
(define-private (is-station-authorized (station principal))
  (default-to false (get authorized (map-get? authorized-stations { station-id: station })))
)

;; Public function to authorize station (only contract owner)
(define-public (authorize-station (station-id principal))
  (let ((caller tx-sender))
    (begin
      (asserts! (is-eq caller (var-get contract-owner)) ERR-UNAUTHORIZED)
      (map-set authorized-stations { station-id: station-id } { authorized: true })
      (ok true)
    )
  )
)

;; Public function to deauthorize station (only contract owner)
(define-public (deauthorize-station (station-id principal))
  (let ((caller tx-sender))
    (begin
      (asserts! (is-eq caller (var-get contract-owner)) ERR-UNAUTHORIZED)
      (map-delete authorized-stations { station-id: station-id })
      (ok true)
    )
  )
)

;; Helper function to update station reading history
(define-private (update-station-history (station-id principal) (reading-id uint))
  (let
    (
      (current-count (default-to u0 (get count (map-get? station-reading-count { station-id: station-id }))))
      (history-index (mod current-count u10)) ;; Keep last 10 readings
    )
    (begin
      ;; Update the history entry
      (map-set station-reading-history
        { station-id: station-id, index: history-index }
        { reading-id: reading-id, timestamp: stacks-block-height }
      )
      ;; Update the count
      (map-set station-reading-count
        { station-id: station-id }
        { count: (+ current-count u1) }
      )
    )
  )
)

;; Public function to record pressure data
(define-public (record-pressure
  (pressure uint)
  (temperature int)
  (humidity uint)
  (location-lat int)
  (location-lon int)
)
  (let
    (
      (station tx-sender)
      (reading-id (+ (var-get pressure-counter) u1))
    )
    (begin
      ;; Verify station is authorized
      (asserts! (is-station-authorized station) ERR-UNAUTHORIZED)
      ;; Validate pressure data
      (asserts! (validate-pressure-data pressure temperature humidity location-lat location-lon)
        (if (or (< pressure MIN-PRESSURE) (> pressure MAX-PRESSURE))
          ERR-INVALID-PRESSURE
          (if (or (< temperature MIN-TEMPERATURE) (> temperature MAX-TEMPERATURE))
            ERR-INVALID-TEMPERATURE
            (if (> humidity MAX-HUMIDITY)
              ERR-INVALID-HUMIDITY
              ERR-INVALID-COORDINATES
            )
          )
        )
      )
      ;; Store the pressure reading
      (map-set pressure-readings
        { id: reading-id }
        {
          station-id: station,
          pressure: pressure,
          temperature: temperature,
          humidity: humidity,
          timestamp: stacks-block-height,
          location-lat: location-lat,
          location-lon: location-lon,
          verified: true
        }
      )
      ;; Update station's latest reading
      (map-set station-latest-reading
        { station-id: station }
        { reading-id: reading-id }
      )
      ;; Update station history
      (update-station-history station reading-id)
      ;; Update counters
      (var-set pressure-counter reading-id)
      (var-set total-readings (+ (var-get total-readings) u1))
      (ok reading-id)
    )
  )
)

;; Public function to get pressure data by ID
(define-read-only (get-pressure-data (reading-id uint))
  (match (map-get? pressure-readings { id: reading-id })
    reading (ok reading)
    ERR-PRESSURE-NOT-FOUND
  )
)

;; Public function to get latest pressure reading from any station
(define-read-only (get-latest-pressure)
  (let ((latest-id (var-get pressure-counter)))
    (if (> latest-id u0)
      (get-pressure-data latest-id)
      ERR-PRESSURE-NOT-FOUND
    )
  )
)

;; Public function to get latest pressure reading from specific station
(define-read-only (get-station-latest-pressure (station-id principal))
  (match (map-get? station-latest-reading { station-id: station-id })
    latest-reading (get-pressure-data (get reading-id latest-reading))
    ERR-PRESSURE-NOT-FOUND
  )
)

;; Public function to get pressure history for a station (last 10 readings)
(define-read-only (get-station-pressure-history (station-id principal))
  (let
    (
      (reading-count (default-to u0 (get count (map-get? station-reading-count { station-id: station-id }))))
      (start-index (if (>= reading-count u10) (mod reading-count u10) u0))
    )
    (if (> reading-count u0)
      (ok {
        station-id: station-id,
        total-readings: reading-count,
        history: (
          list
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u0) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u1) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u2) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u3) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u4) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u5) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u6) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u7) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u8) u10) })
            (map-get? station-reading-history { station-id: station-id, index: (mod (+ start-index u9) u10) })
        )
      })
      ERR-STATION-NOT-FOUND
    )
  )
)

;; Public function to get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-readings: (var-get total-readings),
    latest-reading-id: (var-get pressure-counter),
    contract-owner: (var-get contract-owner)
  })
)

;; Public function to verify a pressure reading
(define-public (verify-reading (reading-id uint))
  (let
    (
      (caller tx-sender)
      (owner (var-get contract-owner))
    )
    (begin
      ;; Only contract owner can verify readings
      (asserts! (is-eq caller owner) ERR-UNAUTHORIZED)
      ;; Get the reading
      (match (map-get? pressure-readings { id: reading-id })
        reading
        (begin
          ;; Update the reading to verified
          (map-set pressure-readings
            { id: reading-id }
            (merge reading { verified: true })
          )
          (ok true)
        )
        ERR-PRESSURE-NOT-FOUND
      )
    )
  )
)

;; Public function to transfer contract ownership (emergency function)
(define-public (transfer-ownership (new-owner principal))
  (let ((caller tx-sender))
    (begin
      (asserts! (is-eq caller (var-get contract-owner)) ERR-UNAUTHORIZED)
      (var-set contract-owner new-owner)
      (ok true)
    )
  )
)

;; Public function to get contract owner
(define-read-only (get-contract-owner)
  (ok (var-get contract-owner))
)


;; title: pressure-registry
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

