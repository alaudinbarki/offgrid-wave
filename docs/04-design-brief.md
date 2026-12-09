# Design Brief Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

## Design intent

Same family visual language as OffGrid Pulse and OffGrid Reach — calm,
legible, high-contrast, dark-only — implemented natively per platform
(Jetpack Compose on Android, SwiftUI on iOS) rather than shared UI code,
but to the same spec so the two feel like one app.

## Visual identity

- **Logo/icon:** [`assets/logo.svg`](../assets/logo.svg) — overlapping
  sine-wave arcs with two endpoint dots (representing two peers
  connected across a wave), violet-to-blue gradient — distinct from
  Pulse's blue pulse-line and Reach's green signal-arcs, same dark navy
  base, to signal "connecting across" as this app's differentiator.
- **Banner:** [`assets/banner.svg`](../assets/banner.svg).
- **Color palette:** same dark navy background and near-white text as
  the sibling apps; primary accent shifted to violet-blue
  (`#a78bfa` → `#38bdf8`); SOS red reserved identically.
- **Typography:** each platform's system font (SF Pro on iOS, Roboto on
  Android) rather than a bundled custom font — consistent with "native,
  not cross-platform-framework" for both.

## Key screens

Same screens as OffGrid Pulse (Peer List, Chat, Channels, SOS active
state), implemented natively per platform, with the platform-badge and
background-notice differences noted in
[`docs/03-app-flow.md`](03-app-flow.md).

## States to design for

Same states as OffGrid Pulse (empty peer list, connecting, error, low
battery, dark-mode-only), plus the iOS-specific background-limitation
notice (shown once per session, non-repeating, non-alarming tone).

## Responsive/device range

Legible on small/older screens on both platforms, large tap targets
(SOS button especially), tested at compact and larger widths on both
Android and iOS device sizes.
