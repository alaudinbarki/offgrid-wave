# App Flow Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

## Core flows

Same flows as OffGrid Pulse (first open, peer discovery, 1:1 chat,
channels, SOS beacon) — see that app's
[`docs/03-app-flow.md`](https://github.com/alaudinbarki/offgrid-pulse/blob/main/docs/03-app-flow.md)
for the full mockups, implemented identically on both Android and iOS
here, with two differences called out below.

## Difference 1: peers show their platform, not a transport

Since this app only ever uses BLE, the Peer List doesn't need a
transport badge like OffGrid Pulse's — instead it shows which platform
the peer is on, which is useful information in a mixed group:

```
Peer List screen
┌─────────────────────┐
│ Nearby                │
│  • Alex      (iPhone) │
│  • Jordan   (Android) │
│                        │
│ [ SOS ]      [Channels]│
└─────────────────────┘
```

## Difference 2: a background-limitation notice on iOS

```
iOS, app backgrounded
┌─────────────────────┐
│ ⚠️ Running in background │
│ You may receive direct   │
│ messages, but won't relay │
│ others' messages until    │
│ you reopen the app.       │
└─────────────────────┘
```

Shown once per session the first time the app is backgrounded on iOS
(not a repeated nag) — makes the platform's real limitation visible
instead of a silent gap in reliability. Android shows no such notice,
since its foreground service relays reliably in the background.

## Everything else

Channels, SOS beacon, and settings flows are identical to OffGrid
Pulse's, implemented natively per platform.
