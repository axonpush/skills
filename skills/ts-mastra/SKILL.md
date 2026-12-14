---
name: ts-mastra
description: Trace a Mastra 1.x app (`@mastra/core` 1.16 or later) with axonpush by registering `AxonPushMastraExporter` in Mastra's observability config. Exports every span Mastra produces (agent runs, model calls with messages and tokens, tool calls, workflow steps) plus logs, metrics, scores and feedback, with trace and span identity preserved. Use when a TypeScript project imports `@mastra/core`.
---

# axonpush + Mastra

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/mastra/

## Install and configure

`npm install @axonpush/sdk @mastra/core @mastra/observability` (Mastra 1.16 or later in the 1.x line).

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`, or the dashboard) and, for self-host only, `AXONPUSH_BASE_URL`. `new AxonPush()` reads them. No tenant id is needed: the key names its organisation.

## Wire it

Register the exporter once on the `Mastra` instance; agent and workflow code does not change:

```ts
import { Mastra } from "@mastra/core/mastra";
import { Observability } from "@mastra/observability";
import { AxonPush } from "@axonpush/sdk";
import { AxonPushMastraExporter } from "@axonpush/sdk/integrations/mastra";

const axonpush = new AxonPush();

export const mastra = new Mastra({
  agents: { supportAgent },
  observability: new Observability({
    configs: {
      default: {
        serviceName: "support-agent",
        exporters: [
          new AxonPushMastraExporter({
            client: axonpush,
            channelId: process.env.AXONPUSH_CHANNEL_ID!,
            serviceName: "support-agent",
            release: process.env.GIT_SHA,
          }),
        ],
      },
    },
  }),
});
```

If the project already has an `observability` block, add the exporter to its existing `exporters` array instead of replacing it. Options: `serviceName`, `serviceVersion`, `release`, `agentId` (default `"mastra"`).

`AxonPushMastraHooks` targets the older Mastra 0.10 hook surface and is deprecated; on Mastra 1.x use the exporter.

## What gets recorded

Each ended span (with its Mastra span type mapped to a semantic kind, model messages and token usage), logs as `app.log`, and metrics, scores and feedback as `custom` events with `metadata.signal`. Parent span ids are kept, so agent, model, tool and workflow step spans nest. Content is sent in full; only credentials and `redactKeys` are masked.

## Verify

Run an agent once, then `traces_list` with `service=support-agent` and `traces_get`.
