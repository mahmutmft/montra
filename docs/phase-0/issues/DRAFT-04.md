# DRAFT-04: [TASK] Compare Supabase job execution with Graphile Worker using failure scenarios

Status: proposed only; not a GitHub issue. Assignee: unassigned.
Phase: 1 gate. Suggested labels: `type:chore`, `priority:high`, `area:backend`, `status:blocked`.
Priority rationale: Foundational correctness, security, required automation/MCP, or a blocking product decision.

## Context

Cron and queue storage alone do not define reliable execution or recovery.

## Scope

Evaluate approved sandbox Cron/Queues/consumer behavior, retry limits, dead-letter handling, DST/catch-up, duration/CPU limits and cost; compare Graphile.

## Out of scope

Production scheduling, real transactions and adopting two schedulers without evidence.

## Implementation guidance

Requires separate sandbox/dependency approval. Model one logical due occurrence and a durable idempotent effect; test crash after commit before acknowledgement.

## Dependencies

DRAFT-01, DRAFT-02

Dependencies are proposed planning gates; `status:blocked` is suggested while prerequisites or approvals remain unresolved. Reassess at publication. This draft does not authorize its execution.

## Test plan

Kill consumer mid-flight, exceed a visibility window, inject HTTP failure and replay a due occurrence across DST.

## Acceptance criteria

- [ ] Work survives consumer failure and becomes visible after retry exhaustion.
- [ ] A repeated/crashed delivery produces one synthetic effect.
- [ ] A missed local occurrence catches up once; bounded batches respect measured limits.
- [ ] A documented comparison selects or defers an execution model using cost and recovery evidence.
