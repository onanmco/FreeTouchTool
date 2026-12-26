# Repository Guidelines

## Coding Style

- Write functions that do one thing and are easy to test. Do not use object-oriented programming.
- Use only reputable, well-known third-party libraries with active maintenance and many GitHub stars.

## Testing

- Read and follow [the mandatory testing rules](docs/testing.md) and [the testing method](docs/testing-methodology.md) before making changes.
- After every substantial change, including to the test tools, run both `make sanity` and `make regression` on the same build. Run `make verify` and complete the independent user checks before reporting success.
- Verify outcomes in the target app. Logs, simulated gestures, separate test builds and an action request alone cannot prove delivery.
- Preserve failed evidence, report blocked checks and add a permanent regression case for every defect.

- Test every code change after implementation and before committing. Skip unit tests and test-driven development.
- Use artificial intelligence agents to test meaningful tasks as real users would.
- Give each test case its own folder with two text files. Define the user's role and tester instructions in `prompt.txt` and the acceptance criteria in `expectations.txt`.
- Have one agent use computer control or ChatGPT Skydive to perform the task and collect evidence, such as logs and screenshots. Have a separate language model judge whether the evidence meets each criterion.

## Git

- Use worktrees for parallel tasks when possible. Rebase instead of merging.
- Commit often. Keep each commit focused on one change and its message short.

## Communication

- Use simple, pre-intermediate English. Avoid jargon, figurative language, and abbreviations. Explain any exceptions immediately in parentheses.
- Keep responses brief and easy to scan. Use lists for multiple points.
