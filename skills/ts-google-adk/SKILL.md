---
name: ts-google-adk
description: Trace a Google Agent Development Kit app in TypeScript (`@google/adk`, `LlmAgent`) with axonpush using `axonPushADKCallbacks`, wired into the agent's before and after agent, model and tool callbacks. Records agent runs, Gemini model calls with contents, system instructions, output and token usage, and tool calls with arguments and results. Use when a TypeScript project imports `@google/adk`.
---

# axonpush + Google ADK (TypeScript)

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/google-adk/

## Install and configure

`npm install @axonpush/sdk @google/adk`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

`axonPushADKCallbacks` returns six plain functions (`beforeAgent(agent)`, `afterAgent(agent, output)`, `beforeModel(model, request)`, `afterModel(model, response)`, `beforeTool(tool, args)`, `afterTool(tool, result)`). ADK's `LlmAgent` takes `beforeAgentCallback`, `afterAgentCallback`, `beforeModelCallback`, `afterModelCallback`, `beforeToolCallback` and `afterToolCallback` with object parameters, so adapt them and return `undefined` so ADK continues normally:

```ts
import { LlmAgent } from "@google/adk";
import { AxonPush } from "@axonpush/sdk";
import { axonPushADKCallbacks } from "@axonpush/sdk/integrations/google-adk";

const axonpush = new AxonPush();
const model = "gemini-2.5-flash";

export function buildAgent() {
  const ap = axonPushADKCallbacks({ client: axonpush, channelId: process.env.AXONPUSH_CHANNEL_ID!, agentId: "adk-agent" });
  return new LlmAgent({
    name: "assistant",
    model,
    instruction: "You are a helpful assistant.",
    beforeAgentCallback: (context) => { ap.beforeAgent({ name: context.agentName }); return undefined; },
    afterAgentCallback: (context) => { ap.afterAgent({ name: context.agentName }, undefined); return undefined; },
    beforeModelCallback: ({ request }) => { ap.beforeModel({ name: request.model ?? model }, request); return undefined; },
    afterModelCallback: ({ response }) => { ap.afterModel({ name: model }, response); return undefined; },
    beforeToolCallback: ({ tool, args }) => { ap.beforeTool(tool, args); return undefined; },
    afterToolCallback: ({ tool, response }) => { ap.afterTool(tool, response); return undefined; },
  });
}
```

If the agent already has callbacks, call the axonpush function first inside the existing callback and keep its return value. The callback bundle fixes its trace when created (adopting the active OpenTelemetry trace when there is one), so build the agent, or at least the bundle, per request if each request should be its own trace. ADK's callback surface is still changing; check the installed `@google/adk` types before wiring.

## What gets recorded

`agent.start` / `agent.end`, `llm.start` (contents, system instruction, tool definitions) / `llm.end` (output, finish reason, model version, token usage), and `tool.<name>.start` / `tool.<name>.end` with arguments and results. Content is sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

## Verify

Run the agent once, then `traces_list` with `agent=adk-agent` and `traces_get`.
