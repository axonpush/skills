---
name: winston
description: Ship winston log records to axonpush as OpenTelemetry-shaped app.log events with the transport from `createAxonPushWinstonTransport`. Use when a Node.js or TypeScript project logs with winston (`winston` in package.json).
---

# axonpush + winston

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/winston/

## Install and configure

`npm install @axonpush/sdk winston winston-transport` (winston 3, winston-transport 4; optional peers). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`). Optional `AXONPUSH_BASE_URL` for self-host.

## Build the transport

The factory is async (it imports `winston-transport` lazily) and returns `Promise<unknown>`, so cast at the call site:

```ts
import winston from "winston";
import { AxonPush } from "@axonpush/sdk";
import { createAxonPushWinstonTransport } from "@axonpush/sdk/integrations/winston";

const client = new AxonPush();
const axonpushTransport = (await createAxonPushWinstonTransport({
  client,
  channelId: process.env.AXONPUSH_CHANNEL_ID!,
  serviceName: "my-api",
})) as winston.transport;

const log = winston.createLogger({
  level: "info",
  transports: [new winston.transports.Console(), axonpushTransport],
});
log.info("user signed in", { userId: 42 });
```

Options beyond `client` and `channelId`: `serviceName`, `serviceVersion`, `environment`, `agentId`, `mode`, `queueSize`, `overflowPolicy`, `shutdownTimeoutMs`. Metadata becomes OpenTelemetry `attributes`; winston levels map to OTel severities.

## Flush

`log()` only enqueues. On serverless hosts call `await (axonpushTransport as any).flushAxonPush()` at the end of each invocation; `close()` drains on shutdown.

## Verify

Log one line, then check `events_search` or the run's trace.
