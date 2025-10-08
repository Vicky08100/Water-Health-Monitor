;; HydroChain: Blockchain-Based Water Quality Monitoring & Compliance System Contract
;; A decentralized platform for transparent water quality tracking through IoT sensors,
;; verified laboratories, and distributed governance ensuring environmental safety standards

;; Contract governance principals
(define-data-var owner principal tx-sender)
(define-data-var admin-list (list 10 principal) (list))

;; Core water quality data storage with composite key indexing
(define-map quality-readings
  {
    site-id: uint,
    recorded-at: uint
  }
  {
    ph-value: uint,
    oxygen-level: uint,
    turbidity: uint,
    temp-celsius: uint,
    conductivity: uint,
    tds-level: uint,
    is-verified: bool,
    verified-by: (optional principal)
  }
)

;; Authorized sensor operator registry
(define-map sensor-operators principal bool)

;; Certified laboratory facilities database
(define-map lab-facilities
  uint
  {
    name: (string-ascii 50),
    address: (string-ascii 100),
    is-active: bool
  }
)

;; Monitoring site locations with geographic data
(define-map monitoring-sites
  uint
  {
    site-name: (string-ascii 50),
    latitude: int,
    longitude: int,
    water-type: (string-ascii 20),
    is-active: bool
  }
)

;; Sequential ID generators
(define-data-var next-site-id uint u1)
(define-data-var next-lab-id uint u1)

;; Error codes for access control and validation
(define-constant ERR-UNAUTHORIZED-ACCESS u1)
(define-constant ERR-INVALID-DATA-FORMAT u2)
(define-constant ERR-RECORD-NOT-FOUND u3)
(define-constant ERR-ALREADY-VERIFIED u4)
(define-constant ERR-VALUE-OUT-OF-RANGE u5)
(define-constant ERR-INVALID-PARAMETERS u6)
(define-constant ERR-DUPLICATE-RECORD u7)
(define-constant ERR-CAPACITY-EXCEEDED u8)

;; Water quality safety thresholds based on WHO and EPA standards
(define-constant MIN-SAFE-PH u650)
(define-constant MAX-SAFE-PH u850)
(define-constant MIN-OXYGEN-LEVEL u400)
(define-constant MAX-TURBIDITY u100)
(define-constant MAX-TEMPERATURE u3500)

;; Geographic coordinate validation bounds
(define-constant MAX-LATITUDE 90000000)
(define-constant MIN-LATITUDE -90000000)
(define-constant MAX-LONGITUDE 180000000)
(define-constant MIN-LONGITUDE -180000000)

;; System capacity and measurement constraints
(define-constant MAX-TIMESTAMP u281474976710655)
(define-constant MAX-ADMIN-COUNT u10)
(define-constant MAX-PH-VALUE u1400)
(define-constant MAX-TEMP-VALUE u10000)

;; Validates non-empty text input
(define-private (is-valid-text (text (string-ascii 100)))
  (> (len text) u0)
)

;; Validates water body classification against approved types
(define-private (is-valid-water-type (water-type (string-ascii 20)))
  (or 
    (is-eq water-type "river")
    (is-eq water-type "lake")
    (is-eq water-type "ocean")
    (is-eq water-type "reservoir")
    (is-eq water-type "groundwater")
    (is-eq water-type "stream")
    (is-eq water-type "wetland")
    (is-eq water-type "estuary")
    (is-eq water-type "spring")
    (is-eq water-type "pond")
  )
)

;; Validates geographic coordinates within Earth's boundaries
(define-private (are-coordinates-valid (lat int) (lon int))
  (and 
    (>= lat MIN-LATITUDE)
    (<= lat MAX-LATITUDE)
    (>= lon MIN-LONGITUDE)
    (<= lon MAX-LONGITUDE)
  )
)

;; Checks if monitoring site exists in registry
(define-private (does-site-exist (site-id uint))
  (and 
    (> site-id u0)
    (< site-id (var-get next-site-id))
    (is-some (map-get? monitoring-sites site-id))
  )
)

;; Validates timestamp is within acceptable range
(define-private (is-valid-timestamp (timestamp uint))
  (and 
    (> timestamp u0)
    (<= timestamp MAX-TIMESTAMP)
  )
)

