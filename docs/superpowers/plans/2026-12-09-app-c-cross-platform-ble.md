# App C — Cross-Platform BLE-Only Mesh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a BLE-only encrypted mesh messenger natively for Android
and iOS, wire-compatible with each other, so phones on either platform
can reach each other with no internet, no accounts, no servers.

**Architecture:** One shared wire-format specification (envelope layout,
Noise patterns, GATT structure); two independent native implementations
against it (Kotlin/Android, Swift/iOS) with no shared code between them.
Each implementation follows the same crypto → protocol → mesh →
transport → features → UI layering as OffGrid Pulse.

**Tech Stack:** Android: Kotlin, Jetpack Compose, BouncyCastle. iOS:
Swift, SwiftUI, CryptoKit, CoreBluetooth. Both: XCTest/JUnit for unit
tests, platform instrumented/UI tests for device-dependent behavior.

**Spec:** `docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md`
(shared) and `docs/superpowers/specs/2026-12-09-app-c-cross-platform-ble-design.md`
(this app's cross-platform/iOS decisions) — implementers read both.

## Global Constraints

- License: Unlicense. No phone numbers, no accounts, no central server.
- Crypto: Noise Protocol — `Noise_XX` for live sessions, `Noise_X` for
  store-and-forward. Primitives: X25519, ChaCha20-Poly1305, SHA-256.
- Relay hop cap: 7. Channel keys: HKDF-derived from channel name.
- Transport: BLE only, both platforms — no Wi-Fi Direct (iOS doesn't
  support it), no LoRa bridge (out of scope for this app).
- Resource efficiency: duty-cycled scanning on both platforms, bounded/
  pruned stores, event-driven, lightweight crypto, mandatory battery/
  memory profiling on both platforms before any build is called done.
- The two platforms must stay wire-compatible: identical
  `MessageEnvelope` byte layout, identical Noise patterns, identical
  GATT service/characteristic structure.
- iOS background BLE limitation is disclosed in-app, not worked around
  (see design extension doc).

## Review Focus

- Same core mesh failure modes as OffGrid Pulse (relay echo loops,
  delayed channel delivery, SOS beacon never stopping, BLE
  fragmentation over MTU, service/process-restart persistence) — pinned
  per-platform in Tasks 2-6 (Android) and 8-12 (iOS), mirroring that
  app's test suite.
- **New to this app:** an envelope encoded by one platform must decode
  identically on the other — pinned in Task 1 (shared test vectors) and
  re-verified end-to-end in Task 13 (real-device interop test).

---

## File Structure

```
docs/WIRE_FORMAT.md                         # the shared spec + test vectors (Task 1)

android/app/src/main/java/com/disastermesh/c/
  crypto/, protocol/, mesh/, transport/ble/, channel/, sos/, receipts/, service/, ui/
  (same module layout as OffGrid Pulse, minus transport/wifidirect/)

ios/OffGridWave/
  Crypto/NoisePrimitives.swift, NoiseHandshake.swift
  Protocol/MessageEnvelope.swift, MessageType.swift
  Mesh/MeshRouter.swift, MessageStore.swift
  Transport/BleTransport.swift
  Channel/ChannelKeyDerivation.swift
  Sos/SosBeacon.swift
  Receipts/DeliveryReceiptTracker.swift
  Service/MeshBackgroundController.swift
  UI/PeerListView.swift, ChatView.swift, ChannelView.swift, SosButton.swift
```

---

### Task 1: Shared wire-format spec and cross-platform test vectors

**Files:**
- Create: `docs/WIRE_FORMAT.md`

**Interfaces:**
- Produces: the written spec — envelope byte layout (identical to
  OffGrid Pulse's: `id(16) | type(1) | ttl(1) | senderId(32) |
  payloadLen(2) | payload`), the two Noise patterns and their exact
  algorithm names, the GATT service/characteristic UUIDs, and 3-5 fixed
  input/output test vectors (a sample envelope's exact bytes; a sample
  Noise handshake's exact messages given fixed test keys) that both
  platforms' Task 3/9 tests must reproduce exactly.

- [ ] **Step 1: Write `docs/WIRE_FORMAT.md`** with the layout, Noise pattern names, GATT UUIDs, and the fixed test vectors (generate the vectors by running the envelope encode/Noise handshake logic once with fixed test keys/inputs and recording the exact output bytes).
- [ ] **Step 2: Commit**

```bash
git add docs/WIRE_FORMAT.md
git commit -m "docs: add shared wire-format spec and cross-platform test vectors"
```

---

### Tasks 2-6: Android implementation

Reimplement OffGrid Pulse's Tasks 1-6, 8-10, 12 (crypto primitives,
Noise handshakes, envelope wire format, mesh router, message store, BLE
transport with fragmentation, channel key derivation, SOS beacon,
delivery receipts, UI) under package `com.disastermesh.c`, with no
Wi-Fi Direct task — follow that plan's exact task structure, interfaces,
and tests
(`offgrid-pulse` repo, `docs/superpowers/plans/2026-12-09-app-a-ble-wifi-mesh.md`),
additionally verifying each envelope/Noise test against the test
vectors from Task 1 above. Commit after each task as that plan
specifies.

---

### Tasks 7-11: iOS implementation

Same logical layers, in Swift, verified against the same Task 1 test
vectors:

- **Task 7 — Crypto + Noise:** `NoisePrimitives.swift` (CryptoKit
  wrappers for X25519/ChaCha20-Poly1305/SHA-256/HKDF) and
  `NoiseHandshake.swift` (`NoiseXXSession`, `NoiseXSession`, same
  interface shape as the Android/Kotlin version), tested with XCTest
  against Task 1's test vectors.
- **Task 8 — Protocol:** `MessageEnvelope.swift` encode/decode, tested
  against the same test vectors, with the same malformed-input
  rejection behavior (throws on truncated/unknown-type input).
- **Task 9 — Mesh:** `MeshRouter.swift` (dedupe, TTL decrement, relay
  decision) and `MessageStore.swift` (bounded, pruned, persisted via
  Core Data/GRDB) — same test cases as OffGrid Pulse's Tasks 4-5,
  translated to XCTest.
- **Task 10 — BLE transport:** `BleTransport.swift` using
  `CoreBluetooth`'s `CBCentralManager`/`CBPeripheralManager` for
  dual-role operation, with the same fragmentation codec test case
  (payload larger than negotiated MTU splits and reassembles exactly),
  and duty-cycled scanning respecting iOS's background restrictions
  (declare the Bluetooth background mode; do not fight iOS's background
  suspension — see design extension doc's accepted limitation).
- **Task 11 — Channels, SOS, receipts, UI:** `ChannelKeyDerivation.swift`,
  `SosBeacon.swift` (same capped-backoff test case as Android), 
  `DeliveryReceiptTracker.swift`, and SwiftUI screens (`PeerListView`,
  `ChatView`, `ChannelView`, `SosButton`) mirroring the Android UI task's
  test coverage (status badge updates from Sent to Delivered), plus the
  one-time-per-session background-limitation notice described in
  `docs/03-app-flow.md`.

Each of Tasks 7-11 follows the same write-failing-test → implement →
pass → commit cycle as the Android tasks; commit messages follow the
`feat: ` convention per component (e.g. `feat(ios): add Noise XX/X
handshake state machines`).

---

### Task 12: Foreground service / background controller wiring (both platforms)

**Files:**
- Modify: `android/app/src/main/java/com/disastermesh/c/service/MeshForegroundService.kt`
- Create: `ios/OffGridWave/Service/MeshBackgroundController.swift`

**Interfaces:**
- Consumes: each platform's own `MeshRouter`, `BleTransport`,
  `MessageStore` from Tasks 2-6 / 7-11.

- [ ] **Step 1: Android** — implement `MeshForegroundService` wiring
  BLE transport + router + store together, exactly as OffGrid Pulse's
  Task 11 (foreground service, persisted store, battery/memory
  profiling check).
- [ ] **Step 2: iOS** — implement `MeshBackgroundController` wiring the
  same pieces, using `CBCentralManager`'s background-restoration APIs
  for the "foreground relay, limited background receive" behavior
  decided in the design extension doc (not a true always-on foreground
  service, since iOS doesn't offer one for this purpose).
- [ ] **Step 3: Battery/memory profiling check on both platforms** —
  Android via Android Studio Profiler/Battery Historian (same as
  OffGrid Pulse), iOS via Xcode's Instruments (Energy Log, Allocations).
  Record both results.
- [ ] **Step 4: Commit each platform separately**

```bash
git add android/app/src/main/java/com/disastermesh/c/service/
git commit -m "feat(android): add mesh foreground service"
git add ios/OffGridWave/Service/
git commit -m "feat(ios): add mesh background controller"
```

---

### Task 13: Cross-platform interoperability test

**Files:**
- Test: manual/real-device test, recorded as a short report checked
  into `docs/INTEROP_TEST_RESULTS.md`.

**Interfaces:**
- Consumes: both platforms' complete BLE transport + mesh + UI stacks
  (Tasks 2-12).

- [ ] **Step 1: On one Android device and one iOS device, both running this app, verify:**
  - Each discovers the other as a peer (platform shown correctly, per
    `docs/03-app-flow.md`).
  - A 1:1 message sent from Android is received and decrypts correctly
    on iOS, and vice versa.
  - A channel message posted from one platform appears on the other
    when both have joined the same channel name.
  - An SOS beacon from one platform is visible as a received SOS on the
    other.
  - A third device (either platform) placed between them, out of direct
    range of one, correctly relays a message between the two (validates
    TTL/dedupe logic cross-platform).
- [ ] **Step 2: Record results** (pass/fail per scenario, device models
  and OS versions used) in `docs/INTEROP_TEST_RESULTS.md`.
- [ ] **Step 3: Commit**

```bash
git add docs/INTEROP_TEST_RESULTS.md
git commit -m "test: record Android/iOS interoperability test results"
```
