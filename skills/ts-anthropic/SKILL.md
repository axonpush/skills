---
name: ts-anthropic
description: Trace Anthropic SDK calls in TypeScript or Node (`@anthropic-ai/sdk`, `messages.create` and `messages.stream`) with axonpush using `AxonPushAnthropicTracer`. Records each request, the response blocks (text, thinking, tool use), stop reason and token usage including cache reads and writes. Use when JS/TS code calls Claude directly without an agent framework.
---

# axonpush + Anthropic SDK (TypeScript)

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/anthropic/

## Install and configure

`npm install @axonpush/sdk @anthropic-ai/sdk`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

The tracer forwards the call and returns the response unchanged. Swap each call site:

```ts
import Anthropic from "@anthropic-ai/sdk";
import { AxonPush } from "@axonpush/sdk";
import { AxonPushAnthropicTracer } from "@axonpush/sdk/integrations/anthropic";

const axonpush = new AxonPush();
const anthropic = new Anthropic();

export async function ask(question: string) {
  const tracer = new AxonPushAnthropicTracer({
    client: axonpush,
    channelId: process.env.AXONPUSH_CHANNEL_ID!,
    agentId: "support-bot",
  });
  return tracer.createMessage(anthropic, {
    model: "claude-sonnet-4-5",
    max_tokens: 1024,
    messages: [{ role: "user", content: question }],
  });
}
```

Streaming: `for await (const event of tracer.streamMessage(anthropic, { ...params, stream: true })) { ... }` yields every raw stream event. When the code runs a tool and sends the result back, report it: `tracer.sendToolResult(toolUseId, result)`.

Build the tracer per request or conversation turn: it fixes its trace when constructed, adopting the active OpenTelemetry trace when one is running. `agentId` defaults to `"claude"`. Keep the model names the project already uses.

## What gets recorded

`conversation.turn` (model, messages, system instructions, tool definitions), `llm.token` when streaming, `tool.<name>.start` per `tool_use` block, `tool.result` when reported, and `conversation.turn.end` (output, stop reason, response id and model, input, output, cache read and cache creation tokens). Content is sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

## Verify

Make one call, then `spans_list` with `kind: "model"` or `traces_get` for the run.