;; Validates all water quality parameters are within measurement ranges
(define-private (are-parameters-valid
                 (ph uint) (oxygen uint) (turbidity uint) 
                 (temp uint) (conductivity uint) (tds uint))
  (and
    (and (>= ph u0) (<= ph MAX-PH-VALUE))
    (>= oxygen u0)
    (>= turbidity u0)
    (and (>= temp u0) (<= temp MAX-TEMP-VALUE))
    (>= conductivity u0)
    (>= tds u0)
  )
)

;; Checks if user is in administrator list
(define-read-only (is-admin (user principal))
  (is-some (index-of (var-get admin-list) user))
)

;; Checks if user is contract owner
(define-read-only (is-owner (user principal))
  (is-eq user (var-get owner))
)

;; Checks if user has administrative privileges
(define-read-only (has-admin-rights (user principal))
  (or (is-owner user) (is-admin user))
)

;; Checks if user is authorized sensor operator
(define-read-only (is-sensor-operator (operator principal))
  (default-to false (map-get? sensor-operators operator))
)

;; Initializes platform (reserved for future upgrades)
(define-public (initialize-platform)
  (begin
    (asserts! (is-owner tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (ok true)
  )
)

;; Grants administrative privileges to new user
(define-public (grant-admin-role (new-admin principal))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (is-none (index-of (var-get admin-list) new-admin)) 
              (err ERR-DUPLICATE-RECORD))
    
    (let ((current-admins (var-get admin-list)))
      (asserts! (< (len current-admins) MAX-ADMIN-COUNT) 
                (err ERR-CAPACITY-EXCEEDED))
      
      (let ((updated-admins 
              (unwrap! (as-max-len? (concat current-admins (list new-admin)) u10) 
                      (err ERR-CAPACITY-EXCEEDED))))
        (var-set admin-list updated-admins)
        (ok true)
      )
    )
  )
)

;; Revokes administrative privileges from user
(define-public (revoke-admin-role (admin-to-remove principal))
  (begin
    (asserts! (is-owner tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (is-some (index-of (var-get admin-list) admin-to-remove)) 
              (err ERR-RECORD-NOT-FOUND))
    
    (let ((current-admins (var-get admin-list))
          (admin-position (unwrap! (index-of current-admins admin-to-remove)
                                       (err ERR-RECORD-NOT-FOUND))))
      (if (is-eq admin-position u0)
        (if (is-eq (len current-admins) u1)
          (var-set admin-list (list))
          (var-set admin-list 
                   (unwrap! (slice? current-admins u1 (len current-admins))
                           (err ERR-RECORD-NOT-FOUND))))
        (let ((before-target (unwrap! (slice? current-admins u0 admin-position) 
                                                    (err ERR-RECORD-NOT-FOUND)))
              (after-target (if (< (+ admin-position u1) (len current-admins))
                                             (unwrap! (slice? current-admins (+ admin-position u1) (len current-admins))
                                                     (err ERR-RECORD-NOT-FOUND))
                                             (list))))
          (var-set admin-list 
                   (unwrap! (as-max-len? (concat before-target after-target) u10)
                           (err ERR-CAPACITY-EXCEEDED)))
        )
      )
      (ok true)
    )
  )
)

;; Authorizes new sensor data provider
(define-public (authorize-sensor-operator (operator principal))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (not (is-sensor-operator operator)) (err ERR-DUPLICATE-RECORD))
    
    (map-set sensor-operators operator true)
    (ok true)
  )
)

;; Revokes sensor operator authorization
(define-public (revoke-sensor-operator (operator principal))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (is-sensor-operator operator) (err ERR-RECORD-NOT-FOUND))
    
    (map-set sensor-operators operator false)
    (ok true)
  )
)

;; Registers new certified laboratory facility
(define-public (register-lab-facility 
                (lab-name (string-ascii 50)) 
                (lab-address (string-ascii 100)))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (is-valid-text lab-name) (err ERR-INVALID-PARAMETERS))
    (asserts! (is-valid-text lab-address) (err ERR-INVALID-PARAMETERS))
    
    (let ((new-lab-id (var-get next-lab-id)))
      (map-set lab-facilities 
               new-lab-id 
               {
                 name: lab-name,
                 address: lab-address,
                 is-active: true
               })
      (var-set next-lab-id (+ new-lab-id u1))
      (ok new-lab-id)
    )
  )
)

