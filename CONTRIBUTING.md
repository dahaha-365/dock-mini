# Contributing

1. Read `AGENTS.md` and the relevant docs.
2. Open an issue or describe the problem and expected behavior.
3. Keep changes scoped and add tests.
4. Verify `swift build` and `swift test`.
5. Update `docs/implementation-status.md`.
6. Do not submit claims about privileged window operations without real-macOS verification.

## Commits

- Human commits may use any clear subject and do not need an agent marker.
- Codex-authored commits must use `<type>(<scope>): <subject>`, update `CHANGELOG.md` under `Unreleased`, and include the commit trailer `Agent: Codex`.
- The repository's `commit-msg` hook checks formatting and the staged changelog for commits carrying the Codex trailer. Commits without the trailer are treated as non-agent commits.
- Supported types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, and `revert`.
- Example:

  ```text
  fix(permissions): preserve local signing identity

  Agent: Codex
  ```

The hook is enabled by repository-local Git configuration (`core.hooksPath=.githooks`); run `git config core.hooksPath .githooks` if hooks are disabled in a fresh clone.
