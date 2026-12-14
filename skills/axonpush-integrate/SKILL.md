---
name: axonpush-integrate
description: Set up axonpush tracing for an AI agent or LLM application. Connects the axonpush MCP, reads the repository, adds the matching SDK integration or points the existing OpenTelemetry exporter at axonpush, gets a publish key through a claim link, and confirms a first trace. Use when the user says "add axonpush", "trace my agents", "set up LLM observability" or "send my OpenTelemetry to axonpush". Hands off to the datasets, outcome-check, Sentry and dashboard skills afterwards.
---

# Integrate axonpush

axonpush is AI agent tracing and LLM observability built on OpenTelemetry. Every model call, tool call and hand-off a run makes is recorded on one trace, in full (prompts, responses, tool arguments and results, token use and cost). From there the user can turn chosen runs into de-identified training datasets they own (`axonpush-datasets`) and check an agent's claimed results against their own system of record (`axonpush-outcome-checks`).

Tracing is passive. Never reroute model calls, add blocking or approval steps, or change prompts, auth, responses or side effects to integrate it. The SDKs are fail-open: if axonpush is unreachable, the application keeps working.

## 1. Connect the axonpush MCP

Use the axonpush MCP for every account step below. If its tools (`traces_list` and friends) are not available, ask the user to connect it:

```bash
claude mcp add --transport http axonpush https://api.axonpush.xyz/mcp
```

The first call opens an OAuth consent page. Other clients take `{"mcpServers": {"axonpush": {"url": "https://api.axonpush.xyz/mcp"}}}`; a self-hosted install uses its own API host. A client without OAuth (CI) can send an API key in `X-API-Key`. Tool names are operation ids with `.` replaced by `_`, and a client only sees the tools its role or key scopes allow, so check `tools/list` instead of assuming. If authorisation fails, report it once and continue with the fallback at the end of this file; do not loop browser sign-in or invent tool results.

## 2. Read the repository

Run `helpers/detect.sh <dir>` for a first pass (language, package manager, agent frameworks, log libraries, model provider clients, OpenTelemetry, Sentry, .NET and Go projects). It is a hint, not proof of coverage. Then read the code for:

- agent entry points: request handlers, workers, CLIs and scheduled jobs that start a run
- which framework or raw provider client makes each model call
- an existing OpenTelemetry `TracerProvider` or exporter, Sentry init, and the logging library
- service boundaries a run crosses (HTTP, queues), where `traceparent` must propagate
- monorepos: inventory every service and language before picking paths

## 3. Pick one path per service

| What the service has | Use |
| --- | --- |
| OpenTelemetry already exporting | `otel-python`, `otel-ts` or `dotnet-otel`: point OTLP at axonpush, usually no code |
| LangChain or LangGraph (Python) | `langchain` (`deepagents` for `create_deep_agent`) |
| CrewAI, OpenAI Agents SDK, Anthropic SDK (Python) | `crewai`, `openai-agents`, `anthropic` |
| LangChain.js, LangGraph.js, OpenAI Agents JS, Anthropic, Vercel AI SDK, LlamaIndex.TS, Mastra, Google ADK | `ts-langchain`, `ts-langgraph`, `ts-openai-agents`, `ts-anthropic`, `ts-vercel-ai`, `ts-llamaindex`, `ts-mastra`, `ts-google-adk` |
| Semantic Kernel (.NET) | `dotnet-semantic-kernel` |
| Go service or agent | `go` (agent runs, slog logs, OpenTelemetry GenAI spans) |
| Own agent loop or a provider client with no integration | `custom` (Python), `ts-custom` (TypeScript), `dotnet-agents` (.NET) |
| Logs worth keeping next to traces | `logging`, `loguru`, `structlog`, `print-capture`, `pino`, `winston`, `console`, `dotnet-logging` |
| Sentry SDK already initialised | `sentry` |

Record each model call once. If a framework integration already covers a call, do not also wrap it in a GenAI span or a second integration. Do not add Sentry or OpenTelemetry to a project just for axonpush when an integration fits.

## 4. Get a key without copying secrets

Every organisation starts with a default app (`Default`), a default channel (`default`) and the environments `dev` (the default), `staging` and `prod`, so nothing needs creating before the first trace.