;; Deactivates laboratory facility certification
(define-public (deactivate-lab-facility (lab-id uint))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    
    (let ((lab-record (map-get? lab-facilities lab-id)))
      (asserts! (is-some lab-record) (err ERR-RECORD-NOT-FOUND))
      
      (map-set lab-facilities 
               lab-id 
               (merge (unwrap! lab-record (err ERR-RECORD-NOT-FOUND))
                      { is-active: false }))
      (ok true)
    )
  )
)

;; Creates new water monitoring site location
(define-public (create-monitoring-site 
                (site-name (string-ascii 50)) 
                (lat int) 
                (lon int) 
                (water-type (string-ascii 20)))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (is-valid-text site-name) (err ERR-INVALID-PARAMETERS))
    (asserts! (are-coordinates-valid lat lon) (err ERR-VALUE-OUT-OF-RANGE))
    (asserts! (is-valid-water-type water-type) (err ERR-INVALID-PARAMETERS))
    
    (let ((new-site-id (var-get next-site-id)))
      (map-set monitoring-sites 
               new-site-id 
               {
                 site-name: site-name,
                 latitude: lat,
                 longitude: lon,
                 water-type: water-type,
                 is-active: true
               })
      (var-set next-site-id (+ new-site-id u1))
      (ok new-site-id)
    )
  )
)

;; Deactivates monitoring site location
(define-public (deactivate-monitoring-site (site-id uint))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    
    (let ((site-record (map-get? monitoring-sites site-id)))
      (asserts! (is-some site-record) (err ERR-RECORD-NOT-FOUND))
      
      (map-set monitoring-sites 
               site-id 
               (merge (unwrap! site-record (err ERR-RECORD-NOT-FOUND))
                      { is-active: false }))
      (ok true)
    )
  )
)

