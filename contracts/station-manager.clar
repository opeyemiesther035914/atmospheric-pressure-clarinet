;; Weather Station Manager Contract
;; Handles weather station registration, authorization, and management

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-STATION-EXISTS (err u201))
(define-constant ERR-STATION-NOT-FOUND (err u202))
(define-constant ERR-INVALID-NAME (err u203))
(define-constant ERR-INVALID-LOCATION (err u204))
(define-constant ERR-ALREADY-AUTHORIZED (err u205))
(define-constant ERR-NOT-AUTHORIZED (err u206))

;; Constants
(define-constant MAX-NAME-LENGTH u50)
(define-constant MAX-LOCATION-LENGTH u100)
(define-constant MAX-STATIONS u1000)

;; Data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var total-stations uint u0)
(define-data-var authorized-stations-count uint u0)

;; Data structure for weather stations
(define-map weather-stations
  { id: principal }
  {
    name: (string-ascii 50),
    location: (string-ascii 100),
    authorized: bool,
    registered-at: uint,      ;; Block height when registered
    authorized-at: uint,      ;; Block height when authorized
    total-readings: uint,     ;; Total pressure readings submitted
    last-reading-at: uint,    ;; Last time a reading was submitted
    reputation-score: uint    ;; Reputation based on data quality
  }
)

;; Map to track authorized stations for quick lookup
(define-map authorized-stations { station-id: principal } { authorized: bool })

;; Map to track station names (prevent duplicates)
(define-map station-names { name: (string-ascii 50) } { station-id: principal })

;; List to track all registered stations
(define-data-var station-list (list 1000 principal) (list))

;; Helper function to validate station name
(define-private (is-valid-name (name (string-ascii 50)))
  (and
    (> (len name) u0)
    (<= (len name) MAX-NAME-LENGTH)
  )
)

;; Helper function to validate station location
(define-private (is-valid-location (location (string-ascii 100)))
  (and
    (> (len location) u0)
    (<= (len location) MAX-LOCATION-LENGTH)
  )
)

;; Helper function to check if station name is unique
(define-private (is-name-unique (name (string-ascii 50)))
  (is-none (map-get? station-names { name: name }))
)

;; Public function to register a new weather station
(define-public (register-station
  (name (string-ascii 50))
  (location (string-ascii 100))
)
  (let
    (
      (station-id tx-sender)
      (current-block stacks-block-height)
    )
    (begin
      ;; Check if station already exists
      (asserts! (is-none (map-get? weather-stations { id: station-id })) ERR-STATION-EXISTS)
      ;; Validate name
      (asserts! (is-valid-name name) ERR-INVALID-NAME)
      ;; Validate location
      (asserts! (is-valid-location location) ERR-INVALID-LOCATION)
      ;; Check if name is unique
      (asserts! (is-name-unique name) ERR-STATION-EXISTS)
      ;; Check maximum stations limit
      (asserts! (< (var-get total-stations) MAX-STATIONS) ERR-UNAUTHORIZED)
      ;; Register the station
      (map-set weather-stations
        { id: station-id }
        {
          name: name,
          location: location,
          authorized: false,
          registered-at: current-block,
          authorized-at: u0,
          total-readings: u0,
          last-reading-at: u0,
          reputation-score: u100  ;; Start with base reputation
        }
      )
      ;; Reserve the station name
      (map-set station-names { name: name } { station-id: station-id })
      ;; Add to station list
      (var-set station-list
        (unwrap-panic (as-max-len? (append (var-get station-list) station-id) u1000))
      )
      ;; Update total stations count
      (var-set total-stations (+ (var-get total-stations) u1))
      (ok station-id)
    )
  )
)

;; Public function to authorize a weather station (only contract owner)
(define-public (authorize-station (station-id principal))
  (let
    (
      (caller tx-sender)
      (owner (var-get contract-owner))
      (current-block stacks-block-height)
    )
    (begin
      ;; Only contract owner can authorize stations
      (asserts! (is-eq caller owner) ERR-UNAUTHORIZED)
      ;; Check if station exists
      (match (map-get? weather-stations { id: station-id })
        station
        (begin
          ;; Check if already authorized
          (asserts! (not (get authorized station)) ERR-ALREADY-AUTHORIZED)
          ;; Authorize the station
          (map-set weather-stations
            { id: station-id }
            (merge station { authorized: true, authorized-at: current-block })
          )
          ;; Add to authorized stations map
          (map-set authorized-stations
            { station-id: station-id }
            { authorized: true }
          )
          ;; Update authorized stations count
          (var-set authorized-stations-count (+ (var-get authorized-stations-count) u1))
          (ok true)
        )
        ERR-STATION-NOT-FOUND
      )
    )
  )
)

;; Public function to deauthorize a weather station (only contract owner)
(define-public (deauthorize-station (station-id principal))
  (let
    (
      (caller tx-sender)
      (owner (var-get contract-owner))
    )
    (begin
      ;; Only contract owner can deauthorize stations
      (asserts! (is-eq caller owner) ERR-UNAUTHORIZED)
      ;; Check if station exists and is authorized
      (match (map-get? weather-stations { id: station-id })
        station
        (begin
          ;; Check if station is authorized
          (asserts! (get authorized station) ERR-NOT-AUTHORIZED)
          ;; Deauthorize the station
          (map-set weather-stations
            { id: station-id }
            (merge station { authorized: false, authorized-at: u0 })
          )
          ;; Remove from authorized stations map
          (map-delete authorized-stations { station-id: station-id })
          ;; Update authorized stations count
          (var-set authorized-stations-count (- (var-get authorized-stations-count) u1))
          (ok true)
        )
        ERR-STATION-NOT-FOUND
      )
    )
  )
)

