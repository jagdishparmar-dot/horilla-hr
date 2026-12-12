# Control ops enhancements (Must-have 3,4,7,8,9,10)

## Scope
- **MH3** Tenant health: richer checks + clear status chips (DB, backup age, jobs, mail seeded, storage, provisioner).
- **MH4** Bulk ops: migrate / seed email / backup all active+trialing (queued jobs, concurrency via existing provisioner).
- **MH7** Tenant billing actions: issue invoice, mark paid/past_due/void from tenant detail; trial/renewal summary.
- **MH8** Pagination + search: directory, audit, billing; tenant jobs already scoped.
- **MH9** Failed-job recovery: redacted error, next-step hints, retry where safe.
- **MH10** Backup SLA: last backup age on directory + detail; missing badge; force backup (existing enqueue).

## Non-goals
Custom domains, quota enforcement, impersonation, MFA, payment provider.
