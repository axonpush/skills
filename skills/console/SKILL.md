---
name: console
description: Mirror `console.log`, `info`, `warn`, `error` and `debug` calls from Node.js or TypeScript agent code to axonpush as agent.log or app.log events, without changing terminal output, using `setupConsoleCapture`. Use when a JS/TS agent or tool writes free-form output with console calls and no structured logger.
---

# axonpush console capture

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/console/

`setupConsoleCapture` patches the console methods; the original still runs first, then each call is published as an OpenTelemetry-shaped log event. Lines are `agent.log` by default; pass `source: "app"` for a backend service. Prefer `pino` or `winston` when the project already uses one.

## Install and configure

`npm install @axonpush/sdk` (no peers). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`).

## Patch the console

```ts
import { AxonPush } from "@axonpush/sdk";
import { setupConsoleCapture } from "@axonpush/sdk/integrations/console";

const client = new AxonPush();
const capture = setupConsoleCapture({
  client,
  channelId: process.env.AXONPUSH_CHANNEL_ID!,
  agentId: "research-agent",
  serviceName: "research-agent",
});

console.log("agent starting up");
```

Everything printed is sent as is, so make sure the code does not log secrets or personal data the user does not want stored.

## Flush and restore

`await capture.flush()` at the end of a serverless invocation; `capture.unpatch()` restores the console (do it in test teardown); `await capture.close()` drains and restores on shutdown.

## Verify

Log one line, then check `events_search` or the run's trace.
