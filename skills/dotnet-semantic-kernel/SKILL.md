---
name: dotnet-semantic-kernel
description: Trace a .NET Semantic Kernel app with axonpush using `AxonPush.SemanticKernel`. One call (`AddAxonPushTelemetry` on the kernel builder, or `AddAxonPushTelemetryForSemanticKernel` on a host's services) turns on Semantic Kernel's GenAI diagnostics and exports chat completions, function calls and prompt rendering with prompts, completions and token usage. Use when a .NET project references `Microsoft.SemanticKernel`.
---

# axonpush + Semantic Kernel (.NET)

Docs: https://docs.axonpush.xyz/sdk-dotnet/semantic-kernel/

## Install and configure

```bash
dotnet add package AxonPush.SemanticKernel
```

Configuration comes from the environment (`AxonPushOptions.FromEnvironment()`), then your callback: `AXONPUSH_API_KEY` (a key with `events:publish`), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`), optional `AXONPUSH_BASE_URL` (self-host) and `AXONPUSH_ENVIRONMENT` (an existing slug). Keep the key in the app's secret store, never in source. No tenant id is needed.

## Wire it

Kernel builder:

```csharp
using AxonPush.SemanticKernel;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.SemanticKernel;
using OpenTelemetry.Trace;

var builder = Kernel.CreateBuilder();
builder.AddAzureOpenAIChatCompletion(deployment, endpoint, apiKey);
builder.AddAxonPushTelemetry(
    client => { },
    exporter =>
    {
        exporter.ChannelId = Environment.GetEnvironmentVariable("AXONPUSH_CHANNEL_ID");
        exporter.ServiceName = "support-copilot";
    });
var kernel = builder.Build();
using var tracerProvider = kernel.Services.GetRequiredService<TracerProvider>();
```

The `TracerProvider` is a lazy singleton: resolve it once after building, or nothing subscribes to the Semantic Kernel sources. Disposing it on shutdown flushes buffered spans.

Generic host (`Host.CreateApplicationBuilder`): call `builder.Services.AddAxonPushTelemetryForSemanticKernel(client => { }, exporter => { ... })` and resolve `TracerProvider` from `host.Services`.

Set the environment on the client options (`client.Environment`, sent as a header), not on the exporter's `Environment`, which the API rejects in the event body. Exporter options: `ChannelId`, `ServiceName`, `ServiceVersion`.

## What gets recorded

The call flips Semantic Kernel's GenAI diagnostic switches, including the sensitive one, so spans for chat completions (`Microsoft.SemanticKernel.Connectors.*`), kernel function invocations and prompt rendering carry prompts, completions, model, finish reasons and token usage. There is no option to turn prompt capture off and this exporter has no extra redaction keys: only credentials are masked. Tell the user that prompts and completions are stored.

If the app already exports OpenTelemetry, do not also add `dotnet-otel` GenAI spans for the same calls.

## Verify

Run one chat turn, then `traces_list` with `service=support-copilot` and `traces_get`. The .NET code here was not compiled while writing this skill; build the project after editing.
