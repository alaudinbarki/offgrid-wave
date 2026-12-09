## What this changes

<!-- One or two sentences. Link the issue or plan task this addresses. -->

## Platform

- [ ] Android
- [ ] iOS
- [ ] Both (wire protocol/shared spec)

## Why

<!-- The real-world reason, not just "fixes bug" — see CONTRIBUTING.md. -->

## Checklist

- [ ] Tests added/updated and passing for the platform(s) touched
- [ ] If this touches crypto or the wire protocol: test vectors
      included, verified against the *other* platform's implementation
      (Android ↔ iOS must stay interoperable)
- [ ] If this touches BLE scanning or the background service: noted
      effect on battery/memory, and on iOS specifically, effect under
      background BLE restrictions
- [ ] Relevant `docs/0?-*.md` file updated if scope/architecture/design
      changed
- [ ] No telemetry, analytics, or phone-home network calls added
