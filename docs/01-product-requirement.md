# Product Requirement Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

## What this product is

A free, open-source BLE-only encrypted mesh messenger built natively for
both Android and iOS, so phones on either platform can reach each other
with no internet, no accounts, no central server — specifically so that
iPhone owners aren't excluded from a disaster-communication mesh the way
they are from OffGrid Pulse and OffGrid Reach (both Android-only, by
necessity — see those apps' own docs).

## Who it's for

Same disaster/no-infrastructure audience as its sibling apps, but
specifically communities or families with a mix of Android and iPhone
users, where an Android-only app would leave part of the group unable to
participate.

## Result the user gets

The same core experience as OffGrid Pulse — 1:1 chat, broadcast
channels, SOS/location beacon, store-and-forward with delivery receipts
— working identically whether the other person is on Android or iOS.
Range/throughput is lower than OffGrid Pulse's (BLE only, no Wi-Fi
Direct) and background reliability is lower on iOS specifically (see the
design extension doc) — both disclosed trade-offs for reaching iPhones
at all.

## Goals / non-goals / anti-goals

Shared with the other two apps — see
[`docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md`](superpowers/specs/2026-12-09-disaster-mesh-apps-design.md).
This app's specific addition: the Android and iOS implementations must
stay wire-compatible — a message from one must be readable on the
other — and iOS's background BLE limitation must be disclosed to users,
never hidden or silently worked around in a way that risks App Store
rejection or unreliable behavior.

## Pricing / distribution

Free, open source (Unlicense). Android: APK via GitHub Releases, same as
the sibling apps. iOS: source available on GitHub for anyone to build
and sideload/TestFlight themselves; App Store distribution is a future
decision, not committed to in this plan, since Apple's review process
and policies around mesh-networking/offline-messaging apps are a
separate risk to evaluate before committing resources there.

## Success looks like

- A message sent from an Android device running this app is received
  and decrypts correctly on an iOS device running this app, and vice
  versa, verified on real hardware.
- Both platforms pass their own battery/memory profiling checks.
- iOS's background limitation is clearly explained in-app, not a
  silent/confusing failure mode for users.
