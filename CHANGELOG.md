# Changelog

All notable changes to this plugin are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project
adheres to [SemVer](https://semver.org/).

## [Unreleased]

## [0.0.13] – 2026-12-31

### Added

- `plugin.json` and `mcp.json` at the root, for GitHub Copilot and other clients
  that follow the Agent Plugins format.
- `gemini-extension.json`, so Gemini CLI can install the skills and MCP server.
- `assets/icon.png`.

## [0.0.12] – 2026-12-31

### Added

- The plugin connects the axonpush MCP server by itself (`.mcp.json`).

### Changed

- The plugin has an icon and a privacy link.
- `axonpush-investigate` starts a run with `traces_explain`, which gives the
  failed step and its cause in one short answer.
- `axonpush-datasets` is now `axonpush-exports`: choose runs from traces and
  export them, without a separate dataset step.
- `axonpush-investigate` starts from `home_get` and `find_by_id`, and covers
  background jobs and services that stopped sending.
- `axonpush-tailor-dashboard` lists the new alert metrics and starter rules.

### Fixed

- The plugin manifest passes validation: `repository` is now a plain address.

### Removed

- `axonpush-compliance`, and mentions of cron check-ins, evaluators, prompts,
  experiments and annotation queues, which axonpush no longer has.

## [0.0.11] – 2026-12-14

### Changed

- Repositioned the plugin around AI agent tracing and LLM observability on
  OpenTelemetry. `axonpush-integrate` now detects the stack, wires a framework
  integration, the SDK telemetry module or a stock OTLP exporter, gets a key
  through a claim link and verifies the first trace with `traces_list` and
  `spans_list`. Business activity (`observe`/`identify`) moved to an optional
  reference.
- Workflow verification became the separate `axonpush-outcome-checks` skill,
  following the current flow: local `axonpush workflow` tests,
  `workspaces_connect` with a workflow runtime, `workflows_previewDeployment`
  and `workflows_applyDeployment`, then an evaluated case.
- `axonpush-tailor-dashboard` builds SQL panel dashboards (`events_fields`,
  `events_query`, `dashboards_validate`, `dashboards_create`) and alert rules;
  workspace activity views moved to a reference.
- `axonpush-investigate` uses the current MCP tools (`spans_list`,
  `insights_*`, `events_query`, `traces_related`, `traces_causality`,
  `conversations_get`, `ingest_outcomes`).
- `custom` and `ts-custom` trace custom agent loops with the SDK telemetry
  modules (`genai_span` / `genaiSpan`) and `events.publish` with `agent_name`.
- `otel-python`, `otel-ts` and `dotnet-otel` recommend the SDK telemetry
  modules or the stock OTLP exporter over the legacy span exporter, and
  document current OTLP routing (default `otlp-traces` / `otlp-logs` channels,
  no 400 for keys without an app).
- Fixed wrong APIs in `loguru` (`create_axonpush_loguru_sink`), `structlog`
  (`axonpush_structlog_processor`), `pino` (`createAxonPushPinoStream`),
  `winston` (`createAxonPushWinstonTransport`) and `console`
  (`setupConsoleCapture`).
- `ts-mastra` uses `AxonPushMastraExporter` with Mastra 1.x observability.
  `ts-openai-agents` attaches hooks through `Runner` events and
  `ts-google-adk` maps the callbacks onto `LlmAgent`'s callback options, both
  checked against the current framework types.
- `dotnet-semantic-kernel` dropped the removed `enableSensitiveData` option.
- Dropped `AXONPUSH_TENANT_ID` from setup: API keys name their organisation.
  Documented the default app, channel and environments.
- Sentry coverage now lists spans, logs, crons, sessions and feedback, with
  replays and profiles unsupported.

### Added

- `axonpush-datasets`: curate traced runs with `datasets_addFromSpans` and hand
  off to the dataset export wizard.
- `print-capture`, `dotnet-logging` (`ILogger` provider) and `dotnet-agents`
  (`client.Agents`).
- `go`: the Go SDK (agent runs, `log/slog` handler, OpenTelemetry GenAI spans
  through the `otel` module, typed errors). `detect.sh` recognises `go.mod`.
- `helpers/api.sh` gained `list-traces`; `publish-event` falls back to the
  default channel.

### Fixed

- `helpers/login.sh` sends a random `state` and rejects callbacks without it.
- `helpers/api.sh` no longer requires a tenant id or a five-character name.
- `helpers/detect.sh` detects .NET projects, `@google/adk` and Python
  OpenTelemetry under the right skill names, and stops guessing Python for
  empty directories.

### Removed

- Remaining LLM gateway and workflow-verification-first guidance, and the
  fetch of SDK READMEs from the `master` branch.

## [0.0.10] – 2026-11-23

### Changed

- Made integration workflow-first: discovery questions, deterministic local tests,
  explicit definition activation, evidence-source binding and evaluated cases.
- Preserved business-observability setup as a linked reference, including Nova.
- Corrected delegated credentials to use user-opened claim links and intentional
  key rotation; stopped automatic authorization retry loops in setup guidance.
- Updated marketplace descriptions. These changes are prepared locally and do
  not imply a marketplace listing, hosted server deployment or SDK publication.

## [0.0.9] – 2026-10-05

### Changed

- Realigned the plugin to agent operations observability: passive and
  metadata-only, nothing in the request path.
- `axonpush-integrate` now follows the MCP onboarding flow: connect the
  axonpush MCP over OAuth, read `workspaces_describe` and `workspaces_catalog`,
  build the spec in the shared draft with version-checked
  `workspaces_applyDraftOps`, activate, then `workspaces_connect` for a
  publish-only key and the app's env, and wire `observe`/`identify` plus OTLP,
  framework or Sentry telemetry.
- `axonpush-tailor-dashboard` edits the workspace spec (attributes, entities,
  views, funnels, alerts) through the shared draft instead of authoring widget
  dashboards.
- `custom` and `ts-custom` send business observations and profile traits with
  `observe` and `identify`.
- `sentry` uses the `SENTRY_DSN` returned by `workspaces_connect`.
- `axonpush-investigate` can follow a stuck entity through the workspace
  timeline, incidents and health.
- Framework skills read the `axonpush/sdks` monorepo READMEs and install the
  published packages.
- `api.sh` uses the current app, channel and event routes.

### Removed

- `gateway` sub-skill, with moderation and spend-policy guidance.

## [0.0.8] – 2026-09-26

### Added

- New `sentry` sub-skill: points an existing Sentry SDK's DSN at axonpush
  (`https://<key>@host/<channelId>`) so exceptions, issues, transactions, and
  logs land on the same trace as gateway and OTLP telemetry, with the
  environment-slug trap and the honest limitation that session replay and
  profiling are dropped as not-mapped.
- `axonpush-integrate` is now a three-pillar orchestrator (gateway, OTel,
  Sentry) with a monorepo inventory step, a per-call-site pillar decision,
  per-pillar verification, a correlation check, and a coverage summary.
- `detect.sh` now emits `providers[]` (raw provider clients that are gateway
  candidates) and `errorTracking[]` (Sentry), so the gateway and Sentry pillars
  surface automatically.

### Changed

- `gateway` sub-skill: corrected the OpenAI base URL to `/gw/openai/v1` (the
  `/v1` is required, the previous `/gw/openai` 404s upstream), and added
  call-site coverage, an Azure/Bedrock caveat, and a correlation note.
- `otel-python` and `otel-ts`: install from the published `axonpush` /
  `@axonpush/sdk` packages instead of the archived SDK repos, lead with the
  zero-code stock-OTLP path, keep `AxonPushSpanExporter` for agent attributes,
  and add a trace-correlation note.

## [0.0.7] – 2026-09-21

### Added

- New `axonpush-tailor-dashboard` skill: scans the project's backend to find
  the business dimensions it emits, discovers what is already flowing via the
  axonpush MCP (`analytics_dimensions`), stamps any high-value gaps as span
  attributes (axonpush turns every attribute into a discoverable dimension you
  can break down, trend, and filter by), and authors a dashboard tailored to
  the project — saved over MCP as a JSON widget spec and rendered generically in
  the dashboard. The `axonpush-integrate` orchestrator gained an optional Step 8
  that offers this once telemetry is flowing. The emit mechanism lives only in
  this skill; the framework sub-skills stay focused on wiring telemetry.

## [0.0.6] – 2026-09-16

### Changed

- Cost governance is now described as spend policies (scope x window x
  threshold ladder) instead of cost caps or budgets, across the README,
  the `gateway` sub-skill, the `axonpush-integrate` orchestrator, and the
  plugin description. A spend policy targets a scope (app, env, model,
  provider, api-key, user, or tag), a window (daily, weekly, monthly, or
  cumulative), and a USD limit, then climbs a ladder of rungs where each
  rung maps a threshold percent to an action (notify, block, or fallback
  to a cheaper model); blocks can be soft or hard. Spend policies, like
  moderation rules, are dashboard-authored and not wired by these skills.

## [0.0.5] – 2026-09-16

### Added

- New `gateway` sub-skill: the zero-instrumentation path. It routes a
  project's OpenAI or Anthropic traffic through the axonpush gateway
  (`/gw/openai` or `/gw/anthropic`) by changing one `base_url` and adding
  an `x-axonpush-api-key` header. No SDK, callback handler, or framework
  wrapper is added. Every call, including tool calls and agent handoffs,
  is captured as a queryable span. Ships Python and TypeScript reference
  snippets for both the OpenAI and Anthropic SDKs.
- `axonpush-integrate` orchestrator now treats the gateway as a first
  integration family and recommends it ahead of framework sub-skills when
  a provider client (or a framework that exposes the provider `base_url`)
  is detected. Step 2 recommendation and default-selection logic, and
  Step 6 delegation, updated to pass the gateway sub-skill the provider
  and `AXONPUSH_API_KEY` instead of channel ids.

### Changed

- Repositioning across the README and orchestrator: axonpush is agent
  observability plus control with zero instrumentation. The docs now lead
  with the gateway and document the capabilities it unlocks: tool-call and
  handoff observability (spans with tool name, arguments, outcome;
  analytics by agent and by tool; agent, tool, and semantic-kind filters),
  inline moderation and enforcement (block, redact, or flag on the
  request, the response, or a specific tool call, before it executes),
  hard per-key and per-app cost caps that block pre-spend, and an
  immutable, queryable audit trail shaped for DORA, EU AI Act, and
  SR 11-7 reviews. Moderation rules and cost caps are noted as
  dashboard-authored, not wired by these skills.

## [0.0.4] – 2026-05-04

### Changed

- Renamed the marketplace from `axonpush` to `axonpush-plugins`. The
  marketplace and the plugin it lists used to share the same name,
  which made the install command read `/plugin install axonpush@axonpush`
  — technically valid, visually confusing, and bit awkward if/when a
  second plugin lands in the same catalog. The install command now
  reads `/plugin install axonpush@axonpush-plugins`. `/plugin
  marketplace add axonpush/skills` is unchanged (that points to the
  GitHub repo, not the marketplace `name`).
- Removed the duplicate `version` field from the `marketplace.json`
  plugin entry. Per Claude Code's docs, `plugin.json` `version` always
  silently wins when both are set, which means a stale duplicate in
  `marketplace.json` can mask the real version. Single source of truth
  is now `plugin.json`.

### Fixed

- README install snippet replaced with the canonical two-step Claude
  Code flow (`/plugin marketplace add axonpush/skills` then `/plugin
  install axonpush@axonpush-plugins`). The previous one-liner shorthand
  isn't part of Claude Code's plugin syntax.

## [0.0.3] – 2026-05-04

### Fixed

- `langchain` sub-skill now writes a per-call `axonpush_handler()`
  factory that pulls the active OpenTelemetry span's `trace_id` (when
  present) and binds the `AxonPushCallbackHandler` to it. The previous
  module-level handler captured the trace_id of process startup, which
  meant agent events never shared a trace with the FastAPI / Flask /
  Django HTTP span the request lived inside. Cross-source correlation
  in the AxonPush dashboard waterfall now just works when the
  `otel-python` skill is installed alongside `langchain`.
