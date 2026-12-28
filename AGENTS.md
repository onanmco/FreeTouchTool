# Repository Guidelines

## Coding Style

- Write functions that do one thing and are easy to test. Do not use object-oriented programming.
- Use only reputable, well-known third-party libraries with active maintenance and many GitHub stars.

## Testing

- Follow the [testing guide](docs/testing.md). Run `make check` after each code change and before committing.
- Use Swift Testing for repeatable checks. Keep tests independent of personal settings, real time and physical input.
- Run `make verify` and pause for the user to complete the manual guide. Read `make report` when the user returns and address failures.
- Check actual effects in the target app. Missing access or physical input is blocked. Only a complete passing run on the same build counts.
- Preserve historical reports.

## Git

- Use worktrees for parallel tasks when possible. Rebase instead of merging.
- Commit often. Keep each commit focused on one change and its message short.

## Communication

- Use simple, pre-intermediate English. Avoid jargon, figurative language, and abbreviations. Explain any exceptions immediately in parentheses.
- Keep responses brief and easy to scan. Use lists for multiple points.
