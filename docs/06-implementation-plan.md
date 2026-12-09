# Implementation Plan Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

The authoritative plan lives at
[`docs/superpowers/plans/2026-12-09-app-c-cross-platform-ble.md`](superpowers/plans/2026-12-09-app-c-cross-platform-ble.md).

## Summary of the plan

13 tasks: 1 shared wire-format spec task, 6 Android tasks, 5 iOS tasks,
1 cross-platform interoperability test. The Android tasks mirror OffGrid
Pulse's BLE-relevant tasks (crypto, protocol, mesh, BLE transport,
channels/SOS/receipts, UI) minus Wi-Fi Direct; the iOS tasks implement
the same logical layers in Swift against the same wire-format spec.

## Build order rationale

Wire-format spec first, since both platforms build against it. Then
either platform can proceed in parallel (they don't depend on each
other's code, only the shared spec) — Android first in this plan since
its approach is already proven by OffGrid Pulse. The interoperability
test comes last, once both sides exist, and is the task that actually
validates the whole premise of this app.

## Execution method

Decided per-session — subagent-driven or native, per the plan file's own
header. Subagent-driven is a natural fit here specifically because
Android and iOS tasks are genuinely independent of each other once the
wire-format spec is fixed.