;; Submits new water quality measurement from sensor
(define-public (submit-quality-reading
                (site-id uint)
                (timestamp uint)
                (ph uint)
                (oxygen uint)
                (turbidity uint)
                (temp uint)
                (conductivity uint)
                (tds uint))
  (begin
    (asserts! (is-sensor-operator tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (does-site-exist site-id) (err ERR-RECORD-NOT-FOUND))
    (asserts! (is-valid-timestamp timestamp) (err ERR-INVALID-DATA-FORMAT))
    (asserts! (are-parameters-valid ph oxygen turbidity temp conductivity tds) 
              (err ERR-INVALID-DATA-FORMAT))
    
    (let ((reading-key { site-id: site-id, recorded-at: timestamp }))
      (asserts! (is-none (map-get? quality-readings reading-key))
                (err ERR-DUPLICATE-RECORD))
      
      (map-set quality-readings
               reading-key
               {
                 ph-value: ph,
                 oxygen-level: oxygen,
                 turbidity: turbidity,
                 temp-celsius: temp,
                 conductivity: conductivity,
                 tds-level: tds,
                 is-verified: false,
                 verified-by: none
               })
      (ok true)
    )
  )
)

;; Verifies submitted water quality measurement
(define-public (verify-reading (site-id uint) (timestamp uint))
  (begin
    (asserts! (has-admin-rights tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (does-site-exist site-id) (err ERR-RECORD-NOT-FOUND))
    (asserts! (is-valid-timestamp timestamp) (err ERR-INVALID-DATA-FORMAT))
    
    (let ((reading-key { site-id: site-id, recorded-at: timestamp }))
      (let ((existing-reading (map-get? quality-readings reading-key)))
        (asserts! (is-some existing-reading) (err ERR-RECORD-NOT-FOUND))
        
        (let ((reading-data (unwrap! existing-reading (err ERR-RECORD-NOT-FOUND))))
          (asserts! (not (get is-verified reading-data)) (err ERR-ALREADY-VERIFIED))
          
          (map-set quality-readings
                   reading-key
                   (merge reading-data
                          {
                            is-verified: true,
                            verified-by: (some tx-sender)
                          }))
          (ok true)
        )
      )
    )
  )
)

;; Revokes verification status from measurement
(define-public (unverify-reading (site-id uint) (timestamp uint))
  (begin
    (asserts! (is-owner tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (does-site-exist site-id) (err ERR-RECORD-NOT-FOUND))
    (asserts! (is-valid-timestamp timestamp) (err ERR-INVALID-DATA-FORMAT))
    
    (let ((reading-key { site-id: site-id, recorded-at: timestamp }))
      (let ((existing-reading (map-get? quality-readings reading-key)))
        (asserts! (is-some existing-reading) (err ERR-RECORD-NOT-FOUND))
        
        (let ((reading-data (unwrap! existing-reading (err ERR-RECORD-NOT-FOUND))))
          (asserts! (get is-verified reading-data) (err ERR-RECORD-NOT-FOUND))
          
          (map-set quality-readings
                   reading-key
                   (merge reading-data
                          {
                            is-verified: false,
                            verified-by: none
                          }))
          (ok true)
        )
      )
    )
  )
)

;; Retrieves water quality measurement data
(define-read-only (get-quality-reading (site-id uint) (timestamp uint))
  (map-get? quality-readings { site-id: site-id, recorded-at: timestamp })
)

;; Retrieves monitoring site details
(define-read-only (get-site-details (site-id uint))
  (map-get? monitoring-sites site-id)
)

;; Retrieves laboratory facility details
(define-read-only (get-lab-details (lab-id uint))
  (map-get? lab-facilities lab-id)
)

;; Retrieves list of platform administrators
(define-read-only (get-admin-list)
  (var-get admin-list)
)

;; Retrieves contract owner address
(define-read-only (get-owner)
  (var-get owner)
)

;; Evaluates if water quality meets safety standards
(define-read-only (is-water-safe (site-id uint) (timestamp uint))
  (let ((reading-data (get-quality-reading site-id timestamp)))
    (if (is-some reading-data)
      (let ((quality-params (unwrap-panic reading-data)))
        (and 
          (get is-verified quality-params)
          (>= (get ph-value quality-params) MIN-SAFE-PH)
          (<= (get ph-value quality-params) MAX-SAFE-PH)
          (>= (get oxygen-level quality-params) MIN-OXYGEN-LEVEL)
          (<= (get turbidity quality-params) MAX-TURBIDITY)
          (<= (get temp-celsius quality-params) MAX-TEMPERATURE)
        )
      )
      false
    )
  )
)

;; Generates comprehensive safety compliance report
(define-read-only (get-compliance-report (site-id uint) (timestamp uint))
  (let ((reading-data (get-quality-reading site-id timestamp)))
    (if (is-some reading-data)
      (let ((quality-params (unwrap-panic reading-data)))
        (ok {
          ph-compliant: (and (>= (get ph-value quality-params) MIN-SAFE-PH) 
                                               (<= (get ph-value quality-params) MAX-SAFE-PH)),
          oxygen-compliant: (>= (get oxygen-level quality-params) MIN-OXYGEN-LEVEL),
          turbidity-compliant: (<= (get turbidity quality-params) MAX-TURBIDITY),
          temp-compliant: (<= (get temp-celsius quality-params) MAX-TEMPERATURE),
          is-verified: (get is-verified quality-params),
          overall-safe: (is-water-safe site-id timestamp)
        })
      )
      (err ERR-RECORD-NOT-FOUND)
    )
  )
)

;; Retrieves platform operational statistics
(define-read-only (get-platform-stats)
  (ok {
    total-sites: (- (var-get next-site-id) u1),
    total-labs: (- (var-get next-lab-id) u1),
    admin-count: (len (var-get admin-list)),
    owner: (var-get owner)
  })
)

;; Transfers contract ownership to new principal
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-owner tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (not (is-eq new-owner (var-get owner))) (err ERR-INVALID-PARAMETERS))
    
    (var-set owner new-owner)
    (ok true)
  )
)

;; Transfers ownership to first administrator
(define-public (transfer-to-admin)
  (begin
    (asserts! (is-owner tx-sender) (err ERR-UNAUTHORIZED-ACCESS))
    (asserts! (> (len (var-get admin-list)) u0) (err ERR-INVALID-PARAMETERS))
    
    (var-set owner (unwrap! (element-at (var-get admin-list) u0) 
                                           (err ERR-RECORD-NOT-FOUND)))
    (ok true)
  )
)