- `langchain` skill explicitly documents the per-call factory
  invariant (`axonpush_handler()` not `axonpush_handler`) so the AI
  agent rendering the integration doesn't pin to a single (invalid)
  trace_id forever.

### Documented

- `otel-python` skill: new "Common Pitfalls" section calling out
  AxonPush environment-slug validation (the server rejects publishes
  whose env slug isn't registered for the tenant; SDK >= 0.0.12 logs
  this at ERROR — old SDKs fail silently) and the now-resolved httpx
  self-instrumentation amplification loop (no
  `OTEL_PYTHON_HTTPX_EXCLUDED_URLS` workaround needed for SDK >= 0.0.12).

## [0.0.2] – 2026-05-03

### Added

- Multi-select integrations in `axonpush-integrate`: pick any combination
  of agent frameworks AND log forwarders in one run (e.g. `langchain` +
  `deepagents` + `logging` for a Django + DeepAgents stack).
- 6 new log-forwarder sub-skills, individually invocable:
  - `logging` (Python stdlib, also covers Django dict-config)
  - `loguru`, `structlog` (Python)
  - `pino`, `winston`, `console` (TypeScript / Node)
- Multi-channel creation: orchestrator suggests channels per integration
  type (`agent-events`, `app-logs`, `otel-traces`, `webhooks-in`) and
  loops through `api.sh create-channel` for each one the user picks.
  Primary channel is exposed via `AXONPUSH_CHANNEL_ID`; the full set
  via `AXONPUSH_CHANNELS=name1:id1,name2:id2,...`.