;; Public function to check if a station is authorized
(define-read-only (is-authorized (station-id principal))
  (ok
    (match (map-get? authorized-stations { station-id: station-id })
      auth-info (get authorized auth-info)
      false
    )
  )
)

;; Public function to get station information
(define-read-only (get-station-info (station-id principal))
  (match (map-get? weather-stations { id: station-id })
    station (ok station)
    ERR-STATION-NOT-FOUND
  )
)

;; Public function to get all registered stations
(define-read-only (get-all-stations)
  (ok {
    stations: (var-get station-list),
    total-count: (var-get total-stations),
    authorized-count: (var-get authorized-stations-count)
  })
)

;; Public function to get authorized stations only
(define-read-only (get-authorized-stations)
  (let
    (
      (all-stations (var-get station-list))
      (filtered-stations (filter is-station-authorized-helper all-stations))
    )
    (ok {
      stations: filtered-stations,
      count: (len filtered-stations)
    })
  )
)

;; Helper function for filtering authorized stations
(define-private (is-station-authorized-helper (station-id principal))
  (default-to false (get authorized (map-get? authorized-stations { station-id: station-id })))
)

;; Public function to increment station's total readings (called by pressure registry)
(define-public (increment-station-readings (station-id principal))
  (match (map-get? weather-stations { id: station-id })
    station
    (let
      (
        (current-block stacks-block-height)
        (new-total (+ (get total-readings station) u1))
        (new-reputation (calculate-reputation-score
          (get reputation-score station)
          new-total
          current-block
          (get last-reading-at station)
        ))
      )
      (begin
        ;; Update station info
        (map-set weather-stations
          { id: station-id }
          (merge station {
            total-readings: new-total,
            last-reading-at: current-block,
            reputation-score: new-reputation
          })
        )
        (ok new-total)
      )
    )
    ERR-STATION-NOT-FOUND
  )
)

;; Helper function to get minimum of two values
(define-private (min-uint (a uint) (b uint))
  (if (< a b) a b)
)

;; Helper function to calculate reputation score
(define-private (calculate-reputation-score
  (current-score uint)
  (total-readings uint)
  (current-block uint)
  (last-reading-block uint)
)
  (let
    (
      ;; Bonus for consistent readings (max +50)
      (consistency-bonus (if (and (> last-reading-block u0) (< (- current-block last-reading-block) u144))
        (min-uint u50 (/ total-readings u10))
        u0
      ))
      ;; Bonus for volume of readings (max +100)
      (volume-bonus (min-uint u100 (/ total-readings u5)))
      ;; Calculate new score (max 1000)
      (new-score (min-uint u1000 (+ current-score consistency-bonus volume-bonus)))
    )
    new-score
  )
)

;; Public function to get station statistics
(define-read-only (get-station-stats (station-id principal))
  (match (map-get? weather-stations { id: station-id })
    station
    (ok {
      station-id: station-id,
      name: (get name station),
      location: (get location station),
      authorized: (get authorized station),
      total-readings: (get total-readings station),
      reputation-score: (get reputation-score station),
      days-since-last-reading: (if (> (get last-reading-at station) u0)
        (/ (- stacks-block-height (get last-reading-at station)) u144)
        u0
      ),
      days-since-registration: (/ (- stacks-block-height (get registered-at station)) u144)
    })
    ERR-STATION-NOT-FOUND
  )
)

;; Public function to update station information (station owner only)
(define-public (update-station-info
  (new-name (string-ascii 50))
  (new-location (string-ascii 100))
)
  (let
    (
      (station-id tx-sender)
    )
    (match (map-get? weather-stations { id: station-id })
      station
      (begin
        ;; Validate new name
        (asserts! (is-valid-name new-name) ERR-INVALID-NAME)
        ;; Validate new location
        (asserts! (is-valid-location new-location) ERR-INVALID-LOCATION)
        ;; Check if new name is unique (or same as current)
        (asserts! (or (is-eq new-name (get name station)) (is-name-unique new-name)) ERR-STATION-EXISTS)
        ;; Update name mapping if name changed
        (if (not (is-eq new-name (get name station)))
          (begin
            ;; Remove old name mapping
            (map-delete station-names { name: (get name station) })
            ;; Add new name mapping
            (map-set station-names { name: new-name } { station-id: station-id })
          )
          true
        )
        ;; Update station info
        (map-set weather-stations
          { id: station-id }
          (merge station { name: new-name, location: new-location })
        )
        (ok true)
      )
      ERR-STATION-NOT-FOUND
    )
  )
)

;; Public function to get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-stations: (var-get total-stations),
    authorized-stations: (var-get authorized-stations-count),
    pending-authorization: (- (var-get total-stations) (var-get authorized-stations-count)),
    contract-owner: (var-get contract-owner)
  })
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


;; title: station-manager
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

