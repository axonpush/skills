---
name: ts-langchain
description: Trace a LangChain.js app with axonpush using `AxonPushCallbackHandler`. Captures chain, chat model and tool calls in full (messages, tool arguments and results, tokens) on one trace that joins the active OpenTelemetry request span. Use when a TypeScript or Node project imports `langchain` or `@langchain/core` and calls `.invoke()`/`.stream()`. For StateGraph node events use ts-langgraph.
---

# axonpush + LangChain.js

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/langchain/

## Install and configure

`npm install @axonpush/sdk @langchain/core` (or the pnpm, bun, yarn equivalent).

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

One client in a shared module, and a factory that builds a handler per invocation:

```ts
import { AxonPush } from "@axonpush/sdk";
import { AxonPushCallbackHandler } from "@axonpush/sdk/integrations/langchain";

const axonpush = new AxonPush();

export function axonpushHandler(agentId = "my-agent") {
  return new AxonPushCallbackHandler({
    client: axonpush,
    channelId: process.env.AXONPUSH_CHANNEL_ID!,
    agentId,
  });
}
```

```ts
const result = await chain.invoke(input, { callbacks: [axonpushHandler("researcher")] });
```

A handler fixes its trace when constructed, adopting the active OpenTelemetry span's trace id when there is one, so build it per request rather than once at module load. Use one `agentId` per logical agent. Pass `traceId` to join a trace started elsewhere.

## What gets recorded

`chain.start/end/error`, `llm.start/end/error` (messages, system instructions, tool definitions, model, finish reasons, token usage), `llm.token` when streaming, and `tool.<name>.start` / `tool.end` / `tool.error` with arguments and results. LangChain run ids and LangGraph node metadata are attached so the run tree can be rebuilt. Content is sent in full; only credentials and `redactKeys` on the client are masked.

Each event is published as it happens, without a queue, so there is nothing to flush. The SDK is fail-open.

## Verify

Invoke once, then `traces_list` with `agent=<agentId>` and `traces_get`.
