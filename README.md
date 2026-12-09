<p align="center">
  <img src="assets/banner.svg" alt="OffGrid Wave" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue.svg"></a>
  <img alt="Platform: Android + iOS" src="https://img.shields.io/badge/platform-Android%20%2B%20iOS-blueviolet.svg">
  <img alt="Status: in development" src="https://img.shields.io/badge/status-in%20development-orange.svg">
  <a href="CONTRIBUTING.md"><img alt="PRs welcome" src="https://img.shields.io/badge/PRs-welcome-brightgreen.svg"></a>
</p>

# OffGrid Wave

**Encrypted Bluetooth mesh messaging that works between Android and iPhone, together, with no internet.**

No internet, no accounts, no servers. The third of three sibling apps in
this family, OffGrid Wave trades the extra range of
[OffGrid Pulse](https://github.com/alaudinbarki/offgrid-pulse)'s Wi-Fi
Direct support and [OffGrid Reach](https://github.com/alaudinbarki/offgrid-reach)'s
LoRa bridge for something they can't do: reaching iPhones, not just
Android.

> ⚠️ **Status: in development, unaudited.** Do not rely on it for
> life-safety use until it has had independent security review — see
> [SECURITY.md](SECURITY.md).

---

## Why this exists

iOS doesn't allow third-party apps to use Wi-Fi Direct, and restricts
background Bluetooth scanning — this is exactly why [Bitchat](https://github.com/permissionlesstech/bitchat)
itself is BLE-only on iOS. OffGrid Pulse and OffGrid Reach both go
further than BLE-only, which means they're Android-only. OffGrid Wave is
the deliberate trade-off in the other direction: BLE-only, so that it can
be built natively for both platforms and an Android phone and an iPhone
can actually talk to each other during an outage — which, in a real
disaster affecting a whole community, matters more than any single
app's maximum range.

## How it works

```
 Android phone ──BLE──▶ iPhone ──BLE──▶ Android phone ──BLE──▶ ...
```

- **Transport:** Bluetooth LE only, dual central/peripheral role, on
  both platforms — the one transport both Android and iOS support
  without restriction.
- **Encryption:** Noise Protocol Framework — `Noise_XX` for live 1:1
  sessions, `Noise_X` for store-and-forward — identical cryptographic
  design to OffGrid Pulse and OffGrid Reach, implemented independently
  on each platform (Kotlin for Android, Swift for iOS) against one
  shared wire-format specification so the two interoperate.
- **Features:** 1:1 chat, broadcast channels, SOS/location beacon,
  store-and-forward with delivery receipts — same feature set as the
  other two apps in this family.

Full design: [`docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md`](docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md)
(shared) and [`docs/superpowers/specs/2026-12-09-app-c-cross-platform-ble-design.md`](docs/superpowers/specs/2026-12-09-app-c-cross-platform-ble-design.md)
(this app's cross-platform/iOS-specific decisions).
Implementation plan: [`docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md`](docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md).

## Repo layout

Two native codebases sharing a wire-format spec, not shared code:

```
android/   Kotlin, Jetpack Compose (same architecture as OffGrid Pulse/Reach)
ios/       Swift, SwiftUI
docs/      Shared product/design docs + the wire-format spec both platforms implement against
```

## Built for low-end phones and dead batteries

Same hard requirement as the other two apps: duty-cycled BLE scanning
(respecting iOS's background restrictions specifically — see the design
doc), a bounded/pruned message store, event-driven service, lightweight
crypto primitives, and a battery/memory profiling check on both
platforms before any build is called done.

## Status / roadmap

- [x] Shared wire-format spec finalized (Noise envelopes, message types) — [`docs/WIRE_FORMAT.md`](docs/WIRE_FORMAT.md)
- [x] Android implementation (crypto, protocol, mesh, BLE transport, UI) — 65 tests passing
- [x] iOS implementation (same, in Swift) — 57 tests passing
- [ ] Cross-platform interoperability test (Android ↔ iOS message
      exchange, verified on real devices) — **not performed**, no physical
      devices available in this environment; see
      [`docs/INTEROP_TEST_RESULTS.md`](docs/INTEROP_TEST_RESULTS.md) for
      what was verified instead (matching wire-format and crypto vectors
      on both platforms) and what that does and doesn't establish.

No Android emulator or iOS simulator with real Bluetooth hardware exists
in this environment either, so every BLE-transport file on both platforms
compiles clean against the real platform APIs but has not been run on a
real device. `MeshBackgroundController`/`MeshForegroundService`'s
non-BLE wiring (handshake routing, delivery receipts, SOS, channel
broadcast) **is** verified, via a fake in-memory transport that stands in
for the real radio — see `MeshBackgroundControllerTests.swift`.

Full task breakdown: [`docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md`](docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md).

## Related apps

- **[OffGrid Pulse](https://github.com/alaudinbarki/offgrid-pulse)** —
  Android, BLE + Wi-Fi Direct, no hardware required.
- **[OffGrid Reach](https://github.com/alaudinbarki/offgrid-reach)** —
  Android, same phone-only floor plus an optional LoRa hardware bridge
  for kilometers of range.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). iOS contributors are especially
welcome — most of this app's risk is in getting iOS's background BLE
behavior right, not the crypto (which is already proven in the other two
apps).

## License

Released under the [MIT License](LICENSE).
