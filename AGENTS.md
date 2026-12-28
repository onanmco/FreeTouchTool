# Repository Guidelines

## Coding Style

- Write functions that do one thing and are easy to test. Do not use object-oriented programming.
- Use only reputable, well-known third-party libraries with active maintenance and many GitHub stars.

## Testing

- Follow [the four core checks](docs/testing.md). Run `make check` after changes and observe the relevant user tasks on the same build.
- Verify the effect in the target app. Record unavailable permissions or physical input as blocked. Keep checks short and functional.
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
