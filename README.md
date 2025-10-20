# Shipping and Delivery Tracking Smart Contract

A comprehensive Clarity smart contract for managing end-to-end shipping and delivery operations on the Stacks blockchain with multi-party verification and carrier reputation management.

## Overview

This smart contract enables transparent, verifiable shipping operations by coordinating between senders, recipients, and authorized carriers. It tracks shipments through their entire lifecycle, maintains location history, and builds carrier reputation through a rating system.

## Key Features

### 🚚 Shipment Management
- **Create Shipments**: Senders initiate shipments with complete details (origin, destination, weight, value)
- **Status Tracking**: 6-stage lifecycle tracking (Created → Picked Up → In Transit → Out for Delivery → Delivered → Failed)
- **Location History**: Up to 20 checkpoint locations with timestamps and notes
- **Insurance Support**: Optional insurance flag for high-value shipments

### 👥 Multi-Party System
- **Senders**: Create shipments and report issues
- **Recipients**: Confirm delivery, provide signatures, rate carriers, and report issues
- **Carriers**: Update shipment status, track locations, and report issues
- **Contract Owner**: Authorize and revoke carriers

### ⭐ Carrier Reputation
- **Rating System**: Recipients rate carriers on a 1-5 scale
- **Automatic Averaging**: System calculates average ratings and total deliveries
- **Transparent Performance**: Public carrier ratings build trust

### 🔐 Security Features
- Role-based access control
- Input validation on all user-provided data
- Status transition validation (prevents invalid state changes)
- Completed shipment protection
- Carrier authorization requirements

## Contract Architecture

### Data Structures

**Shipments Map**
```clarity
{
  sender: principal,
  recipient: principal,
  carrier: principal,
  origin: string,
  destination: string,
  status: uint,
  created-at: uint,
  updated-at: uint,
  delivered-at: optional uint,
  tracking-number: string,
  weight: uint,
  declared-value: uint,
  is-insured: bool
}
```

**Location Tracking**
- List of up to 20 location checkpoints per shipment
- Each checkpoint includes location, timestamp, and notes

**Carrier Ratings**
- Tracks total deliveries, cumulative ratings, and rating count per carrier

## Function Reference

### Administrative Functions

#### `authorize-carrier`
```clarity
(authorize-carrier (carrier principal))
```
Authorizes a carrier to create and manage shipments. Only callable by contract owner.

#### `revoke-carrier`
```clarity
(revoke-carrier (carrier principal))
```
Revokes carrier authorization. Only callable by contract owner.

### Shipment Functions

#### `create-shipment`
```clarity
(create-shipment 
  (recipient principal)
  (carrier principal)
  (origin (string-ascii 100))
  (destination (string-ascii 100))
  (tracking-number (string-ascii 50))
  (weight uint)
  (declared-value uint)
  (is-insured bool))
```
Creates a new shipment. Returns shipment ID.

**Validations**:
- Carrier must be authorized
- Weight: 1 to 1,000,000,000 units
- Declared value: max 1,000,000,000,000 units
- Recipient cannot be sender

#### `update-shipment-status`
```clarity
(update-shipment-status 
  (shipment-id uint)
  (new-status uint)
  (location (string-ascii 100))
  (note (string-ascii 200)))
```
Updates shipment status and adds location checkpoint. Only callable by assigned carrier.

**Valid Status Transitions**:
- 0 (Created) → 1 (Picked Up)
- 1 (Picked Up) → 2 (In Transit)
- 2 (In Transit) → 3 (Out for Delivery)
- 3 (Out for Delivery) → 4 (Delivered)
- Any → 5 (Failed)

#### `confirm-delivery`
```clarity
(confirm-delivery 
  (shipment-id uint)
  (signature (string-ascii 100))
  (proof (string-ascii 200)))
```
Recipient confirms delivery with signature and proof. Only callable after status is "Delivered".

#### `rate-carrier`
```clarity
(rate-carrier (shipment-id uint) (rating uint))
```
Recipient rates carrier (1-5 stars). Only callable after delivery confirmation.

#### `report-issue`
```clarity
(report-issue 
  (shipment-id uint)
  (issue-location (string-ascii 100))
  (issue-note (string-ascii 200)))
```
Any party (sender, recipient, or carrier) can report issues during shipment.

### Read-Only Functions

#### `get-shipment`
```clarity
(get-shipment (shipment-id uint))
```
Returns complete shipment details.

#### `get-shipment-locations`
```clarity
(get-shipment-locations (shipment-id uint))
```
Returns list of all location checkpoints for a shipment.

#### `get-carrier-rating`
```clarity
(get-carrier-rating (carrier principal))
```
Returns carrier's average rating and total deliveries.

#### `is-authorized-carrier`
```clarity
(is-authorized-carrier (carrier principal))
```
Checks if a principal is an authorized carrier.

#### `get-total-shipments`
```clarity
(get-total-shipments)
```
Returns total number of shipments created.

#### `get-shipment-signature`
```clarity
(get-shipment-signature (shipment-id uint))
```
Returns delivery signature and proof for a shipment.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Shipment not found |
| u102 | err-unauthorized | Caller not authorized for this action |
| u103 | err-invalid-status | Invalid status or status transition |
| u104 | err-already-exists | Entity already exists |
| u105 | err-invalid-carrier | Carrier not authorized |
| u106 | err-shipment-completed | Cannot modify completed shipment |
| u107 | err-invalid-rating | Rating must be between 1-5 |
| u108 | err-invalid-input | Invalid input data |
| u109 | err-invalid-weight | Weight out of valid range |
| u110 | err-invalid-value | Declared value out of valid range |

## Usage Example

### 1. Authorize a Carrier
```clarity
(contract-call? .shipping-tracker authorize-carrier 'SP2CARRIER...)
```

### 2. Create a Shipment
```clarity
(contract-call? .shipping-tracker create-shipment
  'SP2RECIPIENT...
  'SP2CARRIER...
  "New York, NY"
  "Los Angeles, CA"
  "TRK123456789"
  u5000  ;; weight in grams
  u10000000  ;; value in micro-STX
  true)  ;; insured
```

### 3. Update Status (Carrier)
```clarity
(contract-call? .shipping-tracker update-shipment-status
  u1
  u2  ;; in-transit
  "Chicago, IL"
  "Package sorted at distribution center")
```

### 4. Confirm Delivery (Recipient)
```clarity
(contract-call? .shipping-tracker confirm-delivery
  u1
  "John Doe - Signature"
  "Photo ID verified, package in good condition")
```

### 5. Rate Carrier (Recipient)
```clarity
(contract-call? .shipping-tracker rate-carrier
  u1
  u5)  ;; 5-star rating
```

## Security Considerations

- **Input Validation**: All user inputs are validated for length, format, and validity
- **Access Control**: Functions enforce role-based permissions
- **State Protection**: Completed shipments cannot be modified
- **Carrier Verification**: Only authorized carriers can create and update shipments
- **Principal Validation**: Uses `is-standard` to verify valid principals

## Deployment

1. Deploy the contract to Stacks blockchain
2. Contract deployer becomes the owner
3. Owner authorizes carriers using `authorize-carrier`
4. System is ready for shipment creation
