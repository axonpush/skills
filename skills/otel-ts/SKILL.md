---
name: otel-ts
description: Send a Node.js or TypeScript service's OpenTelemetry spans and logs to axonpush, either by pointing the stock OTLP/HTTP exporter or Collector at axonpush (no code change) or with `@axonpush/sdk/telemetry`, which attaches an axonpush OTLP exporter to the existing TracerProvider and adds GenAI span helpers. Use for any Node service that already uses OpenTelemetry (`@opentelemetry/*`, `@vercel/otel`, OpenLLMetry and similar).
---

# axonpush + OpenTelemetry (TypeScript/Node)

axonpush accepts OTLP over HTTP at `/v1/traces` and `/v1/logs` (not `/v1/metrics`, not gRPC). A service that already emits OpenTelemetry needs no new SDK.

Docs: https://docs.axonpush.xyz/send-data/otlp/ and https://docs.axonpush.xyz/sdk-ts/telemetry/

## Path A: stock OTLP exporter (no code)

If `workspaces_connect` wrote the app's env (see `axonpush-integrate`), `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_EXPORTER_OTLP_HEADERS` are already set. Otherwise:

```bash
export OTEL_EXPORTER_OTLP_ENDPOINT="https://api.axonpush.xyz"
export OTEL_EXPORTER_OTLP_PROTOCOL="http/protobuf"
export OTEL_EXPORTER_OTLP_HEADERS="X-API-Key=$AXONPUSH_API_KEY"
```

The endpoint is the bare host (self-host: your own API host); exporters append `/v1/traces` and `/v1/logs`. In code, a per-signal exporter takes the full path:

```ts
import { OTLPTraceExporter } from "@opentelemetry/exporter-trace-otlp-http";

const exporter = new OTLPTraceExporter({
  url: "https://api.axonpush.xyz/v1/traces",
  headers: { "X-API-Key": process.env.AXONPUSH_API_KEY! },
});
```

Add it to the existing provider's `BatchSpanProcessor` (or `spanProcessors` in `NodeSDK`); do not create a second provider.

## Path B: `@axonpush/sdk/telemetry` (GenAI helpers on the same provider)

Use this when the service also makes model calls you want recorded as GenAI spans with content and tokens.

```bash
npm install @axonpush/sdk @opentelemetry/api @opentelemetry/sdk-trace-base @opentelemetry/sdk-trace-node "@opentelemetry/exporter-trace-otlp-http@^0.223" "@opentelemetry/resources@^2"
```

```ts
import { configureTelemetry } from "@axonpush/sdk/telemetry";

const telemetry = await configureTelemetry({ serviceName: "my-service", environment: "prod" });
const tracer = telemetry.tracer();
```

It reads `AXONPUSH_API_KEY`, `AXONPUSH_BASE_URL` and `AXONPUSH_CHANNEL_ID` (optional) and attaches a batch OTLP exporter to `tracerProvider` if passed, else to the registered SDK provider, creating and registering a `NodeTracerProvider` only when none exists. Wrap model calls with `genaiSpan` and record them with `recordGenaiResponse` / `recordGenaiContent` (see `ts-custom`). `await telemetry.flush()` at the end of serverless invocations.

The older `AxonPushSpanExporter` from `@axonpush/sdk/integrations/otel` (spans converted to `app.span` events through the events API) still works; prefer the paths above for new code.

## Where the data lands

- An API key needs `events:publish` (else 403). It goes in `X-API-Key` (also accepted: `X-Axonpush-Api-Key`, `Authorization: Bearer ak_...`).
- With no channel header, spans go to a channel named `otlp-traces` and logs to `otlp-logs` in the key's app, created on first use. A key not bound to an app uses an app named `OTLP`. Send `X-Axonpush-Channel: <channelId>` to choose a channel in the key's app.
- Browser code must use a public `pt_` token (`X-Public-Token`), never an `ak_` key; it always writes to its own channel.
- Environment: the key's bound environment, else `X-Axonpush-Environment: <slug>`, else the organisation's default. An unknown slug is rejected. The `x-axonpush-resolved-environment` and `x-axonpush-resolved-via` response headers show what was used.

## Correlation

Trace ids are standard 32-hex OpenTelemetry ids, and the axonpush SDK integrations reuse the active span's trace id. Keep the W3C propagators carrying `traceparent` across HTTP and queues and every service's spans, framework events and Sentry errors for one request land on one trace.

## Rules

- Never register a second global provider.
- Use `BatchSpanProcessor` in production.
- Do not record one model call twice (an instrumentation library plus a framework integration or `genaiSpan`).
- Exporters drop on failure by design; the app never blocks on axonpush.

## Verify

Run one request, then `traces_list` with `service=<service.name>` and `traces_get`. If nothing arrives, `ingest_outcomes` shows dropped or rejected data and why.
