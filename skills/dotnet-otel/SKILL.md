---
name: dotnet-otel
description: Send a .NET service's OpenTelemetry spans to axonpush and record GenAI model calls, using `AxonPush.Otel.Telemetry` (`AddAxonPushTelemetry` on the existing TracerProviderBuilder, `GenAi.StartSpan`, `GenAi.RecordResponse`, `GenAi.RecordContent`) or the stock OTLP exporter. Use for any .NET 8+ app that uses `System.Diagnostics.Activity` or OpenTelemetry, such as ASP.NET Core with `AddOpenTelemetry().WithTracing(...)`.
---

# axonpush + OpenTelemetry (.NET)

Docs: https://docs.axonpush.xyz/sdk-dotnet/telemetry/ and https://docs.axonpush.xyz/send-data/otlp/

## Configure

Store `AXONPUSH_API_KEY` (a key with `events:publish`) in the app's secret store; set `AXONPUSH_BASE_URL` only for self-host. `AXONPUSH_CHANNEL_ID` is optional on the OTLP paths (without it, spans land in the app's `otlp-traces` channel). Set `AXONPUSH_ENVIRONMENT` only to an existing environment slug. No tenant id is needed.

## Path A: stock OTLP exporter (no axonpush package)

If the app already uses `OpenTelemetry.Exporter.OpenTelemetryProtocol`, set `OTEL_EXPORTER_OTLP_ENDPOINT=https://api.axonpush.xyz`, `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf` and `OTEL_EXPORTER_OTLP_HEADERS=X-API-Key=<key>` (or use the values `workspaces_connect` returned). The .NET OTLP exporter does not append `/v1/traces` when `Endpoint` is set in code, so pass the full `https://api.axonpush.xyz/v1/traces` there.

## Path B: `AxonPush.Otel.Telemetry` (recommended for GenAI calls)

```bash
dotnet add package AxonPush.Otel
dotnet add package OpenTelemetry.Exporter.OpenTelemetryProtocol
```

Add it to the app's existing builder so the app keeps its provider and instrumentation:

```csharp
using AxonPush.Otel.Telemetry;
using OpenTelemetry.Trace;

TelemetryHandle? axonpushTelemetry = null;
builder.Services.AddOpenTelemetry()
    .WithTracing(tracing => tracing
        .AddAspNetCoreInstrumentation()
        .AddHttpClientInstrumentation()
        .AddAxonPushTelemetry(out axonpushTelemetry, options =>
        {
            options.ServiceName = "my-agent";
        }));
```

Options: `BaseUrl`, `ApiKey`, `ChannelId`, `ServiceName`, `Environment`, `ServiceVersion`, `RedactKeys`, `SourceNames` (default `["axonpush"]`; the builder subscribes to them). An app with no OpenTelemetry at all can call `AxonPushTelemetry.ConfigureTelemetry(options => ...)`, which builds and owns a provider; call `handle.Flush()` at the end of serverless invocations and `handle.Dispose()` on shutdown.

Wrap each model call:

```csharp
using System.Diagnostics;
using AxonPush.Otel.Telemetry;

static readonly ActivitySource Source = new("axonpush");

using (var span = GenAi.StartSpan(Source, operation: "chat", requestModel: "gpt-4o", system: "openai", agentName: "support-agent"))
{
    var response = await CallModelAsync(messages);
    GenAi.RecordResponse(span, responseModel: response.Model, inputTokens: response.InputTokens, outputTokens: response.OutputTokens);
    GenAi.RecordContent(span, inputMessages: messages, outputMessages: response.Messages, handle: axonpushTelemetry);
}
```

`GenAi.StartSpan` returns `null` when nothing samples the source; every helper accepts `null`. `RecordResponse` also takes `finishReasons`, `reasoningTokens`, `cacheReadTokens` and `cacheWriteTokens`; `RecordContent` also takes `systemInstructions`, `toolDefinitions`, `toolCallArguments` and `toolCallResult`. Content is recorded in full; only credentials and `RedactKeys` are masked. For agent runs with tool calls and sub-agents without hand-written spans, see `dotnet-agents`.

The older `AddAxonPushExporter(...)` (`AxonPushSpanExporter`, spans converted to `app.span` events through the events API) still works; prefer Path B for new code.

## Rules

- Attach to the existing `TracerProviderBuilder`; never build a second provider.
- Do not record one model call twice (Semantic Kernel telemetry, another instrumentation and `GenAi.StartSpan` on the same call).
- Keep W3C `traceparent` propagation (the default in ASP.NET Core and `HttpClient` instrumentation) so services share one trace.

## Verify

Run one request, then `traces_list` with `service=<ServiceName>` and `traces_get`. If nothing arrives, `ingest_outcomes` shows what was dropped and why. The .NET code here was not compiled while writing this skill; build the project after editing.
