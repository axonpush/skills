# axonpush skills

AI agent tracing and LLM observability on OpenTelemetry, set up by your coding agent.

These skills teach a coding agent (Claude Code, Cursor, Codex and others) to add axonpush to an application: read the repository, wire the matching SDK integration or point the existing OpenTelemetry exporter at axonpush, get a publish key without copying secrets, and confirm the first trace over the axonpush MCP. Every model call, tool call and hand-off a run makes lands on one trace, in full.

From there the same agent can:

1. Turn chosen runs into de-identified, versioned training files you own, with lineage back to the source traces (`axonpush-exports`).
2. Check an agent's claimed results (a refund issued, a booking made) against your own system of record and alert on mismatches (`axonpush-outcome-checks`).
3. Build dashboards and alerts that fit the app (`axonpush-tailor-dashboard`), and debug failed or costly runs from the code (`axonpush-investigate`).

Tracing is passive: the skills never reroute model calls or change prompts, responses or side effects, and the SDKs fail open.

## Install

Claude Code (add the marketplace, then install the plugin from it):

```
/plugin marketplace add axonpush/skills
/plugin install axonpush@axonpush-plugins
```

GitHub Copilot CLI:

```
copilot plugin marketplace add axonpush/skills
copilot plugin install axonpush@axonpush-plugins
```

Gemini CLI:

```
gemini extensions install https://github.com/axonpush/skills
```

Any other agent (Cursor, Codex, OpenCode, Cline, Windsurf, and 40+ more) via [skills.sh](https://skills.sh):

```
npx skills add axonpush/skills
```

## Usage

The plugin connects the axonpush MCP server for you. Sign in through your agent
when it asks; there are no keys to copy. If you installed only the skills, add the
server yourself:

```
claude mcp add --transport http axonpush https://api.axonpush.xyz/mcp
```

Then ask your agent to run `/axonpush-integrate` (or, in chat-style hosts,
"run the axonpush-integrate skill"). Framework and logging sub-skills can be
invoked directly, for example `/axonpush-langchain`.

## Skills

| Skill | Purpose |
| --- | --- |
| `axonpush-integrate` | Tracing setup: detect the stack, pick the integration or OTLP path, get a key through a claim link, verify the first trace. |
| `axonpush-exports` | Choose traced runs worth keeping and export them as de-identified training files. |
| `axonpush-outcome-checks` | Check claimed agent outcomes against the system of record: contract, local tests, runtime connection, preview and apply. |
| `axonpush-tailor-dashboard` | SQL panel dashboards and alert rules over spans, logs and events; workspace activity views. |
| `axonpush-investigate` | Investigate a failed, slow or costly run, a recurring error or a stuck entity from trace evidence. |
| `otel-python`, `otel-ts`, `dotnet-otel` | Send existing OpenTelemetry over OTLP, or add GenAI spans with the SDK telemetry modules. |
| `langchain`, `deepagents`, `crewai`, `openai-agents`, `anthropic` | Python framework integrations. |
| `ts-langchain`, `ts-langgraph`, `ts-openai-agents`, `ts-anthropic`, `ts-vercel-ai`, `ts-llamaindex`, `ts-mastra`, `ts-google-adk` | TypeScript framework integrations. |
| `go` | Go: agent runs, slog logs and OpenTelemetry GenAI spans with the Go SDK. |
| `dotnet-semantic-kernel`, `dotnet-agents` | .NET: Semantic Kernel telemetry, and agent runs, model and tool calls with `client.Agents`. |
| `custom`, `ts-custom` | Trace custom agent loops and direct model calls with GenAI spans. |
| `logging`, `loguru`, `structlog`, `print-capture`, `pino`, `winston`, `console`, `dotnet-logging` | Logs on the same trace as the run. |
| `sentry` | Point an existing Sentry SDK at axonpush. |

Skills follow the current SDK source in [axonpush/sdks](https://github.com/axonpush/sdks)
(`axonpush` on PyPI, `@axonpush/sdk` on npm, `AxonPush`, `AxonPush.Otel` and
`AxonPush.SemanticKernel` on NuGet, and the `github.com/axonpush/sdks/packages/go` module) and the docs at https://docs.axonpush.xyz.
Where a feature is newer than the published package, the skill says so.

## Network access and credentials

- **MCP server:** `https://api.axonpush.xyz/mcp`, with OAuth sign-in or an axonpush API key. Tools follow the permissions of the account or key.
- **Your application:** once traced, it sends telemetry to `https://api.axonpush.xyz` with a publish key you save yourself.
- The plugin has no hooks and runs no background process. The skills never print or ask for a key.

## Local development

Both installers accept a path, so the plugin can be exercised end to end
before publishing:

```bash
# Claude Code, from a local checkout
claude
/plugin install --local ~/gits/axonpush-skills

# Cross-agent install from a local checkout
npx skills add ~/gits/axonpush-skills
```

CI runs `shellcheck` against the helpers and checks that every SKILL.md
has YAML frontmatter with a `name` matching its directory and a
`description`. To replicate locally:

```bash
shellcheck skills/axonpush-integrate/helpers/*.sh
for f in skills/*/SKILL.md; do
  awk '/^---/{n++; next} n==1' "$f" | python3 -c 'import sys, yaml; d = yaml.safe_load(sys.stdin); assert d["name"] and d["description"]' || echo "bad: $f"
done
```

## License

MIT. See [LICENSE](LICENSE).
