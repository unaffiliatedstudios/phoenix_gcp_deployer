# Phoenix GCP Deployer handoff

**Baseline reviewed December 28, 2026** · [main at 64d19cd](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/commit/64d19cde76b055c51b7d0150d228e6ed2095c2e2)

Start with the [shared workflow](workstreams.md) and check GitHub for changes since this snapshot. Use the [architecture map](architecture.md) to trace code and the [decision log](decisions.md) for rationale.

## Landed on main

- [#3](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pull/3) hardened production HTTPS, browser headers and template selection.
- [#4](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pull/4) updated dependencies and addressed static analysis warnings.
- [#5](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pull/5) added existing PostgreSQL VM support. Preserve Cloud SQL defaults and the distinction between an unknown VM cost and zero.

## Where to resume

The next proposed slice is the [offline audit](roadmap.md). The prior prototype patch is external to this baseline. Its example and Mix task are absent here. If available, compare the patch with current code before reusing it, especially the README changes. The roadmap contains enough detail to start independently.

The proposed split gives Claude responsibility for the importer, report and tests. Codex reviews the [security boundaries](security.md), evidence gaps and provider regressions. Use synthetic staging data only. Production remains unassessed.

When this checkpoint changes, replace stale next steps with the new base, merged PRs, remaining risks and the next reproducible action.
