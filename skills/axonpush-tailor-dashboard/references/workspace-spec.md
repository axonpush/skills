# Workspace activity views

A workspace's activity pages (entity directories, journeys, funnels, wait alerts) are generated from its spec: a per-installation data dictionary, entities, views, funnels and alerts. Tailoring them means editing that spec, not building widgets by hand. The dashboard editor and coding agents share one draft, so the user can watch and edit your changes. To set a workspace up from nothing, follow `axonpush-integrate`'s [business activity](../../axonpush-integrate/references/observability.md) reference.

## 1. Understand what exists

- `workspaces_list`, then `workspaces_describe`: a plain-language summary of the spec, any pending draft, the format reference, roles and the op catalogue with examples. Treat it as the reference.
- `workspaces_catalog`: events received with counts, refs, attribute keys seen (declared and undeclared) and which entities consume each. Unconsumed events and undeclared attributes are the usual gaps.
- `activity_views`, `activity_summary` and `activity_health` show what the current revision renders and how fresh it is. `templates_list` shows public and organisation-private templates for comparison.

Then read the code for the entities and their lifecycles, who acts next, what counts as success or an expected failure, and where people wait.

## 2. Edit the draft

1. `workspaces_draft` returns the draft and its `version`.
2. `workspaces_applyDraftOps` with `{"version": N, "ops": [...]}`. Ops are all or nothing; the response lists validation issues and the new version. On 409 the error body holds the current draft: re-read and reapply. Small batches are easier for the user to follow.
3. `workspaces_draftChanges` lists the changes against the active spec in plain language.

Ops: `workspace.update`; `attribute.add|update|remove`; `entity.add|update|remove`; `entity.field.add|remove` and `entity.profile.add|remove` (by attribute `key`); `event.add|update|remove` (by entity `type` and rule `match`); `funnel.*` and `alert.*` (by `name`); `view.*` (by view id in `name`).

Guidance:

- Give attributes roles: `state` drives funnels, KPIs and alerts; `outcome` (with `failure`, `expected`, `pending`) drives success rates; `duration` drives latency; `client`, `actor_side` and `connection` drive attribution; `next_actor` and `wait_reason` drive wait KPIs; `display_name`, `display_subtitle` and `avatar` label entities.
- Keep registration source, current state and freshness as separate attributes.
- Use `passive: true` for events that update an entity without counting as activity, `only` to restrict which fields an event writes, `erase: true` for deletion events and `label` for readable timeline titles.
- View types: `kpi`, `timeseries` (with `splitBy`), `breakdown`, `funnel` (with `splitBy` and `minCohort`), `latency`, `directory`, `health`, `rate`, `interval` and `graph`. Any view takes `exclude`.
- Funnels count distinct entities through ordered `stages` (`a|b` for alternatives), with optional `failure`, `splitBy` and `linkedTo`. Snapshots never count.
- Workspace alerts fire when entities stay in a `state`, or match a `filter`, longer than `afterSeconds`, with `minCount`, `cooldownSeconds` and `silent`.
- Mark personal attributes `personal: true` and explain them to the user. Mark tenant or company refs `scope: true` when access grants will need them.

If the evidence a view needs does not exist yet, add the attribute and the `observe` call at the source. Never fill views with synthetic activity.

## 3. Check, activate, verify

`workspaces_validate` checks a full spec without saving; `workspaces_preview` projects clearly synthetic sample observations through a spec without storing anything.

Show the user the `workspaces_draftChanges` output and activate only with their approval: in the dashboard, or `workspaces_activateDraft` (pass `version` to activate only if nobody edited since). Poll `workspaces_get` until `activeRevision` is the new one. `workspaces_revisions` lists earlier revisions; `workspaces_activate` with a previous revision and the current `generation` rolls back. `workspaces_discardDraft` drops an unwanted draft. Afterwards check `activity_views`, `activity_entities` and `activity_health`.

Publishing a template (`templates_publish`) is separate and only on request. Templates hold configuration only: no production ids, observations or personal data.

## Scopes

OAuth sessions act as the signed-in member; drafting and activation need an owner or admin. API keys need `observe:read` for reads, `workspaces:manage` for drafts, activation and access grants, `profiles:read` to see personal attributes unmasked and `templates:publish` to publish templates. A publish-only key from `workspaces_connect` cannot read or edit workspaces; never reuse it for authoring.
