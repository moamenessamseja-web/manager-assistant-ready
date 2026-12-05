# Project Agent Documentation

Read these files before making implementation changes:

- [BRIEF.md](BRIEF.md) — owner's standing product brief and latest dated priority correction, preserved verbatim.
- [IMPLEMENTATION_STATE.md](IMPLEMENTATION_STATE.md) — current implementation state, session history, and known gaps.
- [HANDOFF.md](HANDOFF.md) — execution constraints and handoff notes.
- [implementation.md](implementation.md) — feature inventory, implementation notes, and verification history.
- [VERIFICATION_REPORT.md](VERIFICATION_REPORT.md) — evidence-based CI and test results.
- [CHANGELOG.md](CHANGELOG.md) — dated change history.

Do not create `DECISIONS.md` until the owner provides the UX observations and asks for it in the planned follow-up conversation.

Latest successful build: commit `d1d0517` = CI run #144 = release `build-144` on branch `feature/ui-statements-corrections` (versionCode 144; APK SHA-256 `ccf3f6a1...20b5`) — CI green, **not device-tested**. Last owner-reported good APK: `build-142` / `2fc661e` (2026-12-04, scope of testing unspecified). Run #143 (`08e6bc9`) is red. Commits after `d1d0517` on this branch are docs-only. Not merged into `main`. Start with [HANDOFF.md](HANDOFF.md). Known issue: each build is signed with a different key, so it will not install over a previous build (uninstall first, after a JSON backup). Next task: [NEXT_PROMPT.md](NEXT_PROMPT.md).
