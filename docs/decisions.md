# Engineering decisions

Record the reason and consequence of a decision here when behavior changes. Link the implementing PR and mark replaced decisions as superseded. Cedric resolves open architecture questions.

## Bundled templates only — adopted in [#3](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pull/3)

EEx can execute code. Compile known templates from the repository and select them by exact name. A new template requires an explicit engine entry and tests for permitted and rejected names. Validate interpolated values separately.

## Existing PostgreSQL VM — adopted in [#5](https://github.com/unaffiliatedstudios/phoenix_gcp_deployer/pull/5)

Preserve Cloud SQL as the default for existing deployments. A customer who already runs PostgreSQL can select Compute Engine without transferring ownership of that VM to Terraform. Use fresh state and a new service name for that package.

An absent VM estimate means the displayed amount is a subtotal. An explicit zero is a supplied estimate. Preserve that distinction across input parsing, storage, calculation and display.

## Offline audit first — proposed

Use a local synthetic inventory to test findings before designing cloud access. Keep observed facts separate from proposed wizard settings so missing evidence cannot improve a score. See the [acceptance cases](roadmap.md). Live collection and remediation require separate decisions.
