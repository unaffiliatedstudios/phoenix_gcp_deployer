# Working in parallel

Use [open PRs](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pulls) and [issues](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/issues) for active assignments. A branch-local edit to this page is invisible to the other agent until shared.

| Work | Default lead | Cross-review |
| --- | --- | --- |
| Architecture, security, infrastructure analysis and cost modeling | Codex | Claude checks feasibility and regressions |
| Phoenix, LiveView, templates, tests and refactoring | Claude | Codex checks behavior and security |

Cedric can swap roles and makes the final architecture and merge decisions. A suggested lead does not mean work has started.

## Before editing

1. Read the [handoff](handoff.md) and [decisions](decisions.md). Check the current base, working tree and open PRs for overlap.
2. Record the agreed owner, branch, scope, shared files and reviewer in the assigned issue or draft PR. If there is no shared ticket, give Cedric that information for the other session.
3. Use separate branches from current `main` and separate checkouts or worktrees for concurrent edits. Coordinate changes to the same files, especially migrations, templates and `mix.lock`. Agree on the interface before splitting dependent work.

## Verification

For code changes, confirm local database settings first. On a fresh checkout, `mix setup` installs dependencies, prepares the development database and builds assets. The test alias creates and migrates the test database. Run focused tests first, then the shared checks below.

```sh
mix format --check-formatted
mix compile --warnings-as-errors
mix ecto.migrate
mix test
mix credo --strict
mix sobelow --config
mix deps.audit
mix hex.audit
git diff --check
```

For documentation-only changes, check links, referenced paths, command accuracy and whitespace. Report what ran, failures and skipped checks with reasons. A missing tool or unavailable advisory service leaves its check unverified.

## Handoff and review

Update affected docs with significant changes. Put transient details in the PR using this outline.

```text
Owner / reviewer / branch / base
Scope and files touched
Behavior and decisions
Checks run, results and gaps
Open questions and next action
```

The second agent reviews the diff against the base and calls out regressions with file references. Resolve findings on the owning branch. Leave the merge to Cedric unless he delegates it.
