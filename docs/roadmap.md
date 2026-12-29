# Roadmap

## Next proposed PR — offline staging audit

Build a local Mix task that reads a synthetic versioned JSON inventory and writes Markdown to stdout. The target invocation after compilation is `mix gcp.audit --inventory examples/staging.json`. It should run without a GCP session, Phoenix server or database.

1. Define a small version 1 fixture with project alias, region, environment, observation time and evidence per source. Reject malformed input, unsupported versions and files of 1 MiB or larger with a safe error.
2. Evaluate rules independently of rendering. Give each finding a scope, status, severity where applicable, supporting evidence and next action.
3. Render deterministic Markdown. A valid report with adverse findings can still exit successfully. Input errors should exit unsuccessfully. Test both paths and ensure rejected values never leak.
4. Document the example, add focused ExUnit coverage and rerun the existing wizard tests for both providers.

### Acceptance cases

| Synthetic evidence | Expected interpretation |
| --- | --- |
| Shared runtime identity with Editor and project-wide secret access | Flag broad access and identify its scope. |
| No direct project grants, inherited grants unavailable | Limit the conclusion to direct grants. Mark inherited access unknown. |
| Old revision with default identity and zero traffic | Flag rollback risk separately from active traffic. |
| Targeted deny removed while a broader internal allow remains | Reevaluate exposure by port and priority. State any gaps in policy visibility. |
| Server supports TLS but observed sessions are plaintext | Flag the sessions. Leave client certificate verification unknown without evidence. |
| Snapshot ready without a restore test | Record snapshot availability and unverified recovery separately. |
| Source missing or access denied | Report unknown and explain why. |

## Later proposals

After reviewing the report with Cedric, decide whether to add a read-only collector and which permissions each source needs. Consider a LiveView report viewer once the inventory format stabilizes. Keep automatic remediation outside the first release of the audit.
