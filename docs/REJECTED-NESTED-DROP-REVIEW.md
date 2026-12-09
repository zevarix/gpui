# Rejected nested drops: native review package

This package supports personal review of a focused GPUI engine fix. It is kept on the fork's qualification branch; it is not part of the contribution branch.

## Candidate and scope

| Item | Exact revision |
| --- | --- |
| Upstream repository | `zed-industries/gpui` |
| Fork | `zevarix/gpui` |
| Contribution branch | `fix/rejected-nested-drop-20261209` |
| Candidate | `f77d71a5f9a3a88e06f133bb577abad4957e2a54` |
| Candidate tree | `400ec064e5ce743b52428457be5d536e3d43eac0` |
| Baseline / candidate parent | `9dd179965060690b5947623c0c0734460a3cbed7` |
| Upstream inspected and fork main synchronized | `e5b86cda3cba1780d9a86321f6919a340e344a3a` |

The inspected upstream advance changes only `.github/workflows/native.yml`. The candidate remains on its tested parent. Its diff is exactly two files, 175 additions and no deletions: three production lines and 170 regression-test lines in `crates/gpui/src/elements/div.rs`, plus the required release-note entry and separator in `RELEASE_NOTES.md`.

[Review the contribution diff](https://github.com/zevarix/gpui/compare/9dd179965060690b5947623c0c0734460a3cbed7...f77d71a5f9a3a88e06f133bb577abad4957e2a54).

No public API, platform adapter, dependency, manifest, lockfile, README, Sortable implementation, or internal qualification report is changed by that contribution. GPUI Kit Sortable works independently of this fix.

## What the fix does

When a mouse release reaches a matching drop listener, GPUI takes the active drag before asking the element's `can_drop` predicate whether it accepts. Previously, a rejecting child discarded that drag. Event bubbling could continue, but its parent no longer had a payload to receive.

The new rejection branch moves the same drag back into `cx.active_drag`. That preserves the payload and its existing preview metadata for the next eligible target. An accepting handler still consumes the drag and stops propagation. If every target rejects it, the existing window-level mouse-up cleanup ends the drag.

```rust
} else {
    // Keep rejected drops available to other targets while bubbling.
    cx.active_drag = Some(drag);
}
```

The regression is one Rust test with five named cases: child acceptance, all targets rejecting, a different child payload type, explicit cancellation before release, and rejection followed by parent acceptance. It drives mouse down, drag movement, redraw and mouse up through GPUI event dispatch, then checks the exact receiving target/value and that the drag ended.

## Native demonstration

The same [review example](../crates/gpui/examples/rejected_nested_drop.rs) was built against the baseline and the candidate. Its first command-line argument changes only the displayed build label and window title. The example has no settings, catalog, preferences, collection access or persisted application state.

The example is qualification material, separate from the clean contribution. It uses the existing GPUI APIs and platform backend. Escape is explicitly bound by the example to `stop_active_drag`; this is not a claim that GPUI supplies an automatic Escape binding.

### Personal review on Windows

The retained local package is:

```text
W:/worktrees/gpui-drop-review-artifacts-20261209
```

Open `Before.cmd` and `After.cmd`. The launchers verify each executable against its build receipt. `Review-notes.md` in that folder is a local copy of this guide where observations can be recorded.

1. In both windows, select **1 Child rejects**. Drag the blue **Drag payload 17** box into the orange child and release.
2. In **Before**, observe **Started: 1, Parent: 0, Child: 0**, with no active drag. In **After**, observe **Started: 1, Parent: 1, Child: 0** and the parent-received message.
3. Press **R** to reset. Dropping on the exposed green area should reach the parent in either version.
4. Select **2 Child accepts** and drop over the child. Only **Child** should increase.
5. Select **3 Both reject** and drop over the child. Neither handler should run, and the drag should end.
6. Select **4 Other payload** and drop over the child. The `u32` payload should reach the parent because this child handles `String`.
7. In After, return to case 1, start a drag, hold the button, press **Escape**, then release. Neither handler should run. Start another drag and release over the child; the parent should receive that new drop.
8. Close the windows normally when finished.

Keys **1–4** select a case and reset the counters; **R** resets the current case. A release in the neutral area outside both targets should call neither handler. The case buttons also work with pointer clicks.

### Observed native results

The controller operated the actual Windows executables using native pointer and keyboard input and personally inspected the screenshots listed below. These observations are agent-operated native evidence, not the contributor's personal manual review.

| Scenario | Before | After | Evidence |
| --- | --- | --- | --- |
| Rejecting child, eligible parent | Bug reproduced: no delivery | Parent receives once | [Before](qa/rejected-nested-drop-20261209/native/01-before-child-rejects.png), [After](qa/rejected-nested-drop-20261209/native/06-after-child-rejects.png) |
| Direct drop on exposed parent | Parent receives once | Not separately repeated in the candidate run | [Control](qa/rejected-nested-drop-20261209/native/02-before-direct-parent.png) |
| Accepting child | Child receives once | Child receives once; parent remains zero | [Before](qa/rejected-nested-drop-20261209/native/03-before-child-accepts.png), [After](qa/rejected-nested-drop-20261209/native/07-after-child-accepts.png) |
| Child handles another payload type | Parent receives once | Parent receives once | [Before](qa/rejected-nested-drop-20261209/native/04-before-other-payload.png), [After](qa/rejected-nested-drop-20261209/native/09-after-other-payload.png) |
| Both targets reject | Covered by the retained regression run | No delivery; drag ends | [After](qa/rejected-nested-drop-20261209/native/08-after-both-reject.png) |
| Release outside both targets | Not separately exercised natively | No delivery; drag ends | [After](qa/rejected-nested-drop-20261209/native/10-after-outside-drop.png) |
| Escape during active drag | Covered by explicit-cancellation regression | Active drag shown, then canceled without delivery | [Active](qa/rejected-nested-drop-20261209/native/11-after-active-drag.png), [Canceled](qa/rejected-nested-drop-20261209/native/12-after-escape-cancel.png) |
| New drag after cancellation | Not separately exercised natively | New drag reaches parent once | [Recovery](qa/rejected-nested-drop-20261209/native/13-after-cancel-recovery.png) |
| Normal window close | Exit code 0 | Exit code 0 | Runtime receipts in the evidence directory |

All recorded completed native drops ended with **Active drag: no**. The active-drag screenshot intentionally shows **yes** before Escape. The compact fixture window rendered all instructions and counters without clipping in the inspected configuration. This is not a broader layout, accessibility or DPI qualification.

## Build and verification evidence

Environment: Windows 11 Pro, version `10.0.26300`, x86_64 MSVC; Rust `1.100.0` (`0ef1bc386`, 2026-11-09), Cargo `1.100.0` (`3acc79c0c`, 2026-11-05). Native builds used two Cargo jobs, incremental compilation disabled and dev/test debug information disabled. Baseline and candidate had separate target directories. The lockfile and tracked engine source were unchanged during both native builds.

Formatted fixture SHA-256:

```text
a9e82dc25e5626e6cff82a84559e7d4ff937f045cad922cddb87e736765e3672
```

| Binary | Engine revision | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| `gpui-drop-before.exe` | `9dd17996` | 29,489,152 | `912d8e52721e5f5927a73735d778c02ba904ef7169fa089e815c1d1c4e6f8d4a` |
| `gpui-drop-after.exe` | `f77d71a5` | 29,489,664 | `4adb3bc4b23f1ff19f0f2d1b5022ebb0cc31e86b5fcd3b0aa22dccc8fe938f8b` |

Both native builds passed:

```text
cargo +1.100.0 build --locked --offline --jobs 2 -p gpui --example rejected_nested_drop
```

The new example also passed Clippy with warnings denied, scoped rustfmt and whitespace checks:

```text
cargo +1.100.0 clippy --locked --offline --jobs 2 -p gpui --example rejected_nested_drop -- -D warnings
rustfmt +1.100.0 --edition 2024 --check crates/gpui/examples/rejected_nested_drop.rs
git diff --check
```

Earlier exact-candidate automated logs were re-read and their original SHA-256 hashes verified in this turn. These results were retained, not represented as newly rerun:

- Baseline plus the regression test, before the production fix: expected failure, no receiver instead of `[("parent", 17)]`.
- Candidate focused regression: 1 passed; all five named cases completed.
- Candidate GPUI library: 540 passed, 0 failed, 2 ignored.
- Candidate GPUI tests target Clippy with `-D warnings`: passed.
- Candidate scoped formatting and whitespace checks: passed in the preceding implementation turn.

Commands for those retained automated runs:

```text
cargo +1.100.0 test --locked --offline --jobs 2 -p gpui --lib --features test-support nested_drop -- --nocapture --test-threads=1
cargo +1.100.0 test --locked --offline --jobs 2 -p gpui --lib --features test-support -- --test-threads=2
cargo +1.100.0 clippy --locked --offline --jobs 2 -p gpui --tests --features test-support -- -D warnings
```

The [manifest](qa/rejected-nested-drop-20261209/manifest.json) records archived file hashes, original raw log hashes, source revisions, native observations, build provenance and scope. Archived text uses UTF-8 and LF; terminal blank lines in two retained test logs are normalized to one ending newline. Original CRLF logs remain on the Windows host, with their original hashes preserved. Executables and build caches are retained locally and are not committed.

### Execution limitations and recovered tool failures

The first native build attempt used a temporary `.cmd` compiler wrapper with a shared target directory. It failed on Windows' command-line limit. The successful builds removed that wrapper and used separate target directories. The failure log is retained; no dependency or engine change was needed.

An initial attempt to interleave a long drag and Escape through separate desktop calls did not deliver Escape because those calls failed. Readback showed a normally completed drop with no active drag. The qualified cancellation used a short interactive native-input script: it checked the exact executable hash and foreground PID, started the drag, captured the active state, sent Escape and released the button in a `finally` block. The screenshot, input receipt and helper source are preserved. The helper is tied to the observed fixture geometry; the manual steps above do not depend on it.

No macOS or Linux run, physical-trackpad behavior, spoken screen reader behavior, minimum Rust version, other DPI configuration, whole-workspace test run, or Retro Fetcher/Distro integration is claimed by this package.

## Review status and remaining human work

An independent read-only reviewer traced the complete affected drag lifecycle and reviewed the exact base/candidate, regression and release note. It found no candidate-introduced correctness, reliability, safety, performance or scope defect. The reviewer did not run tests or operate the desktop. Its [review record](qa/rejected-nested-drop-20261209/code-review.json) distinguishes this static review from native and log evidence.

The reviewer noticed an existing issue with repeated same-payload `on_drop` registrations on one element. That behavior predates this fix and remains outside this focused contribution. The once-only regression here concerns child-versus-parent delivery, not multiple matching registrations on the same element.

The controller self-reviewed the fix, example, recorded outcomes and package. Rust Coding Standards at `ad3eac4002dc3d512518582f5dd82dfeeae40b25` were consulted as advisory guidance; GPUI's own instructions remain authoritative. The example's weak callback capture, synthetic payload, state ownership, cancellation and truthful status were checked. The clean contribution checkout remained unchanged.

[Current GPUI contribution rules](https://github.com/zed-industries/gpui/blob/e5b86cda3cba1780d9a86321f6919a340e344a3a/CONTRIBUTING.md) require a human who understands the work, personal review, native manual testing, and human-led communication with maintainers. Agent-operated tests and reviews do not complete those personal requirements. No upstream issue, comment or PR was submitted for this fix during this preparation.

### Contributor notes — complete personally

- [ ] I read the current GPUI contribution rules and understand its AI policy.
- [ ] I reviewed the two-file contribution diff and can explain why a rejected drag must remain available while bubbling.
- [ ] I checked how accepting handlers stop propagation and how an unhandled mouse release ends the drag.
- [ ] I ran Before and After myself and recorded what I observed below.
- [ ] I reviewed the five regression cases, the required release note and the testing gaps.

Observations from Before:

Observations from After:

Anything confusing, unexpected, or still untested:

Personal review date and candidate revision:

The next upstream step remains a human decision and human-led communication under the repository's current rules. This file is supporting review material, not a ready-to-submit maintainer message.
