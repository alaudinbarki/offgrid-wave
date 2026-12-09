# App C — Cross-Platform BLE-Only Design Extension

Date: 2026-12-09
Status: proposed (awaiting approval)
Parent spec: `2026-12-09-disaster-mesh-apps-design.md` (shared across all three apps)

## What this extends

The shared spec flagged one open question for App C: how to handle
iOS's background BLE scanning limits, which affect how reliably it
relays messages when not in the foreground. This document resolves that
and defines the shared wire format both platforms implement against.

## Decision: a shared wire-format spec, two independent native implementations

No code is shared between the Android and iOS sides (per the owner's
explicit choice to keep all three apps fully independent codebases —
and here, the two platforms within this one app, independent of each
other too). What *is* shared is a plain specification both sides commit
to implementing identically:

- The same `MessageEnvelope` binary layout as OffGrid Pulse:
  `id(16) | type(1) | ttl(1) | senderId(32) | payloadLen(2) | payload`.
- The same `Noise_XX_25519_ChaChaPoly_SHA256` / `Noise_X_25519_ChaChaPoly_SHA256`
  patterns for encryption.
- The same BLE GATT service/characteristic structure (one write
  characteristic, one notify characteristic, standard dual
  central/peripheral role), so an Android and an iOS device discover
  and talk to each other without protocol-level differences.

This spec lives at `docs/WIRE_FORMAT.md` in this repo (written once
Task 1 of the plan produces it) and is the single source of truth both
platforms' test suites verify against.

## iOS background BLE: accepted limitation, not solved

iOS throttles and can suspend BLE scanning/advertising when the app is
backgrounded, and kills background execution after a time limit even
with the Bluetooth background mode enabled. **Decision: accept this as
a known limitation rather than attempt to work around it with tricks
(e.g. aggressive background-task renewal) that Apple's App Review may
reject or that behave unreliably across iOS versions.**

Practical effect, documented plainly in the app's UI and README rather
than hidden:
- An iPhone running the app in the **foreground** participates in the
  mesh fully (scanning, advertising, relaying).
- An iPhone with the app **backgrounded** may still receive messages
  addressed directly to it (iOS allows background BLE for already-
  connected peripherals in some cases) but is not a reliable relay node
  for other people's traffic while backgrounded.
- Android has no equivalent restriction and relays reliably in the
  background (matching OffGrid Pulse's behavior), via a foreground
  service.

This asymmetry is a real, disclosed trade-off of including iOS at all —
flagged here so it's a known decision, not a surprise found later.

## What's left to the builder

- Exact GATT service/characteristic UUIDs (shared constant across both
  platforms, defined once the wire-format doc is written).
- iOS `CoreBluetooth` background mode configuration (which background
  modes to declare, and the exact behavior to implement for the
  "foreground relay, limited background receive" model above).
- Which Noise/crypto library to use on iOS (CryptoKit provides
  ChaCha20-Poly1305 and X25519 natively; the Noise handshake state
  machine itself is still hand-rolled, same as Android, since no
  mainstream Noise library exists for Swift either).
