# Project Agent Documentation

Read these files before making implementation changes:

- [BRIEF.md](BRIEF.md) — owner's standing product brief and latest dated priority correction, preserved verbatim.
- [IMPLEMENTATION_STATE.md](IMPLEMENTATION_STATE.md) — current implementation state, session history, and known gaps.
- [HANDOFF.md](HANDOFF.md) — execution constraints and handoff notes.
- [implementation.md](implementation.md) — feature inventory, implementation notes, and verification history.
- [VERIFICATION_REPORT.md](VERIFICATION_REPORT.md) — evidence-based CI and test results.
- [CHANGELOG.md](CHANGELOG.md) — dated change history.

Do not create `DECISIONS.md` until the owner provides the UX observations and asks for it in the planned follow-up conversation.

Newest CI-green (2026-12-12, session 20): commit `2da0777` = run #157 = release `build-157` on `feature/phase7-app-icon` (Phase 7 app icon, not device-tested). Last owner-confirmed on device: `build-156` (`fedcb2b`).

Previous (session 19): commit `fedcb2b` = run #156 = release `build-156` on `feature/phase6-receipt-friday` (Phase 6, not device-tested). Last owner-confirmed on device: `build-153` (`1313999`).

Previous: commit `1313999` = run #153 = release `build-153` on `feature/phase5-supplier-orders` (Phase 5, not device-tested). Last owner-confirmed on device: `build-152` (`8909872`).

Older — Latest successful build: commit `f013195` = CI run #145 = release `build-145` on branch `feature/ui-statements-corrections` (versionCode 145; APK SHA-256 `c8e4789e...d78f`) — Phase 1 (RTL/locale + AppSemantic tokens), CI green, **not device-tested**. Previous: `build-144` (`d1d0517`) installed manually by the owner OK; `build-142` (`2fc661e`) earlier good. Runs #141 and #143 are red. Known issue: each build is signed with a different key, so it will not install over a previous build (uninstall first, after a JSON backup); the fix is Phase 0, being done by the owner. Not merged into `main`. Next task: [NEXT_PROMPT.md](NEXT_PROMPT.md); start with [HANDOFF.md](HANDOFF.md).
