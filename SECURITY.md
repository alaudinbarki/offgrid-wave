# Security Policy

## Current status

**OffGrid Wave has not had an independent security audit, on either
platform.** Both the Android and iOS implementations use the same Noise
Protocol-based encryption design as
[OffGrid Pulse](https://github.com/alaudinbarki/offgrid-pulse) and
[OffGrid Reach](https://github.com/alaudinbarki/offgrid-reach)
(`Noise_XX` for live sessions, `Noise_X` for store-and-forward), each
implemented independently against a shared wire-format spec.

**Do not rely on this app where a failure could risk someone's safety**
until this notice is updated to reflect a completed audit — on both
platforms, since a vulnerability found on one does not mean the other is
clean.

## What this app does and doesn't protect against

- **Does:** encrypt message content end-to-end between peers on either
  platform, using the same reviewed cryptographic primitives
  (X25519, ChaCha20-Poly1305) as its sibling apps.
- **Does not:** hide BLE radio activity from someone physically nearby
  with radio equipment, or resist a targeted state-level adversary —
  same threat-model boundary as OffGrid Pulse and OffGrid Reach.
- **Cross-platform specific risk:** a divergence between the Android and
  iOS implementations of the wire format or crypto layer could create a
  vulnerability present on only one platform, or break interoperability
  silently. See CONTRIBUTING.md's rule that both platforms must be kept
  in sync for any change to those layers.

## Reporting a vulnerability

Use GitHub's "Report a vulnerability" flow under this repo's Security
tab. If unavailable, open an issue titled only "Security contact
requested" with no technical details, and a maintainer will follow up
privately.

Please include a description, reproduction steps or proof of concept,
which platform(s) are affected, and which part of the app (crypto, wire
protocol, BLE transport, UI).

## Scope

This policy covers this repository (both `android/` and `ios/`) only.
OffGrid Pulse and OffGrid Reach are separate codebases with their own
security policies.
