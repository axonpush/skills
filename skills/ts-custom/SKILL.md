---
name: ts-custom
description: Trace a TypeScript or Node.js agent that has no supported framework integration (its own agent loop, or direct calls to OpenAI, Gemini, Bedrock, Mistral or a local model) with axonpush's OpenTelemetry-native `@axonpush/sdk/telemetry`, recording each model and tool call as a standard gen_ai span with content and token usage. Also covers `events.publish` for one-off agent events. Use when JS/TS code calls a model directly and no other axonpush skill fits.
---

# Trace custom TypeScript agent code

Docs: https://docs.axonpush.xyz/sdk-ts/telemetry/

`@axonpush/sdk/telemetry` reuses the app's OpenTelemetry provider (or creates one), adds a batch processor and exports standard OTLP to `{AXONPUSH_BASE_URL}/v1/traces`, using the GenAI semantic conventions.

Do not double-instrument: if a framework integration or an OpenTelemetry instrumentation library already records a model call, do not also wrap it.

## Install and configure

```bash
npm install @axonpush/sdk @opentelemetry/api @opentelemetry/sdk-trace-base @opentelemetry/sdk-trace-node "@opentelemetry/exporter-trace-otlp-http@^0.223" "@opentelemetry/resources@^2"
```

Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), optional `AXONPUSH_BASE_URL` (self-host), `AXONPUSH_CHANNEL_ID` (optional: without it, spans land in the app's `otlp-traces` channel). No tenant id is needed.

## Configure once at startup

```ts
import { configureTelemetry } from "@axonpush/sdk/telemetry";

export const telemetry = await configureTelemetry({ serviceName: "my-agent", environment: "prod" });
export const tracer = telemetry.tracer();
```

Options: `baseUrl`, `apiKey`, `channelId`, `serviceName`, `environment`, `serviceVersion`, `tracerProvider`, `client`, `redactKeys`. It returns `{ flush, shutdown, tracer }`.

## Wrap each model call

```ts
import { genaiSpan, recordGenaiContent, recordGenaiResponse } from "@axonpush/sdk/telemetry";

const span = genaiSpan(tracer, { operation: "chat", requestModel: "gpt-4o", system: "openai", agentName: "support-agent" });
try {
  const response = await openai.chat.completions.create({ model: "gpt-4o", messages, tools });
  recordGenaiResponse(span, {
    responseModel: response.model,
    finishReasons: response.choices.map((c) => c.finish_reason),
    inputTokens: response.usage?.prompt_tokens,
    outputTokens: response.usage?.completion_tokens,
  });
  recordGenaiContent(span, {
    inputMessages: messages,
    outputMessages: [response.choices[0].message],
    toolDefinitions: tools,
    handle: telemetry,
  });
} finally {
  span.end();
}
```

You own the span lifecycle: always `span.end()` in `finally`. `genaiSpan` sets `gen_ai.operation.name`, `gen_ai.request.model`, `gen_ai.provider.name` (from `system`) and `gen_ai.agent.name`. `recordGenaiResponse` also takes `reasoningTokens`, `cacheReadTokens` and `cacheWriteTokens`. Map the provider's response fields to these options; the example uses the OpenAI client.

`genaiSpan` does not make the span active. To nest tool and model spans under one agent run span, use the OpenTelemetry API's `tracer.startActiveSpan("invoke_agent support-agent", async (run) => { ... run.end(); })`, set `gen_ai.operation.name` to `invoke_agent` on it, and record each tool call as a child span with `gen_ai.operation.name` `execute_tool`, `gen_ai.tool.name`, and `recordGenaiContent(span, { toolCallArguments, toolCallResult })`.

## Content

Content is recorded in full. Only credentials (secret-named keys, Bearer tokens, JWTs, `ak_` keys, private keys, secret URL query values) and `redactKeys` are masked. Ask the user before recording fields that hold personal data they do not want stored.

## Flush

`await telemetry.flush()` at the end of each serverless invocation; `await telemetry.shutdown()` on exit.

## One-off events

For a discrete agent event that is not a span, publish to the events API; it joins the active OpenTelemetry trace:

```ts
import { AxonPush } from "@axonpush/sdk";

const client = new AxonPush();
await client.events.publish({
  identifier: "refund.decided",
  payload: { amount: 40, reason: "duplicate charge" },
  channelId: process.env.AXONPUSH_CHANNEL_ID!,
  agentName: "support-agent",
  eventType: "agent.message",
});
```

## Verify

Run one request, then `traces_list` with `agent=support-agent` and `traces_get`; `spans_list` with `kind: "model"` should show the model, token counts and messages.
