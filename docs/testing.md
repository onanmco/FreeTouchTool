# Mandatory testing rules

A result is only as broad as the behavior observed. Read [how to collect evidence](testing-methodology.md) and the [audit of version 0.1.1](false-positive-investigation.md) before testing. The [research notes](research.md) explain why specific cases are included.

## Required sequence

1. Reproduce the reported problem. Save the original evidence even if later runs succeed. Describe the expected outcome and give every bug a permanent case in `Tests/catalog/<id>/`. Keep the role and instructions in `prompt.txt` and the checks in `expectations.txt`. Register it in `Tests/catalog.json`. Use user scenarios, without unit tests or test-driven development.
2. Change one behavior at a time. Test every code change before committing. After **every substantial change**, run **both** `make sanity` and `make regression`. Changes to action execution, gestures, settings, permissions, packaging, signing, the interface, observers, evidence rules or test tools all count.
3. Use the same candidate throughout. Run `make verify` and complete the computer-control and independent review steps below. Build success, a zero exit code or a signed bundle cannot certify a feature. If the binary or expectations change, keep the previous report and start a new run.
4. Have one agent perform the user tasks in the [test method](testing-methodology.md) with computer control or Skydive. A separate language model judges each criterion from the actual evidence. The developer investigates failures. Do not let the tester or developer approve their own work.
5. Reproduce, fix and rerun every failed case, then repeat both suites on the updated build. Keep commits focused. Document unresolved failures and blocks before any handoff. Do not describe a blocked fix as verified.

## Scope of each run

- **Sanity** covers a fresh launch, opening and reopening Settings, responsiveness, device start, access indication, mapping creation, edit, disable and persistence after restart, Settings safety, pause and resume, a direct minimize and a shortcut in a real target. Verify both the result and what remained unchanged.
- **Regression** covers every catalog entry, all previously reported bugs and the checks protecting the test method itself. Include long-running and recovery scenarios. Record every case even when only some steps are possible.
- **Verification** reconciles both suites with the evidence. Review all outcomes by case and build, including denied access, wrong targets and skipped runs. A missing agent review, incomplete evidence, stale artifact or unverified required outcome prevents a complete pass.

## Result rules

| Status | Minimum evidence |
| --- | --- |
| Passed | The independent judge confirms every required criterion with direct observations on this exact build. |
| Failed | An observed result contradicts a required criterion. A failure remains visible even if another part is blocked. |
| Blocked | A specific external condition, such as missing access or physical input, stopped verification. Record the last observed step. |
| Simulated only | A model or generated input exercised the behavior. Label the simulated portion and limit the claim accordingly. |
| Not tested | No sufficient run or independent review is available. |

Report counts by status and separate real from simulated coverage. A permission-denial message can pass a denial case while a separate success case remains blocked. A real Test Action check can prove action delivery while a physical swipe remains unverified. Never count an internal request, app success label, replay, different app bundle or absence of crashes alone as a successful action. Never relax a criterion to fit an observed result or omit a failed attempt.

## Safety

Work unattended with existing permissions. Keep the installed app, saved preferences and system settings intact. Use disposable targets only. Never approve an access prompt, reset privacy settings, enable login, put the Mac to sleep, close user work or ask the user to supply gestures. If a step needs intervention, mark that case blocked and continue with independent cases. Avoid screen captures containing user content. Keep raw evidence local and publish only redacted summaries.

## Run and review

Use a fresh profile once the installed copy is quit. To retest saved settings,
reuse the same profile identifier. These commands use the real candidate.

```sh
PROFILE=$(uuidgen)
open -n "$PWD/build/FreeTouchTool.app" --env FREETOUCH_PROFILE="$PROFILE" --args --settings
```

Run `make sanity`, `make regression`, then `make verify`. The last command runs
both parts again and returns status 2 for incomplete coverage. Each run saves
a separate folder under `build/verification/`. Read the two latest
`report.json` files and work through their outstanding cases using computer
control. Run the cases from the catalog, even if a previous build passed.
The separate reviewer should create a JSON file with the following fields.

- `tester` and `judge` identify the two agents.
- `runs` lists the matching sanity and regression folder names. Copy the
  executable digest `sha256` and the test definition digest `spec` from the reports.
- `cases` maps each case identifier to `status`, `observed` and `evidence`
  (a file path relative to the review). A passed action also needs a written
  `independent_outcome` describing the target change and the untouched control.

Run `make verify REVIEW=path/to/review.json` to attach the verdicts. It checks
the build and test definitions and writes new reviewed reports. It returns
a nonzero status while any required result remains unresolved. Treat this
as an evidence check. The reviewer must inspect the actual files and confirm
that each observation supports its verdict. Never fill in missing evidence
from what the code was intended to do.