- Tracing only: call `apiKeys_create` with `{"name": "<app>-tracing", "scopes": ["events:publish"]}`, optionally bound with `appId` and `environmentId`. Organisation admins only.
- A workspace exists (`workspaces_list`): `workspaces_connect` with an explicit `environment` and a `purpose` such as `web` or `worker` returns a publish-only key plus an `env` map (`AXONPUSH_API_KEY`, `AXONPUSH_BASE_URL`, `AXONPUSH_WORKSPACE_ID`, `AXONPUSH_ENVIRONMENT`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_EXPORTER_OTLP_HEADERS` and, when available, `SENTRY_DSN`). Calling it again returns the existing key's metadata; `rotate: true` revokes and replaces the key, so use it only when the user wants that.

Over MCP both calls return a one-time `claim` link (valid 30 minutes) instead of the key, and secret env values are placeholders. Ask the signed-in user to open the link and save the key in the app's git-ignored env file as `AXONPUSH_API_KEY` (and `SENTRY_DSN` if shown). Never print a key, commit it, bypass the claim step or overwrite a working value with a placeholder. Non-secret settings can be merged using the project's own convention.

Python and TypeScript framework integrations also take a channel id. Find the default channel with `apps_list` then `channels_list` for that app (or in the dashboard) and store it as `AXONPUSH_CHANNEL_ID`; it is not a secret. OTLP exporters, the SDKs' OpenTelemetry-native `telemetry` modules and the .NET and Go clients need no channel: they fall back to a default channel.

Set `AXONPUSH_ENVIRONMENT` only to an environment slug that exists in the organisation (`environments_list`). An unknown slug is rejected. `AXONPUSH_TENANT_ID` is optional: API keys already name their organisation.

## 5. Wire it

Follow the chosen sub-skill. Across all of them:

- Create one client per process at startup and reuse it. Read configuration from the environment.
- Attach to an existing `TracerProvider`; never register a second global provider.
- Keep W3C `traceparent` propagation across service and queue boundaries so a run stays on one trace. Trace ids are standard 32-hex OpenTelemetry ids, and the SDKs reuse the active OpenTelemetry trace, so framework events and OTel spans from one request land together.
- Content is sent in full. The SDKs mask only credentials (secret-named keys, Bearer tokens, JWTs, `ak_` keys, private keys, secret URL query values). If a field holds personal data the user does not want stored, add its key to `redact_keys` / `redactKeys` / `RedactKeys` or `AXONPUSH_REDACT_KEYS`, and tell the user what is captured.
- On serverless hosts, flush at the end of each invocation.
- Check the installed SDK version before using an API. These skills follow the current SDK source (Python `axonpush` 0.0.22, TypeScript `@axonpush/sdk` 0.0.15, .NET `AxonPush` 0.0.9 plus the changes listed under Unreleased in its changelog, Go module 0.0.1). If the installed package is older, read that version's README instead of guessing.

## 6. Verify and report

Run the app once (a test or a local request) and confirm the run arrived:

- `traces_list` (filter by `service`, `agent` or a short `since` window), then `traces_get` for the trace
- `spans_list` with `kind: "model"` or `kind: "tool"` to check model and tool calls carry model names, tokens and content
- `ingest_outcomes` when nothing arrives: it shows what was accepted or dropped, and why

Report each service as `verified` (seen in `traces_get`), `wired but unverified`, or `gap`, with the path used, the env vars it needs and any content the user should know is captured. Do not commit, deploy or rotate keys unless the user asked.

Then offer the next steps that fit: `axonpush-datasets` to keep good runs as training data, `axonpush-tailor-dashboard` for dashboards and alerts, `axonpush-outcome-checks` to check claimed results, `axonpush-investigate` for failures. For business entity views (tickets, orders, candidates) with `observe`/`identify`, see [business activity](references/observability.md).

## Fallback without MCP

If MCP cannot be connected, the quickstart path still works: the user creates a key under **Settings › API keys** with `events:publish` and saves it as `AXONPUSH_API_KEY`. `helpers/login.sh` can also sign the user in through the browser and hand back a key (scopes `events:publish`, `events:read`, `observe:read`) and organisation id as JSON on stdout. Send that straight into the git-ignored env file instead of displaying it, for example `bash helpers/login.sh | jq -r '"AXONPUSH_API_KEY=\(.api_key)"' >> .env.local`. `helpers/env.sh KEY=value` sets non-secret values in `.env.local` or `.env`. `helpers/api.sh` publishes a test event to the default channel and lists recent events and traces with that key. Say clearly that this path does not create workspaces, datasets or outcome checks.
