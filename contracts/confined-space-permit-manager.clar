;; Industrial Confined Space Entry Permit Manager
;; A comprehensive workplace safety platform for managing confined space permits,
;; atmospheric testing, rescue coordination, and entry authorization

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-atmosphere (err u103))
(define-constant err-rescue-not-ready (err u104))
(define-constant err-permit-expired (err u105))
(define-constant err-already-entered (err u106))
(define-constant err-not-entered (err u107))
(define-constant err-invalid-permit (err u108))
(define-constant err-space-occupied (err u109))

;; Atmospheric limits (multiplied by 10 for precision)
(define-constant min-oxygen-level u195)
(define-constant max-oxygen-level u235)
(define-constant max-flammable-level u100)

;; Data Variables
(define-data-var space-counter uint u0)
(define-data-var permit-counter uint u0)
(define-data-var entry-counter uint u0)
(define-data-var test-counter uint u0)
(define-data-var permit-validity-hours uint u8)

;; Data Maps

;; Confined Space Definitions
(define-map confined-spaces
  { space-id: uint }
  {
    space-name: (string-ascii 100),
    location: (string-ascii 100),
    space-type: (string-ascii 50),
    permit-required: bool,
    max-occupants: uint,
    hazard-classification: (string-ascii 100),
    ventilation-required: bool,
    created-by: principal,
    created-at: uint,
    is-active: bool
  }
)

;; Entry Permits
(define-map entry-permits
  { permit-id: uint }
  {
    space-id: uint,
    permit-type: (string-ascii 50),
    entry-purpose: (string-ascii 200),
    authorized-workers: (list 10 principal),
    entry-supervisor: principal,
    attendant: principal,
    valid-from: uint,
    valid-until: uint,
    atmospheric-test-required: bool,
    rescue-team-verified: bool,
    permit-status: (string-ascii 20),
    issued-by: principal,
    issued-at: uint,
    closed-at: (optional uint)
  }
)

;; Atmospheric Test Results
(define-map atmospheric-tests
  { test-id: uint }
  {
    permit-id: uint,
    space-id: uint,
    oxygen-level: uint,
    flammable-gas-level: uint,
    toxic-gas-level: uint,
    carbon-monoxide: uint,
    hydrogen-sulfide: uint,
    test-passed: bool,
    tested-by: principal,
    tested-at: uint,
    equipment-calibrated: bool
  }
)

;; Rescue Team Readiness
(define-map rescue-teams
  { permit-id: uint }
  {
    team-name: (string-ascii 100),
    team-members: (list 10 principal),
    response-time: uint,
    equipment-status: (string-ascii 20),
    training-current: bool,
    communication-verified: bool,
    medical-support: bool,
    verified-by: principal,
    verified-at: uint
  }
)

;; Worker Entries
(define-map worker-entries
  { entry-id: uint }
  {
    permit-id: uint,
    space-id: uint,
    worker: principal,
    entry-time: uint,
    exit-time: (optional uint),
    entry-status: (string-ascii 20),
    equipment-verified: bool,
    communication-verified: bool,
    authorized-by: principal
  }
)

;; Safety Personnel Authorization
(define-map safety-personnel
  { personnel: principal }
  {
    name: (string-ascii 100),
    role: (string-ascii 50),
    certifications: (string-ascii 200),
    facility-id: (string-ascii 50),
    authorized-by: principal,
    authorized-at: uint,
    is-active: bool
  }
)

;; Active Occupancy Tracking
(define-map space-occupancy
  { space-id: uint }
  {
    current-occupants: uint,
    active-permit-id: (optional uint),
    last-entry: uint,
    last-exit: uint
  }
)

;; Read-only functions

(define-read-only (get-confined-space (space-id uint))
  (ok (map-get? confined-spaces { space-id: space-id }))
)

(define-read-only (get-entry-permit (permit-id uint))
  (ok (map-get? entry-permits { permit-id: permit-id }))
)

(define-read-only (get-atmospheric-test (test-id uint))
  (ok (map-get? atmospheric-tests { test-id: test-id }))
)

(define-read-only (get-rescue-team (permit-id uint))
  (ok (map-get? rescue-teams { permit-id: permit-id }))
)

(define-read-only (get-worker-entry (entry-id uint))
  (ok (map-get? worker-entries { entry-id: entry-id }))
)

(define-read-only (get-space-occupancy (space-id uint))
  (ok (map-get? space-occupancy { space-id: space-id }))
)

