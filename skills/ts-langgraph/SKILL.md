---
name: ts-langgraph
description: Trace a LangGraph.js app with axonpush using `AxonPushLangGraphHandler`, which records every StateGraph node traversal on top of the full LangChain chain, model and tool events. Use when a TypeScript project imports `@langchain/langgraph` and invokes a compiled graph.
---

# axonpush + LangGraph.js

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/langgraph/

## Install and configure

`npm install @axonpush/sdk @langchain/langgraph`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

```ts
import { AxonPush } from "@axonpush/sdk";
import { AxonPushLangGraphHandler } from "@axonpush/sdk/integrations/langgraph";

const axonpush = new AxonPush();

export async function runGraph(input: typeof State.State) {
  const handler = new AxonPushLangGraphHandler({
    client: axonpush,
    channelId: process.env.AXONPUSH_CHANNEL_ID!,
    agentId: "research-graph",
  });
  return graph.invoke(input, { callbacks: [handler] });
}
```

Build the handler per run: it fixes its trace when constructed, adopting the active OpenTelemetry trace when one is running. `agentId` defaults to `"langgraph"`.

## What gets recorded

Everything the LangChain handler records (see `ts-langchain`), plus `graph.node.start` / `graph.node.end` per node with inputs and outputs, and `langgraph_node`, `langgraph_step`, `langgraph_triggers` and `thread_id` in metadata. Content is sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

## Verify

Run the graph once, then `traces_list` with `agent=research-graph` and `traces_get`; nodes, model calls and tool calls should be in one run.
