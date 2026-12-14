---
name: dotnet-logging
description: Send a .NET app's `ILogger` records to axonpush as app.log events joined to the active Activity's trace, with `builder.Logging.AddAxonPush(...)` from `AxonPush.Logging`. Use when a .NET 8+ project logs through Microsoft.Extensions.Logging (ASP.NET Core, worker services, generic host).
---

# axonpush + .NET `ILogger`

The provider publishes each log record as an `app.log` event with severity, message, message template, structured state, scopes and exception attributes. Records logged inside a traced request (an `Activity`, or a `client.Agents` run) carry its trace and span ids, so they sit on the run's timeline. Records are queued and sent in the background.

The `ILogger` provider is newer than the 0.0.9 `AxonPush` package (it is under Unreleased in the SDK changelog). Check that the installed package has `AxonPush.Logging`; if not, keep the existing logging until the next release.

## Configure

`dotnet add package AxonPush`. Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), optional `AXONPUSH_BASE_URL`, `AXONPUSH_ENVIRONMENT` and `AXONPUSH_CHANNEL_ID` (optional; falls back to the organisation's default channel). No tenant id is needed.

## Wire it

```csharp
using AxonPush;
using AxonPush.Logging;
using Microsoft.Extensions.Logging;

builder.Services.AddSingleton(_ => new AxonPushClient(AxonPushOptions.FromEnvironment()));
builder.Logging.AddAxonPush(options =>
{
    options.MinimumLevel = LogLevel.Information;
});
```

`AddAxonPush()` uses the registered `AxonPushClient`, or builds one from the environment. `AddAxonPush(client, configure)` takes an explicit client the caller owns. Options: `ChannelId`, `AgentId`, `MinimumLevel` (default `Information`), `EventType` (default `app.log`), `QueueCapacity` (default 2048), `ShutdownTimeout` (default 5 s), `IncludeScopes` (default true). Existing providers (console, Application Insights) keep working alongside it; `appsettings.json` log-level filters still apply.

Log messages and structured state are sent as written. Make sure the app does not log secrets or personal data the user does not want stored.

## Flush

Disposing the host drains the queue within `ShutdownTimeout`. In short-lived processes or serverless functions, flush explicitly:

```csharp
await host.Services.GetServices<ILoggerProvider>().OfType<AxonPushLoggerProvider>().Single().FlushAsync(TimeSpan.FromSeconds(5));
```

## Verify

Log one line inside a request, then find it with `events_search` or on the run in `traces_get`. The .NET code here was not compiled while writing this skill; build the project after editing.
