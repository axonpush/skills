---
name: otel-python
description: Send a Python service's OpenTelemetry spans and logs to axonpush, either by pointing the stock OTLP/HTTP exporter or Collector at axonpush (no code change) or with the `axonpush.telemetry` module that attaches an axonpush OTLP exporter to the existing TracerProvider and adds GenAI span helpers. Use for any Python service that already uses OpenTelemetry or an OTel-based instrumentation library (OpenLLMetry, OpenInference, Logfire and similar).
---

# axonpush + OpenTelemetry (Python)

axonpush accepts OTLP over HTTP at `/v1/traces` and `/v1/logs` (not `/v1/metrics`, not gRPC). A service that already emits OpenTelemetry needs no new SDK.

Docs: https://docs.axonpush.xyz/send-data/otlp/ and https://docs.axonpush.xyz/sdk/telemetry/

## Path A: stock OTLP exporter (no code)

If `workspaces_connect` wrote the app's env (see `axonpush-integrate`), `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_EXPORTER_OTLP_HEADERS` are already set. Otherwise:

```bash
export OTEL_EXPORTER_OTLP_ENDPOINT="https://api.axonpush.xyz"
export OTEL_EXPORTER_OTLP_PROTOCOL="http/protobuf"
export OTEL_EXPORTER_OTLP_HEADERS="X-API-Key=$AXONPUSH_API_KEY"
```

The endpoint is the bare host (self-host: your own API host); exporters append `/v1/traces` and `/v1/logs`. A per-signal exporter in code takes the full path:

```python
import os

from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.trace.export import BatchSpanProcessor

exporter = OTLPSpanExporter(
    endpoint="https://api.axonpush.xyz/v1/traces",
    headers={"X-API-Key": os.environ["AXONPUSH_API_KEY"]},
)
provider.add_span_processor(BatchSpanProcessor(exporter))
```

A Collector uses an `otlphttp` exporter with the same endpoint and header, merged into its existing pipelines.

## Path B: `axonpush.telemetry` (GenAI helpers on the same provider)

Use this when the service also makes model calls you want recorded as GenAI spans with content and tokens. Install `axonpush[otel]`:

```python
from axonpush.telemetry import configure_telemetry

telemetry = configure_telemetry(service_name="my-service", environment="prod")
tracer = telemetry.tracer()
```

It reads `AXONPUSH_API_KEY`, `AXONPUSH_BASE_URL` and `AXONPUSH_CHANNEL_ID` (optional), attaches a batch OTLP exporter to the provider you pass as `tracer_provider=` or to the existing global SDK provider, and only creates and installs a provider when none exists. Wrap model calls with `genai_span` and record them with `record_genai_response` / `record_genai_content` (see the `custom` skill). Call `telemetry.flush()` at the end of serverless invocations.

The older `axonpush.integrations.otel.AxonPushSpanExporter` (spans converted to `app.span` events through the events API, needs `channel_id`) still works; prefer the paths above for new code.

## Where the data lands

- An API key needs `events:publish` (else 403). It goes in `X-API-Key` (also accepted: `X-Axonpush-Api-Key`, `Authorization: Bearer ak_...`).
- With no channel header, spans go to a channel named `otlp-traces` and logs to `otlp-logs` in the key's app, created on first use. A key not bound to an app uses an app named `OTLP`. Send `X-Axonpush-Channel: <channelId>` to choose a channel in the key's app.
- A public `pt_` token (`X-Public-Token`) always writes to its own channel; use it only for browser or mobile code.
- Environment: the key's bound environment, else `X-Axonpush-Environment: <slug>`, else the organisation's default. An unknown slug is rejected. Check with an empty export: `curl -si -X POST "$AXONPUSH_BASE_URL/v1/traces" -H "X-API-Key: $AXONPUSH_API_KEY" -H "Content-Type: application/json" -d '{"resourceSpans":[]}' | grep -i x-axonpush-resolved` (do not paste the key into the transcript).

## Correlation

Trace ids are standard 32-hex OpenTelemetry ids end to end, and the axonpush SDK integrations reuse the active span's trace id. Keep the W3C propagators carrying `traceparent` across HTTP and queues and every service's spans, framework events and Sentry errors for one request land on one trace.

## Rules

- Attach to the existing `TracerProvider`; never register a second global provider.
- Use `BatchSpanProcessor`, not `SimpleSpanProcessor`, in production.
- Do not record the same model call twice (an instrumentation library plus a framework integration or `genai_span`).
- Exporters drop on failure by design; the app never blocks on axonpush.

## Verify

Run one request, then `traces_list` with `service=<service.name>` and `traces_get`. If nothing arrives, `ingest_outcomes` shows dropped or rejected data and why.
