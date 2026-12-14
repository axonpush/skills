---
name: ts-vercel-ai
description: Trace Vercel AI SDK calls (the `ai` package, with `generateText`, `streamText` or `generateObject`) with axonpush by wrapping the model with `axonPushMiddleware` through `wrapLanguageModel`. Records each model call's messages, system prompt, tool definitions, output, finish reason and token usage. Use when a TypeScript project imports `ai` with a provider such as `@ai-sdk/openai` or `@ai-sdk/anthropic`.
---

# axonpush + Vercel AI SDK

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/vercel-ai/

## Install and configure

`npm install @axonpush/sdk ai`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

```ts
import { generateText, wrapLanguageModel } from "ai";
import { openai } from "@ai-sdk/openai";
import { AxonPush } from "@axonpush/sdk";
import { axonPushMiddleware } from "@axonpush/sdk/integrations/vercel-ai";

const axonpush = new AxonPush();

export async function answer(prompt: string) {
  const model = wrapLanguageModel({
    model: openai("gpt-4o"),
    middleware: axonPushMiddleware({
      client: axonpush,
      channelId: process.env.AXONPUSH_CHANNEL_ID!,
      agentId: "support-bot",
    }),
  });
  const { text } = await generateText({ model, prompt });
  return text;
}
```

The middleware fixes its trace when created, adopting the active OpenTelemetry trace when one is running, so wrap the model inside the request handler (wrapping is cheap) to get one trace per request. A model wrapped once at module load puts every call on one trace. Keep the provider and model the project already uses.

## What gets recorded

`llm.start` (messages, system instructions, tool definitions, provider and model), `llm.token` per streamed text delta, and `llm.end` (output messages, finish reason, response id and model, token usage). Both `wrapGenerate` and `wrapStream` are implemented and stream chunks pass through untouched. Tool execution inside `generateText` is not a separate event. Content is sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

If the project already sets `experimental_telemetry: { isEnabled: true }` and exports OpenTelemetry, use `otel-ts` instead of the middleware so calls are not recorded twice.

## Verify

Make one call, then `spans_list` with `kind: "model"` or `traces_list` with `agent=support-bot`.
