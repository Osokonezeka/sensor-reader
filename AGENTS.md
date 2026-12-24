# Agent guidelines

## Project overview

- `<language/runtime>` project for reading sensor data.
- Keep code simple, readable, and split into small modules.

## Workflow

1. Check `git status` before starting work. Do not overwrite uncommitted changes.
2. Create a feature branch from `main` instead of committing directly to `main`.
3. Implement only what the task asks for; avoid unrelated changes.
4. Run formatting, linting, and tests before reporting back.
5. Do not commit, push, or open a PR until approved.

## Conventions

- `<naming style, formatting tool, linter>`
- Do not commit secrets, credentials, build artifacts, or generated files.
- Keep sensor/hardware I/O separated from data processing logic so logic stays easy to test.

## Boundaries

- Do not force-push, push directly to `main`, or run `git reset --hard`.
- Do not add new dependencies without approval.
