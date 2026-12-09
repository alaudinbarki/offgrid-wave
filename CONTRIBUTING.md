# Contributing to OffGrid Wave

Thanks for considering it. This is a disaster-communication tool — code
quality and honest security/interoperability claims matter more here
than in most projects.

## Before you start

1. Read the shared design spec:
   [`docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md`](docs/superpowers/specs/2026-12-09-disaster-mesh-apps-design.md).
2. Read this app's cross-platform/iOS-specific design extension:
   [`docs/superpowers/specs/2026-12-09-app-c-cross-platform-ble-design.md`](docs/superpowers/specs/2026-12-09-app-c-cross-platform-ble-design.md).
3. Read the current implementation plan:
   [`docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md`](docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md).
4. Check open issues and the Status checklist in [README.md](README.md).

## Ground rules

- **No telemetry, no analytics, no phone-home network calls** on either
  platform.
- **No accounts, phone numbers, or persistent real-identity identifiers.**
- **The two platforms must stay interoperable.** A change to the wire
  format or crypto on one platform without the matching change on the
  other breaks Android ↔ iOS messaging — this is the one thing that
  must never silently regress. PRs touching `docs/*wire-format*` or
  either platform's `crypto`/`protocol` layer need to show both sides
  still agree.
- **Crypto changes need extra scrutiny** — test vectors, cite the
  [Noise Protocol spec](https://noiseprotocol.org/noise.html) section.
- **Resource efficiency is a requirement** — explain battery/memory
  effect for scanning/service/storage changes, and for iOS specifically,
  behavior under background BLE restrictions.

## How to contribute code

1. Fork, branch off `main`.
2. Test-driven: failing test → confirm fail → implement → confirm pass.
3. Android: `./gradlew test connectedAndroidTest`. iOS: `xcodebuild test`
   (or Xcode's test runner) — run the one(s) relevant to your change.
4. Keep PRs scoped to one task/concern per platform.
5. Update the relevant `docs/0?-*.md` file in the same PR if scope,
   architecture, flows, design, or schema changed.
6. Open the PR against `main`, link the issue or plan task it addresses.

## Reporting bugs / security issues

Bugs: open a GitHub issue with the bug report template, noting the
platform. Anything that looks like a security or cryptographic issue:
see [SECURITY.md](SECURITY.md) instead of a public issue.

## Code of conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md).
