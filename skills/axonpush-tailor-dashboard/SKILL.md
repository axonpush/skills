---
name: axonpush-tailor-dashboard
description: Build or revise axonpush dashboards and alerts that fit this application. Reads the code and the fields its telemetry really carries (events_fields), writes SQL panels over spans, logs and events, tests each query, validates and saves the dashboard over MCP, and adds alert rules for errors, latency, cost, tool failures or refusals. Also tailors workspace activity views (entity directories, funnels, wait alerts). Use for "make me a dashboard of", "chart agent cost by model", "alert me when tool failures spike" or "make the axonpush dashboard fit my app".
---

# Tailor axonpush dashboards and alerts

A dashboard is a grid of panels; each panel is one SQL query over the organisation's spans, logs and events, drawn as a chart, a number, a table or a ranked list, sharing one time range and filters. Coding agents build them over MCP the same way the dashboard does.

Requires the axonpush MCP with telemetry already flowing (`axonpush-integrate`). Writing dashboards needs `dashboards:manage` on an API key (an owner or admin session works too); reading needs `observe:read` or `events:read`. Alert rules need `alerts:manage`.

## 1. Learn the data and the business

- `events_fields` lists the fields, types and sample values present in recent telemetry. `events_querySchema` describes the SQL tables and functions.
- `analytics_dimensions` and `analytics_dimensionValues` show the custom span attributes the app emits (customer, plan, region, feature and so on).
- `dashboards_list` and `dashboards_get` show what already exists; extend before duplicating.
- Read the code for what the business cares about: which agents and tools matter, which customers or tenants to split by, what cost or latency budget exists.

If a dimension the user wants is not on the spans yet, add it as a span attribute at the source (for example with the active OpenTelemetry span's `set_attribute`), then come back. Do not invent data.

## 2. Draft and test each panel

Write one query per panel and run it with `events_query` (or check syntax with `events_queryCheck`) before adding it. Rules from the spec:

- `type`: `line`, `area` or `bar` need a time series: `date_bin($__interval, _time)` first, an optional text series column, then numbers. `stat` shows the last column of the first row. `toplist` needs a label then a value (`ORDER BY 2 DESC LIMIT 10`). `heatmap` needs time bucket, numeric bucket and count. `table` takes any rows.
- The time window and the dashboard variables (`environment`, `service`) are applied for you; do not filter on them in SQL. Use `$__interval`, never a fixed bin width.
- `layout` is a 12-column grid (`x` 0 to 11, `w` 1 to 12, `x + w` at most 12, `h` 1 to 12); panels must not overlap. Up to 48 panels.
- `unit`: `none`, `count`, `percent`, `ms`, `s`, `bytes`, `usd` or `tokens`. Optional `stacked` and up to four `thresholds` (`ok`, `warning`, `critical`).

```json
{
  "title": "Agent health",
  "spec": {
    "version": 1,
    "timeRange": "24h",
    "variables": [{ "name": "environment" }, { "name": "service" }],
    "panels": [
      { "id": "runs", "title": "Agent runs", "type": "stat", "unit": "count",
        "layout": { "x": 0, "y": 0, "w": 3, "h": 2 },
        "query": "SELECT count(*) FROM spans WHERE kind = 'agent'" },
      { "id": "p95", "title": "p95 latency by operation", "type": "toplist", "unit": "ms",
        "layout": { "x": 3, "y": 0, "w": 9, "h": 4 },
        "query": "SELECT operation, percentile_cont(0.95) WITHIN GROUP (ORDER BY duration_ms) AS p95 FROM spans GROUP BY 1 ORDER BY p95 DESC LIMIT 10" }
    ]
  }
}
```

The table and column names above come from the docs example; confirm them against `events_fields` and `events_querySchema` for this organisation before relying on them.

## 3. Validate and save

`dashboards_validate` compiles every panel and checks the layout without saving, returning problems by path (`panels[2].query`). Then `dashboards_create` with `title`, optional `description` and `spec`; pass `environmentId` or `workspaceId` to pin it. To change one, `dashboards_get`, then `dashboards_update` with `expectedUpdatedAt` from that read so a concurrent edit returns 409 instead of being overwritten. Show the user the dashboard link. Delete (`dashboards_delete`) only when asked.

## 4. Alerts

Alert rules watch one metric over a recent window and email or call a webhook: `error_count`, `error_rate`, `latency_ms`, `cost_usd`, `tokens`, `tool_failure_rate`, `refusal_rate`, `score`, `outcome_failed`, `lifecycle_open`, `crash_free_rate`, `last_seen_age` (a service went quiet), `job_failures_in_a_row`, `new_issue_count` and `event_count` (events per hour), scoped by fields such as `service`, `model`, `release`, `toolName`, `agentName` and `environmentId` (an environment id, not a slug). Rules support a `warningThreshold`, anomaly mode and a no-data policy. Read the `alerts_create` tool schema for the exact fields, check `alerts_list` for an existing rule first, offer the ready-made rules from `alerts_starters_list` before writing one, and confirm the destination address or URL with the user before creating one. `alerts_occurrences` shows firing history. There is no built-in Slack or PagerDuty destination: point a webhook at the user's own endpoint.

## Workspace activity views

Entity directories, journeys, funnels and lifecycle ("open for more than a day") alerts come from a workspace spec, edited through a shared draft rather than SQL. See [workspace activity views](references/workspace-spec.md).

References: https://docs.axonpush.xyz/observe/dashboards/, https://docs.axonpush.xyz/observe/query/, https://docs.axonpush.xyz/observe/alerts/.
