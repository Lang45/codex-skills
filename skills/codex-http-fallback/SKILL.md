---
name: codex-http-fallback
description: Diagnose and safely apply the native-subscription HTTP fallback when Codex repeatedly reconnects, reports request timeouts, or cannot establish Responses WebSocket connections. Use for Codex CLI or desktop troubleshooting; do not use this native-auth fix for third-party API providers.
---

# Codex HTTP Fallback

Use this skill when Codex shows `正在重新连接`, `request timed out`, or `Responses WebSocket timed out` and ordinary HTTP reachability may still work.

This skill has two modes:

- Diagnose only when the user asks for an explanation or report.
- Apply the fix only when the user explicitly asks to repair or adopt the HTTP fallback.

## Decide which provider is in scope

First distinguish the authentication path:

- **Native ChatGPT/Codex subscription:** use the custom provider below with `requires_openai_auth = true`.
- **Third-party API, relay, or proxy endpoint:** do not use the native-auth block. Configure that provider's `base_url` and `env_key` according to its API documentation; proxy environment variables alone do not define an API provider.

Never copy, print, or store access tokens, API keys, or bearer values.

## Collect bounded evidence before changing anything

Run read-only checks first:

```powershell
codex doctor --summary --ascii
```

On Windows, inspect the actual system proxy and listener rather than assuming an example port:

```powershell
$internetSettings = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
[pscustomobject]@{
  ProxyEnable = $internetSettings.ProxyEnable
  ProxyServer = $internetSettings.ProxyServer
}

Get-NetTCPConnection -ErrorAction SilentlyContinue |
  Where-Object { $_.RemotePort -eq <actual-port> -or $_.LocalPort -eq <actual-port> }
```

Interpret the evidence carefully:

- `doctor` showing HTTP reachability does not prove WebSocket support.
- `doctor` showing `Responses WebSocket is not enabled for the active provider` means the fallback is active, not that the network is broken.
- A desktop task may retain its provider choice from task creation. A CLI doctor run can load the current config while an existing desktop task still uses the old provider.
- After changing the provider, verify with a newly created desktop task. Restarting alone does not migrate an existing task.

## Apply the native-subscription fix

Use the bundled `scripts/enable-http-fallback.ps1` for a user-level `config.toml` update. Run the dry run first:

```powershell
pwsh -File .\scripts\enable-http-fallback.ps1 -DryRun
```

If the preview is correct, apply it:

```powershell
pwsh -File .\scripts\enable-http-fallback.ps1
```

The script must:

- back up `config.toml` before changing it;
- add `model_provider = "openai_http"` at the TOML top level, before the first table header;
- add exactly one `[model_providers.openai_http]` table with `wire_api = "responses"`, `requires_openai_auth = true`, and `supports_websockets = false`;
- reject conflicting duplicate keys or an existing incompatible provider instead of overwriting them;
- leave existing sandbox, MCP, model, approval, and proxy settings untouched;
- never write `~/.codex/.env`, invent a proxy port, or mutate protected `WindowsApps` files.

The effective configuration is:

```toml
model_provider = "openai_http"

[model_providers.openai_http]
name = "OpenAI HTTP"
wire_api = "responses"
requires_openai_auth = true
supports_websockets = false
```

The provider block is a transport workaround for native authentication. It does not turn a subscription into an API-key relay.

## Verify and hand off

After applying the change, run:

```powershell
codex doctor --summary --ascii
```

The expected transport lines are:

```text
[ok] websocket    Responses WebSocket is not enabled for the active provider
[ok] reachability active provider endpoints are reachable over HTTP
```

Then fully restart the Codex desktop app and create a new task. Test with a short prompt. Do not use an old task to judge the change because its provider may still be stored as `openai`.

If a new task still times out with the fallback active, inspect HTTP/TLS/proxy routing next. If the user wants the original WebSocket transport restored, remove the custom provider and use a route that demonstrably supports authenticated WebSocket upgrades.

## Official references

- Configuration reference: <https://learn.chatgpt.com/docs/config-file/config-reference>
- Advanced custom providers: <https://learn.chatgpt.com/docs/config-file/config-advanced>
- Environment variables: <https://learn.chatgpt.com/docs/config-file/environment-variables>

