# Security boundaries

## Development and review

- Use local development and test databases. Confirm their targets before running setup, migrations or tests.
- Use synthetic fixtures. Keep credentials, connection strings, secret values, private inventories, client identifiers, Terraform state and saved plans out of commits, PRs and logs. Review generated artifacts before sharing.
- Keep production HTTPS, the browser content security policy and CSRF protection intact. Test changes to these controls. Keep development routes confined to development.
- Treat repository metadata, form fields and inventory as untrusted. Validate each value for its output format. Exercise malformed names, quotes and newlines. Never execute uploaded templates or generated commands during review.

## Infrastructure

Work offline for the audit milestone. Obtain Cedric's explicit approval before contacting production or changing live resources, including IAM, secrets, database state, network rules and traffic. Identify the target, expected changes and rollback path first.

For the existing VM package, review the [operator steps](../README.md). Keep secret references separate from values. Check service identity, private routing, TLS verification and restore evidence independently. Reusing Cloud SQL state for the VM package could schedule deletions.

## Reporting

Distinguish observed failures from gaps in evidence. Report scope and observation time. Keep errors generic enough that invalid input cannot echo secrets. If a check is incomplete, identify the missing evidence. Never infer production status from staging.