(define-read-only (get-personnel-authorization (personnel principal))
  (ok (map-get? safety-personnel { personnel: personnel }))
)

(define-read-only (is-authorized-personnel (personnel principal))
  (match (map-get? safety-personnel { personnel: personnel })
    auth-data (ok (get is-active auth-data))
    (ok false)
  )
)

(define-read-only (check-atmospheric-safety (oxygen uint) (flammable uint))
  (ok (and 
    (>= oxygen min-oxygen-level)
    (<= oxygen max-oxygen-level)
    (<= flammable max-flammable-level)
  ))
)

(define-read-only (get-space-counter)
  (ok (var-get space-counter))
)

(define-read-only (get-permit-counter)
  (ok (var-get permit-counter))
)

(define-read-only (get-entry-counter)
  (ok (var-get entry-counter))
)

;; Public functions

;; Register confined space
(define-public (register-confined-space
    (space-name (string-ascii 100))
    (location (string-ascii 100))
    (space-type (string-ascii 50))
    (permit-required bool)
    (max-occupants uint)
    (hazard-classification (string-ascii 100))
    (ventilation-required bool))
  (let
    (
      (new-space-id (+ (var-get space-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (map-set confined-spaces
      { space-id: new-space-id }
      {
        space-name: space-name,
        location: location,
        space-type: space-type,
        permit-required: permit-required,
        max-occupants: max-occupants,
        hazard-classification: hazard-classification,
        ventilation-required: ventilation-required,
        created-by: tx-sender,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    (map-set space-occupancy
      { space-id: new-space-id }
      {
        current-occupants: u0,
        active-permit-id: none,
        last-entry: u0,
        last-exit: u0
      }
    )
    (var-set space-counter new-space-id)
    (ok new-space-id)
  )
)

;; Issue entry permit
(define-public (issue-entry-permit
    (space-id uint)
    (permit-type (string-ascii 50))
    (entry-purpose (string-ascii 200))
    (authorized-workers (list 10 principal))
    (entry-supervisor principal)
    (attendant principal)
    (atmospheric-test-required bool)
    (rescue-team-verified bool))
  (let
    (
      (new-permit-id (+ (var-get permit-counter) u1))
      (space-data (unwrap! (map-get? confined-spaces { space-id: space-id }) err-not-found))
      (validity-blocks (* (var-get permit-validity-hours) u6))
    )
    (asserts! (get is-active space-data) err-invalid-permit)
    (map-set entry-permits
      { permit-id: new-permit-id }
      {
        space-id: space-id,
        permit-type: permit-type,
        entry-purpose: entry-purpose,
        authorized-workers: authorized-workers,
        entry-supervisor: entry-supervisor,
        attendant: attendant,
        valid-from: stacks-block-height,
        valid-until: (+ stacks-block-height validity-blocks),
        atmospheric-test-required: atmospheric-test-required,
        rescue-team-verified: rescue-team-verified,
        permit-status: "active",
        issued-by: tx-sender,
        issued-at: stacks-block-height,
        closed-at: none
      }
    )
    (var-set permit-counter new-permit-id)
    (ok new-permit-id)
  )
)

;; Record atmospheric test
(define-public (record-atmospheric-test
    (permit-id uint)
    (space-id uint)
    (oxygen-level uint)
    (flammable-gas-level uint)
    (toxic-gas-level uint)
    (carbon-monoxide uint)
    (hydrogen-sulfide uint)
    (equipment-calibrated bool))
  (let
    (
      (new-test-id (+ (var-get test-counter) u1))
      (permit-data (unwrap! (map-get? entry-permits { permit-id: permit-id }) err-not-found))
      (test-passed (and
        (>= oxygen-level min-oxygen-level)
        (<= oxygen-level max-oxygen-level)
        (<= flammable-gas-level max-flammable-level)
      ))
    )
    (asserts! (is-eq (get space-id permit-data) space-id) err-invalid-permit)
    (map-set atmospheric-tests
      { test-id: new-test-id }
      {
        permit-id: permit-id,
        space-id: space-id,
        oxygen-level: oxygen-level,
        flammable-gas-level: flammable-gas-level,
        toxic-gas-level: toxic-gas-level,
        carbon-monoxide: carbon-monoxide,
        hydrogen-sulfide: hydrogen-sulfide,
        test-passed: test-passed,
        tested-by: tx-sender,
        tested-at: stacks-block-height,
        equipment-calibrated: equipment-calibrated
      }
    )
    (var-set test-counter new-test-id)
    (ok new-test-id)
  )
)

;; Verify rescue team readiness
(define-public (verify-rescue-team
    (permit-id uint)
    (team-name (string-ascii 100))
    (team-members (list 10 principal))
    (response-time uint)
    (equipment-status (string-ascii 20))
    (training-current bool)
    (communication-verified bool)
    (medical-support bool))
  (let
    (
      (permit-data (unwrap! (map-get? entry-permits { permit-id: permit-id }) err-not-found))
    )
    (map-set rescue-teams
      { permit-id: permit-id }
      {
        team-name: team-name,
        team-members: team-members,
        response-time: response-time,
        equipment-status: equipment-status,
        training-current: training-current,
        communication-verified: communication-verified,
        medical-support: medical-support,
        verified-by: tx-sender,
        verified-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Authorize worker entry
(define-public (authorize-worker-entry
    (permit-id uint)
    (space-id uint)
    (worker principal)
    (equipment-verified bool)
    (communication-verified bool))
  (let
    (
      (new-entry-id (+ (var-get entry-counter) u1))
      (permit-data (unwrap! (map-get? entry-permits { permit-id: permit-id }) err-not-found))
      (space-data (unwrap! (map-get? confined-spaces { space-id: space-id }) err-not-found))
      (occupancy-data (unwrap! (map-get? space-occupancy { space-id: space-id }) err-not-found))
    )
    (asserts! (is-eq (get space-id permit-data) space-id) err-invalid-permit)
    (asserts! (is-eq (get permit-status permit-data) "active") err-invalid-permit)
    (asserts! (<= stacks-block-height (get valid-until permit-data)) err-permit-expired)
    (asserts! (< (get current-occupants occupancy-data) (get max-occupants space-data)) err-space-occupied)
    
    (map-set worker-entries
      { entry-id: new-entry-id }
      {
        permit-id: permit-id,
        space-id: space-id,
        worker: worker,
        entry-time: stacks-block-height,
        exit-time: none,
        entry-status: "inside",
        equipment-verified: equipment-verified,
        communication-verified: communication-verified,
        authorized-by: tx-sender
      }
    )
    (map-set space-occupancy
      { space-id: space-id }
      (merge occupancy-data {
        current-occupants: (+ (get current-occupants occupancy-data) u1),
        active-permit-id: (some permit-id),
        last-entry: stacks-block-height
      })
    )
    (var-set entry-counter new-entry-id)
    (ok new-entry-id)
  )
)

;; Record worker exit
(define-public (record-worker-exit
    (entry-id uint)
    (space-id uint))
  (let
    (
      (entry-data (unwrap! (map-get? worker-entries { entry-id: entry-id }) err-not-found))
      (occupancy-data (unwrap! (map-get? space-occupancy { space-id: space-id }) err-not-found))
    )
    (asserts! (is-eq (get space-id entry-data) space-id) err-invalid-permit)
    (asserts! (is-eq (get entry-status entry-data) "inside") err-not-entered)
    
    (map-set worker-entries
      { entry-id: entry-id }
      (merge entry-data {
        exit-time: (some stacks-block-height),
        entry-status: "exited"
      })
    )
    (map-set space-occupancy
      { space-id: space-id }
      (merge occupancy-data {
        current-occupants: (- (get current-occupants occupancy-data) u1),
        last-exit: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Close entry permit
(define-public (close-entry-permit (permit-id uint))
  (let
    (
      (permit-data (unwrap! (map-get? entry-permits { permit-id: permit-id }) err-not-found))
    )
    (asserts! (is-eq (get permit-status permit-data) "active") err-invalid-permit)
    (map-set entry-permits
      { permit-id: permit-id }
      (merge permit-data {
        permit-status: "closed",
        closed-at: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Authorize safety personnel
(define-public (authorize-safety-personnel
    (personnel principal)
    (name (string-ascii 100))
    (role (string-ascii 50))
    (certifications (string-ascii 200))
    (facility-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set safety-personnel
      { personnel: personnel }
      {
        name: name,
        role: role,
        certifications: certifications,
        facility-id: facility-id,
        authorized-by: tx-sender,
        authorized-at: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Deactivate personnel
(define-public (deactivate-personnel (personnel principal))
  (let
    (
      (auth-data (unwrap! (map-get? safety-personnel { personnel: personnel }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set safety-personnel
      { personnel: personnel }
      (merge auth-data { is-active: false })
    )
    (ok true)
  )
)

;; Update permit validity period
(define-public (set-permit-validity-hours (hours uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set permit-validity-hours hours)
    (ok true)
  )
)

