---
name: ts-openai-agents
description: Trace an OpenAI Agents JS app (`@openai/agents`) with axonpush using `AxonPushRunHooks`, attached to a `Runner`'s lifecycle events. Records agent starts and ends (instructions, model, tool definitions, output), tool calls with arguments and results, and hand-offs between agents on one trace. Use when a TypeScript project imports `@openai/agents` and calls `run()` or `runner.run()`.
---

# axonpush + OpenAI Agents JS

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/openai-agents/

## Install and configure

`npm install @axonpush/sdk @openai/agents`.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

Current `@openai/agents` releases expose run lifecycle hooks as events on `Runner` (`agent_start`, `agent_end`, `agent_tool_start`, `agent_tool_end`, `agent_handoff`); `run()` takes no `hooks` option. Forward those events to `AxonPushRunHooks`, with one hooks object and runner per run:

```ts
import { Agent, Runner } from "@openai/agents";
import { AxonPush } from "@axonpush/sdk";
import { AxonPushRunHooks } from "@axonpush/sdk/integrations/openai-agents";

const axonpush = new AxonPush();

export async function runAgent(agent: Agent, input: string) {
  const hooks = new AxonPushRunHooks({ client: axonpush, channelId: process.env.AXONPUSH_CHANNEL_ID! });
  const runner = new Runner();
  runner.on("agent_start", (ctx, agent) => void hooks.onAgentStart(ctx, agent));
  runner.on("agent_end", (ctx, agent, output) => void hooks.onAgentEnd(ctx, agent, output));
  runner.on("agent_tool_start", (ctx, agent, tool, details) => void hooks.onToolStart(ctx, agent, tool, details));
  runner.on("agent_tool_end", (ctx, agent, tool, result, details) => void hooks.onToolEnd(ctx, agent, tool, result, details));
  runner.on("agent_handoff", (ctx, from, to) => void hooks.onHandoff(ctx, from, to));
  return runner.run(agent, input);
}
```

If the project already shares one `Runner`, attach the listeners per run with `runner.on` and remove them with `runner.off` afterwards, or keep a runner per request; a long-lived hooks object puts every run on one trace. `hooks.task(goal, (taskId) => runner.run(...))` additionally records a declared task around the whole run. Events are attributed to each agent's own `name`; `agentId` is only the fallback (default `"openai-agent"`).

## What gets recorded

`agent.run.start` (agent name, model, instructions, tool definitions), `agent.run.end` (output), `tool.<name>.start` / `tool.<name>.end` with call ids, arguments and results, and `agent.handoff` with `from_agent` and `to_agent`. The JS hooks have no per-model-call event, so individual model requests and token counts are not recorded by this integration; tell the user about that gap. Content is sent in full; only credentials and `redactKeys` are masked. Events are published as they happen; there is nothing to flush.

## Verify

Run once, then `traces_list` with `agent=<agent name>` and `traces_get`.
