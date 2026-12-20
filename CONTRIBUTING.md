# Contributing

Thanks for helping make cooking games easier to build on Roblox.

## Ways to help

- **Report a bug:** open an issue with what you did, what you expected and what happened. A small place file or snippet helps a lot.
- **Suggest a feature:** open an issue describing the game you're building and what's missing.
- **Add a step kind:** new mechanics (stirring, chopping to a rhythm, flipping) are the most wanted contributions. See [docs/cooking-steps.md](docs/cooking-steps.md).
- **Improve docs and examples:** if something confused you, it will confuse the next person too.

## Setup

```bash
aftman install   # rojo, wally, selene, stylua at the versions in aftman.toml
wally install
```

## Before opening a pull request

1. Keep shared modules pure: no Instances, no `wait`, no global state beyond registries.
2. Add or update specs in `tests/` for any behaviour change.
3. Format and lint:
   ```bash
   stylua src tests examples test-runner
   selene src tests examples test-runner
   ```
4. Run the tests: `rojo build test.project.json -o tests.rbxl`, open it and press Play.
5. Add a line to `CHANGELOG.md` under "Unreleased".

## Code style

- `--!strict` at the top of every module in `src`.
- Plain-English doc comments above public functions saying what they return.
- Inputs from clients are never trusted: validate types and score malformed input as 0.

## Conduct

Be kind and assume good intent. Harassment or discrimination of any kind isn't tolerated in issues, pull requests or discussions.
