# Cross-Platform Interop Test Results

**Status: NOT PERFORMED.** This environment has no physical Android or iOS
device, and no Android emulator or iOS simulator with real Bluetooth
hardware. A genuine Android↔iOS BLE interop test — two real devices,
advertising, scanning, connecting, exchanging a Noise handshake and an
encrypted message over the air — cannot be run here. No result is recorded
below because none was produced; a fabricated "pass" would misrepresent
what this codebase has actually been shown to do.

## What was verified instead

Short of real hardware, the two platforms' implementations were checked
against each other at the one layer that doesn't need a radio: the wire
format and the cryptographic primitives.

- **Wire format** (`docs/WIRE_FORMAT.md`): a fixed `MessageEnvelope` byte
  vector, generated once from the Android implementation, is round-tripped
  by both `WireFormatVectorTest.kt` (Android) and the vector-specific cases
  in `MessageEnvelopeTests.swift` (iOS). Both platforms encode/decode the
  identical bytes for the identical fields.
- **Crypto primitives**: X25519, ChaCha20-Poly1305, and HKDF-SHA256 test
  vectors are likewise fixed and verified on both platforms
  (`CryptoPrimitivesTest.kt` / `NoisePrimitivesTests.swift`), confirming
  both sides derive the same shared secret, ciphertext, and key material
  from the same inputs.
- **Noise_XX handshake**: verified as a live two-session exchange on each
  platform independently (`NoiseHandshakeTest.kt` / `NoiseHandshakeTests.swift`)
  — two sessions of the *same* implementation complete a handshake and
  agree on keys. A fixed end-to-end handshake transcript is deliberately
  **not** pinned as a cross-platform vector: ephemeral keys are randomly
  generated per handshake by design (forward secrecy), so two correct
  implementations never produce identical handshake bytes. See
  `docs/WIRE_FORMAT.md`'s "On a full Noise handshake transcript" section.

## What this does and does not establish

Matching wire format and matching crypto primitives make an Android↔iOS
handshake *likely* to work, because both sides would compute the same
bytes from the same inputs at every step the Noise protocol defines. It
does **not** establish that:

- `BleTransport` (Android) and `BleTransport` (iOS, via CoreBluetooth) can
  actually discover and connect to each other over real BLE radios —
  GATT service/characteristic discovery, MTU negotiation, and connection
  behavior differ enough between Android's and Apple's BLE stacks that
  this needs a real test, not an inference from the wire format matching.
- Either platform's duty-cycled/background-scanning behavior holds up
  under the other OS's actual power-management and background-execution
  restrictions.
- Fragmentation/reassembly timing works end-to-end when fragments really
  arrive asynchronously over the air, as opposed to synchronously in a
  unit test.

## To actually run this test

1. Two physical devices: one Android (API 26+, BLE-capable), one iOS
   (iOS 15+, BLE-capable).
2. Install each platform's app from this repo.
3. Bring them within BLE range, start both, and confirm: peer discovery,
   handshake completion (`isEstablished` becomes true on both sides), and
   a plaintext message sent from one appears decrypted on the other.
4. Repeat for a channel-broadcast message (no handshake) and an SOS
   broadcast with relay through a third device if available.

This document should be updated with real dated results the first time
that test is actually run, replacing this section rather than appending to
it, so the repo never implies a test happened before it did.