- `api.sh publish-event <channelId> <identifier> <payloadJSON>` and
  `api.sh list-events <channelId> [limit]` for end-to-end verification.
- New Step 7 in `axonpush-integrate`: publishes a real test event via
  the API and polls `list-events` to confirm receipt before declaring
  success — surfaces credential / quota issues immediately.

### Fixed

- `api.sh create-channel` was passing `appId` as a JSON number, but the
  backend DTO requires a string — silent 400. Now uses `--arg`.
- `api.sh list-app` was matching `(.id|tonumber) == $id` but app ids
  are UUID strings — match always failed. Now compares strings against
  both `.id` and `.appId`, then re-fetches via `GET /apps/<id>` so the
  returned object includes the `channels[]` array.
- Validate app + channel name length (≥5 chars) in `api.sh` before
  hitting the API. Backend `MinLength(5)` would otherwise return a
  cryptic 400 with no actionable hint.

## [0.0.1] – 2026-05-03

### Added

- Orchestrator skill `axonpush-integrate` that detects the host project's
  language and AI framework, signs the user in (browser flow or manual API
  key), creates an AxonPush app and channel, writes credentials to `.env`,
  and delegates to the matching framework sub-skill.
- 17 framework sub-skills, individually invocable:
  - Python: `anthropic`, `crewai`, `custom`, `deepagents`, `langchain`,
    `openai-agents`, `otel-python`.
  - TypeScript: `ts-anthropic`, `ts-custom`, `ts-google-adk`, `ts-langchain`,
    `ts-langgraph`, `ts-llamaindex`, `ts-mastra`, `ts-openai-agents`,
    `ts-vercel-ai`, `otel-ts`.
- Four bash helpers under `skills/axonpush-integrate/helpers/`:
  `detect.sh`, `login.sh`, `api.sh`, `env.sh`. Together they port the entire
  `@axonpush/wizard` npm CLI flow with no Node, React, or yargs runtime.
- Live SDK README fetch preamble in every framework sub-skill so generated
  integration code reflects the current shape of `axonpush-python` /
  `axonpush-ts` `master`. Static reference code remains as the offline
  fallback.
- Distribution via the Claude Code plugin marketplace
  (`/plugin install axonpush/skills`) and the cross-agent skills.sh
  installer (`npx skills add axonpush/skills`), which works in 50+ AI
  coding agents (Cursor, Codex, OpenCode, Cline, GitHub Copilot, Windsurf,
  Gemini, …).

## Unreleased audit platform

- Add passive task/decision/denial/notice instrumentation guidance across the
  licensed portable and hosted endpoints.
- Explain current capability discovery, bound policy reads, archive/pack offline
  verification, and erasure reconciliation without implying certification.
