# Technical Requirement Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

## Stack

Two independent native codebases in one repo, sharing a wire-format
spec (`docs/WIRE_FORMAT.md`, produced by Task 1 of the plan) but no
code:

- **Android:** Kotlin, Jetpack Compose, BouncyCastle (X25519,
  ChaCha20-Poly1305, HKDF), hand-rolled Noise handshake — same stack as
  OffGrid Pulse/Reach, package `com.disastermesh.c`.
- **iOS:** Swift, SwiftUI, Apple's `CryptoKit` for X25519/ChaCha20-
  Poly1305/SHA-256, hand-rolled Noise handshake (no mainstream Swift
  Noise library exists either), `CoreBluetooth` for BLE central/
  peripheral roles.

## Architecture

Both platforms implement the same logical layers independently:

```
crypto/      Noise handshake + primitives
protocol/    MessageEnvelope wire format (shared spec, two implementations)
mesh/        Relay router (dedupe, TTL) + bounded store-and-forward
transport/   BLE dual-role (CoreBluetooth on iOS, BluetoothGatt/Advertiser on Android)
channel/     Passphrase-derived channel keys
sos/         SOS beacon
receipts/    Delivery receipt tracking
ui/          Compose (Android) / SwiftUI (iOS)
```

No Wi-Fi Direct/Aware (iOS doesn't support it) and no LoRa bridge (out
of scope for this app) — BLE is the only transport, on both platforms.

## Cross-platform interoperability requirement

Both implementations must produce and consume byte-identical
`MessageEnvelope` encodings and complete Noise handshakes with each
other. This is verified by a shared set of test vectors
(`docs/WIRE_FORMAT.md` includes them) that both platforms' unit tests
run against, plus a real-device Android↔iOS test (plan Task 13).

## iOS-specific constraints

- Background BLE scanning/advertising is throttled/suspended by iOS;
  the app declares the Bluetooth background mode but does not attempt
  to defeat these limits. See the design extension doc for the accepted
  "foreground relay, limited background receive" behavior.
- No Wi-Fi Direct API exists on iOS — not attempted.

## Resource constraints

Same hard requirements as the sibling apps on both platforms:
duty-cycled BLE scanning (respecting each platform's own scan-mode
APIs), bounded/pruned message store, event-driven service (no polling),
lightweight crypto primitives, mandatory battery/memory profiling before
a build on either platform is called done.

## Testing strategy

- Unit tests (JUnit on Android, XCTest on iOS) for crypto, Noise
  handshake, wire format — against the shared test vectors.
- Instrumented/UI tests per platform for BLE transport and screens.
- A real-device Android↔iOS interoperability test, run manually before
  each release (hard to automate without physical devices on both
  platforms).
