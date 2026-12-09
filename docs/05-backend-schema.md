# Backend Schema Doc — OffGrid Wave

Status: filled (pre-implementation) — 2026-12-09

## There is no backend

Same as the sibling apps — no server, no accounts, no API. This doc
covers the on-device local schema, implemented independently on each
platform but to the same shape as OffGrid Pulse's
(`identity`, `pending_messages`, `known_peers` — see that app's
[`docs/05-backend-schema.md`](https://github.com/alaudinbarki/offgrid-pulse/blob/main/docs/05-backend-schema.md)
for the full column-level definition):

- **Android:** Room, same table definitions as OffGrid Pulse.
- **iOS:** Core Data or SQLite via `GRDB`/similar, same logical schema
  (identity keypair, pending messages bounded/pruned, known-peers cache
  with last-seen platform instead of transport, since BLE is the only
  transport here).

## What's explicitly absent

Same as the sibling apps: no accounts table, no plaintext message
content at rest on either platform, no server-side schema of any kind.
