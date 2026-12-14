---
name: ts-llamaindex
description: Trace a LlamaIndex.TS retrieval or RAG pipeline with axonpush using `AxonPushLlamaIndexHandler`, an explicit set of hooks you call around query, retrieval, embedding and LLM stages. Use when a TypeScript project imports `llamaindex`.
---

# axonpush + LlamaIndex.TS

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/llamaindex/

## Install and configure

`npm install @axonpush/sdk llamaindex`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

The handler does not register with LlamaIndex's `Settings` or callback manager. Call its hooks at the boundaries the code already has, with one handler per query so each query is its own trace:

```ts
import { AxonPush } from "@axonpush/sdk";
import { AxonPushLlamaIndexHandler } from "@axonpush/sdk/integrations/llamaindex";

const axonpush = new AxonPush();

export async function answer(question: string) {
  const handler = new AxonPushLlamaIndexHandler({
    client: axonpush,
    channelId: process.env.AXONPUSH_CHANNEL_ID!,
    agentId: "rag-pipeline",
  });
  handler.onQueryStart(question);
  handler.onRetrieverStart(question);
  const nodes = await retriever.retrieve(question);
  handler.onRetrieverEnd(nodes.length);
  handler.onLLMStart("gpt-4o", 1);
  const response = await queryEngine.query({ query: question });
  handler.onLLMEnd(response);
  handler.onQueryEnd(response);
  return response;
}
```

Hooks: `onQueryStart/End`, `onRetrieverStart/End`, `onEmbeddingStart/End`, `onLLMStart(model?, promptCount?, messages?)`, `onLLMEnd(output?)` and `onLLMStream(token)`. Pass `messages` to `onLLMStart` to record the prompt. `agentId` defaults to `"llamaindex"`. Use the model name the project actually configures.

Queries, outputs and responses are sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

## Verify

Run one query, then `traces_list` with `agent=rag-pipeline` and `traces_get`.
