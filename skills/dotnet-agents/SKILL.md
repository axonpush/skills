---
name: dotnet-agents
description: Trace a .NET agent's runs, model calls, tool calls and sub-agent hand-offs with the axonpush client's `client.Agents` (`RunAsync`, `run.ModelCall`, `run.ToolAsync`, `run.SubAgentAsync`). Use when a .NET 8+ app runs its own agent loop or calls a model SDK directly (OpenAI, Azure OpenAI, Anthropic, Microsoft.Extensions.AI) without Semantic Kernel.
---

# Trace .NET agent runs with `client.Agents`

`client.Agents` records an agent run as a span (`agent.start` / `agent.end`), each model call as a `chat` span with messages and tokens, each tool call as an `execute_tool` span with arguments, result and duration, and sub-agents as an `agent.handoff` plus a child run, all on one trace. Runs and tool calls are the current `Activity` while they execute, so OpenTelemetry spans and logs inside them join the same trace. Publishing happens in the background; exceptions are recorded once and rethrown.

`client.Agents` is newer than the 0.0.9 `AxonPush` package (it is under Unreleased in the SDK changelog). Check that the installed package has it; if not, use `dotnet-otel` (`GenAi.StartSpan`) until the next release.

## Configure

`dotnet add package AxonPush`. Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), optional `AXONPUSH_BASE_URL` (self-host), `AXONPUSH_ENVIRONMENT` (an existing slug) and `AXONPUSH_CHANNEL_ID` (optional; events fall back to the organisation's default channel). No tenant id is needed. Register one client:

```csharp
builder.Services.AddSingleton(_ => new AxonPushClient(AxonPushOptions.FromEnvironment()));
```

## Wire it

```csharp
using AxonPush;
using AxonPush.Agents;

var answer = await client.Agents.RunAsync("support-agent", async run =>
{
    var started = DateTimeOffset.UtcNow;
    var response = await chat.GetResponseAsync(messages);
    run.ModelCall(
        "gpt-4o",
        provider: "openai",
        inputTokens: response.Usage?.InputTokenCount,
        outputTokens: response.Usage?.OutputTokenCount,
        inputMessages: messages,
        outputMessages: response.Messages,
        startedAt: started,
        duration: DateTimeOffset.UtcNow - started);

    var order = await run.ToolAsync("lookup_order", new { orderId }, () => orders.GetAsync(orderId));

    await run.SubAgentAsync("refund-agent", async refund =>
    {
        refund.Output = await refunds.ProposeAsync(order);
    });

    run.Output = response.Text;
    return response.Text;
}, input: userMessage);
```

Map the model client's real response fields to `ModelCall` (`model`, `provider`, `inputTokens`, `outputTokens`, `cacheReadTokens`, `cacheWriteTokens`, `reasoningTokens`, `costUsd`, `inputMessages`, `outputMessages`, `systemInstructions`, `finishReasons`, `responseModel`, `startedAt`, `duration`, `error`). The example uses a Microsoft.Extensions.AI `IChatClient` as `chat`; `orders` and `refunds` stand for the app's own services. Pass `channelId:` to `RunAsync` only to override the default channel.

Content (messages, tool arguments and results) is sent in full; only credentials are masked. Tell the user what is captured.

Do not also wrap the same model call with `GenAi.StartSpan` or a Semantic Kernel exporter.

## Verify

Run once, then `traces_list` with `agent=support-agent` and `traces_get`; the tool call and the `refund-agent` hand-off should nest under the run. The SDK repository's `samples/AgentRun` is a runnable example. The .NET code here was not compiled while writing this skill; build the project after editing.
