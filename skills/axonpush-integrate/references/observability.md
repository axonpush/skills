# Business activity: workspaces, observe and identify

Traces show what an agent did. A workspace shows what happened to the business entities it worked on (tickets, orders, candidates, conversations), in the application's own vocabulary: each installation declares its own data dictionary, entities, views, funnels and alerts, and the app sends metadata-only observations with `observe` and profile traits with `identify`. Use this when the user wants entity directories, journeys, funnels or wait alerts; it is optional and separate from tracing. Templates (a support desk, a hiring room and so on) are starting points only.

Observations are metadata: opaque ids, bounded enum values, numbers, durations and timestamps. Never put prompts, model output, message bodies, tool arguments or results, documents, credentials, full URLs or raw exception text in an observation. That content belongs on traces. Personal values go only in attributes declared `personal: true`.

## 1. Pick the workspace

Call `workspaces_list`. Dashboard onboarding may already have created a pending workspace for the app; adopt it. Otherwise find the app with `apps_list` (or `apps_create`) and call `workspaces_create` with `{"appId": "...", "spec": {"name": "..."}}`. A blank spec leaves the workspace pending with the spec in the shared draft. `templates_list` returns public and organisation-private templates; offer one only when it fits the domain.

## 2. Read the evidence and the code

`workspaces_describe` returns a plain-language summary, the setup steps, the spec and observation format, attribute roles and the draft op catalogue with examples. Follow it over this file where they differ. `workspaces_schema` returns the JSON Schema. `workspaces_catalog` shows what the app already sends: event names with counts, refs, attribute keys seen (declared and undeclared) and which entities consume each event.

In the code, look for the things worth tracking and their stable ids, committed state transitions and where they happen, waits on a person or another party, who acts on each side, and any attribute that identifies a person.

## 3. Build the spec in the shared draft

The draft is shared with the dashboard editor, so the user can watch it and edit it too. Never rewrite it blindly.

1. `workspaces_draft` reads the draft and its `version`.
2. `workspaces_applyDraftOps` with `{"version": N, "ops": [...]}`. Ops apply in order, all or nothing; the response has the new version and validation issues. On 409 the error body holds the current draft: re-read and reapply. `workspaces_replaceDraft` replaces the whole spec with the same check.
3. `workspaces_draftChanges` lists the changes against the active spec in plain language.

The spec has `attributes` (the data dictionary: `key`, `type` of `text`, `number`, `duration`, `time`, `enum`, `ref` or `bool`, optional `role`, `personal`, `values`, `scope`), `entities` (fields, profile keys, terminal states and event rules with `match`, `set`, `only`, `passive`, `erase`, `label`), `views`, `funnels` and `alerts`. Give attributes roles (`state`, `outcome`, `duration`, `client`, `actor_side`, `next_actor`, `wait_reason`, `display_name` and the rest) so the generic views can read them. Explain every `personal: true` attribute to the user before activation; personal values are masked unless the reader is an owner or admin or holds `profiles:read`. Mark a tenant or company ref `scope: true` if access grants will need it. `axonpush-tailor-dashboard` covers spec design in more detail.

## 4. Activate and connect

Ask the user to review and activate in the dashboard, or call `workspaces_activateDraft` if they approve in chat. It saves an immutable revision and rebuilds projections in the background; poll `workspaces_get` until `activeRevision` matches.

`workspaces_connect` with an explicit `environment` and a `purpose` such as `web` or `worker` returns a publish-only key (through a one-time claim link the signed-in user opens) and an `env` map including `AXONPUSH_WORKSPACE_ID`. Never overwrite working configuration with the placeholder values, print the key or rotate it without the user asking.

## 5. Instrument

```python
import os
from axonpush import AxonPush

axonpush = AxonPush()  # AXONPUSH_API_KEY, AXONPUSH_BASE_URL, AXONPUSH_ENVIRONMENT
WORKSPACE = os.environ["AXONPUSH_WORKSPACE_ID"]

axonpush.observe(WORKSPACE, "ticket.solved", refs={"ticket": ticket.id}, attributes={"status": "solved"})
axonpush.identify(WORKSPACE, "customer", customer.id, {"display_name": customer.name})
```

```ts
import { AxonPush } from "@axonpush/sdk";

const axonpush = new AxonPush();
const workspace = process.env.AXONPUSH_WORKSPACE_ID!;

await axonpush.observe(workspace, { event: "ticket.solved", refs: { ticket: ticket.id }, attributes: { status: "solved" } });
await axonpush.identify(workspace, { entity: "customer", id: customer.id, traits: { display_name: customer.name } });
```

.NET has contract-generated resources on `AxonPushClient`: `client.Observations.AcceptAsync(workspaceId, body)` and `client.Activity.IdentifyAsync(workspaceId, body)`; inside `client.BeginContext(...)`, the context's `ObserveAsync` binds the request's workspace and subjects.

`observe` fills `schema_version`, a UUID `source_event_id`, `occurred_at` and the bound trace id when absent. Pass a stable `source_event_id` when a transition can be retried and the original `occurred_at` when sending late. `snapshot=True` (`snapshot: true`) seeds current state without counting as activity. `observe_many` (or an array in TypeScript) sends batches of 100. `identify` merges traits limited to the entity's `profile` keys; `None`/`null` deletes one. `group` is the same call for company-like entities. Undeclared attribute keys are dropped and listed in the report's `dropped`. Without the SDK, post to `POST /workspaces/{workspaceId}/observations`.

Emit after the source transaction commits, never inside it, and never let a failed send change the response. For must-not-lose transitions, send from an outbox or background worker. Customer attribution for requests and queued jobs uses `with_context` / `withContext` / `BeginContext`; see https://docs.axonpush.xyz/customer-attribution/.

## 6. Verify

Send one observation, then confirm it in `workspaces_catalog` and in `activity_entities` or `activity_timeline` (filter `ref=type:id`). `observations_receipt` reports storage and projection separately: an accepted request is not proof of projection. `activity_health` shows freshness and undeclared attributes. Report each boundary as `verified`, `wired but unverified` or `gap`, with the workspace, active revision, environment and any personal attributes the user acknowledged.
