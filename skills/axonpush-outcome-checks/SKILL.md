---
name: axonpush-outcome-checks
description: Add an axonpush outcome check, which compares what an AI agent claims it did (a refund issued, a booking made, a ticket closed) with the record the user's own system holds, and alerts on a mismatch. Writes the workflow contract, generates typed hooks, tests fixtures with the local verifier, connects a runtime and previews and applies a deployment over MCP. Use when the user asks to verify agent outcomes, catch claimed-but-missing results or reconcile an agent against a system of record. Set up tracing first with axonpush-integrate.
---

# Add an outcome check

An agent saying it refunded someone is a claim. An outcome check describes what a run must produce and where to confirm it; the user's runtime publishes facts, including what its own adapter reads back from the system that holds the record, and axonpush evaluates those facts against a contract kept in Git. Cases come out **confirmed**, **not completed** or **can't be confirmed**, and each links to the traces of the runs behind it. In the API, the CLI and the MCP tools these checks are called workflows.

axonpush has no built-in connectors to payment, CRM or booking systems. The user's code reads them with its own credentials. axonpush never executes or retries the business action itself, and neither should you while setting this up.

Tracing comes first: if runs are not traced yet, start with `axonpush-integrate`. Work in a development environment and one deployment until the user asks for more.

## 1. Discover

Resolve the workspace with `workspaces_list` and an explicit development environment with `environments_list`. Call `workflows_describe` with `workspaceId` and `environment`. It is read-only and returns structured discovery questions, the exact tool sequence, completion criteria, the compiler version and a synthetic contract and fixture. Follow it over this file where they differ. Read existing definitions first (`workflows_definitions`, `workflows_deployments`).

Infer what you can from the code, then ask at most two unanswered questions at a time:

- Which commitment should be checked first (the claim the agent makes)?
- Which authoritative record proves it, and can the customer's code read it?
- Which stable request or case id joins attempts, retries and records? (Not the user id.)
- What deadline and grace make a missing record meaningful, and how is reconciliation coverage reported?
- YAML, Zod 4 or Effect Schema 4 for authoring, matching the codebase?

A transcript or a successful tool call does not establish that a record exists. Prefer opaque ids and bounded fields; keep raw conversations and unnecessary personal data out of facts.

## 2. Write and test the contract locally

The CLI ships inside the SDKs: `axonpush workflow ...` (Python `axonpush`, or `npx axonpush workflow ...` with `@axonpush/sdk`). It needs no key and no network.

```bash
axonpush workflow init --file refund.yaml          # or: --template booking-reschedule --out booking
axonpush workflow validate --file refund.yaml
axonpush workflow generate --file refund.yaml --language python --out generated/refund   # or typescript
axonpush workflow test --file refund.yaml --fixture satisfied.json
axonpush workflow test --file refund.yaml --fixture missing.json
axonpush workflow test --file refund.yaml --fixture unavailable.json
```

Zod and Effect contracts use `@axonpush/sdk/workflow/zod` and `@axonpush/sdk/workflow/effect` and compile through the same Go verifier; never replace it with an LLM judgement. Commit the contract and generated hooks, and keep user-owned adapter code intact on regeneration. `workflows_compile` and `workflows_simulate` (with an explicit input clock) check the same contract against server semantics without saving anything.

## 3. Connect the runtime

The runtime is the user's process that publishes facts and, for contracts with actions, runs handlers. Call `workspaces_connect` with `environment`, `purpose: "workflow_runtime"`, `workflow` (the contract's name), every evidence source in `sources` and every action handler in `handlers`. The key gets `events:publish`, plus `workflows:execute` when there are handlers, and the result carries `workflowRuntime.id` (`AXONPUSH_WORKFLOW_RUNTIME_ID` in `env`).

Over MCP the key comes back only as a one-time `claim` link. Ask the signed-in user to open it and save `AXONPUSH_API_KEY` in the git-ignored env file. Never print keys, overwrite working configuration with placeholders or rotate without the user asking. If sources or handlers change later, reconnect with `rotate: true`, which revokes the old key.

## 4. Preview, then apply

`workflows_previewDeployment` compiles the contract and reports `semantic_changed`, `current_version_id`, `required_sources`, `required_handlers`, `compatible_runtime_ids` and `warnings`. It writes nothing. Show it to the user. Only after they approve, call `workflows_applyDeployment` with the `source`, the `runtime_id` and `expected_active_version_id` from the preview; it publishes, activates and binds the sources to the runtime's key in one step. Existing cases keep the version they started on. Production deployments need the user's explicit instruction.

The granular tools still exist for review and repair: `workflows_diff`, `workflows_publish`, `workflows_activate`, `workflows_activation`, `workflows_registerSource` (with `publisher: "key:<publishKey.id>"`) and `workflows_sources`.

`workflows_deployment` reports `status` (`ready`, `degraded`, `not_ready`) with `problems`, source bindings, the runtime's `last_seen_at` and `recent_results`. Ready means configured, not verified.

## 5. Publish facts and inspect a case

Implement fact publication in the runtime after the source transaction commits, with stable fact ids and explicit reconciliation checkpoints so a missing record can be told apart from a source that was not checked. Distinguish absent records, mismatches and lookup failures. Python uses the generated hooks or `WorkflowWorker` (`axonpush.workflow_worker`); TypeScript uses the generated hooks or `WorkflowRuntime` (`@axonpush/sdk/workflow`); .NET uses `client.Workflows`. An OAuth MCP session publishes as the user, not as the runtime key, so `workflows_facts` from MCP needs a source bound to that caller; real facts come from the runtime.

Run one controlled development case, wait for processing, then read `workflows_case` (or `workflows_cases`). Require a case that is no longer processing, with at least one evaluated requirement and an explanation. Link it to its traces.

None of these prove an outcome on their own: a registered source, a ready deployment, a `stored` fact receipt, an approved action or a worker's `executed` receipt. Only an evaluated case does. Acknowledging a finding does not satisfy it, and late evidence does not erase a recorded miss.

## Actions

When a contract declares actions, `workflows_actions` lists the eligible ones for a case and `workflows_proposeAction` (with a stable request id and a `workflows:propose` credential, separate from the runtime key) submits one. Gated actions wait in **Needs attention** for a person; the runtime claims approved work, executes it with its `workflows:execute` key and reports a receipt plus an independent lookup. Try it with `axonpush workflow init --template booking-reschedule --out booking` and `axonpush workflow action-test --file booking/workflow.yaml --fixture booking/review.json`. See https://docs.axonpush.xyz/workflows-actions/.

## Report

List changed files, local test results, workspace and environment, the applied version and runtime id, the source bindings and each boundary as `verified` (an evaluated case), `wired but unverified` or `blocked`. Label synthetic cases. Do not commit, deploy to production or contact anyone unless the user asked.

References: https://docs.axonpush.xyz/workflows/, https://docs.axonpush.xyz/workflows-quickstart/, https://docs.axonpush.xyz/workflows-runtime/, https://docs.axonpush.xyz/workflows-contracts/.
