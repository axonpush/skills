---
name: sentry
description: Point an existing Sentry SDK at axonpush by swapping its DSN, so errors, spans (including Sentry's AI agent spans), logs, cron check-ins, release health and feedback land in axonpush on the same traces as the app's agent runs. Uses the SENTRY_DSN from workspaces_connect or the dashboard's Sentry card. Use only when the project already uses Sentry (Python, TypeScript or .NET).
---

# Sentry diagnostics in axonpush

Use this only when the project already initialises a Sentry SDK. Do not add Sentry just for axonpush. axonpush accepts the Sentry envelope protocol, so the SDK and its instrumentation stay as they are; only the DSN changes. Issues show next to the traces they appeared in.

Docs: https://docs.axonpush.xyz/sentry/ and https://docs.axonpush.xyz/sentry/migrate/

## The DSN

`workspaces_connect` returns `SENTRY_DSN` in its `env` when the server has Sentry-compatible ingest enabled and the call minted a new key. It has the form `https://<pt_ public ingest token>@<api host>/<number>`. The server routes by the token, which is bound to the workspace's application, a channel and one environment; the number only satisfies Sentry's DSN format. A body environment or project id cannot move events to another binding.

Over MCP the DSN, like the key, arrives through the one-time claim link the signed-in user opens. If `sentryDsnUnavailable` explains why there is no DSN (ingest disabled, or the key already existed), either use the OTLP settings from the same response, call `workspaces_connect` again with `rotate: true` only if the user wants the publish key replaced, or ask the user to press **Create a DSN** on the Sentry card under **Settings › Integrations** (one DSN per environment; it is shown once). Never put an `ak_` API key in a DSN.

Write `SENTRY_DSN` to the app's git-ignored env file with the rest of the connect env. Never print or commit it.

## Wire it

Merge the DSN into the existing Sentry initialisation, keeping its filters, sampling and integrations. Do not add a second `init` or replace an existing tracer provider.

Python, existing `sentry-sdk`:

```python
import os
import sentry_sdk

sentry_sdk.init(
    dsn=os.environ["SENTRY_DSN"],
    environment=os.environ.get("AXONPUSH_ENVIRONMENT"),
    data_collection={"user_info": False},
    # keep the project's existing options here
)
```

`data_collection` needs `sentry-sdk` 2.78 or later (3.x included). On an older 2.x, use `send_default_pii=False` instead.

TypeScript, existing `@sentry/node` (or another Sentry package):

```ts
import * as Sentry from "@sentry/node";

Sentry.init({
  dsn: process.env.SENTRY_DSN,
  environment: process.env.AXONPUSH_ENVIRONMENT,
  sendDefaultPii: false,
  // keep the project's existing options here
});
```

.NET: set the existing `SentryOptions.Dsn` from `SENTRY_DSN`.

If the project already sends to its own Sentry and should keep doing so, ask the user which destination they want. A Sentry client sends to one DSN.

## Filter at the source

Turning off user data collection alone is not enough. Use the SDK's `before_send` / `beforeSend` and breadcrumb hooks so exception messages, request bodies, headers, query strings, user details and attachments never contain prompts, message content, documents, contact details or credentials. Server-side redaction is a second layer, not permission to send content.

## Coverage

The server accepts the envelope and store endpoints (`/api/{projectId}/envelope/` and `/api/{projectId}/store/`). Errors, spans and transactions (including streamed spans and `gen_ai.*` agent spans from Sentry's OpenAI, Anthropic, LangGraph, Vercel AI and MCP integrations), logs, metrics, cron check-ins, sessions, attachments and user feedback are ingested. Replays and profiles are not supported. axonpush does no server-side sampling, so the SDK's `traces_sample_rate` decides what is kept. Keep W3C `traceparent` propagation across services so Sentry events, OTLP spans and SDK events join on one trace.

If a framework is traced both by Sentry's AI integration and an axonpush integration, the same model call is recorded twice; keep one.

## Verify

Trigger a synthetic error, then find it with `errors_list` and `errors_events` (or `traces_list`) over MCP. `ingest_outcomes` shows what was accepted or dropped and why. Confirm the app behaves the same with the DSN set, unset and pointing at an unreachable host. Report the boundary as verified, wired but unverified, or a gap.
