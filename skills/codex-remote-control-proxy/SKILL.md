---
name: codex-remote-control-proxy
description: Diagnose and safely work around Windows ChatGPT Remote Control WebSocket failures when ordinary desktop traffic works through a local proxy but QR pairing never appears.
---

# Windows ChatGPT Remote Control proxy diagnosis

Use this skill when ChatGPT Remote Control on Windows cannot finish setup or never
shows a host QR code, while ordinary ChatGPT traffic works through a local HTTP
proxy.

This is a transport diagnosis for ChatGPT Remote Control. It is separate from
the normal Responses WebSocket used by Codex tasks and separate from account or
workspace authorization.

## Evidence pattern

Collect evidence before changing state:

- The desktop app reaches ordinary HTTPS endpoints.
- The app-server log repeatedly names the Remote Control endpoint
  `wss://chatgpt.com/backend-api/wham/remote/control/server`.
- The Remote Control transport stays in `Connecting` and fails with Windows
  `os error 10060`.
- An intentionally incomplete WebSocket handshake sent explicitly through the
  local HTTP proxy receives an HTTP response such as `400 Bad Request`.
- The ChatGPT/Codex process tree does not contain effective
  `HTTP_PROXY`, `HTTPS_PROXY`, or `ALL_PROXY` values.

The combination means the proxy path can reach the endpoint, but the Remote
Control WebSocket client is attempting a direct connection or is not inheriting
the effective proxy configuration. A working web page alone is not enough
evidence.

Do not publish raw logs, cookies, authorization headers, account/workspace
identifiers, machine names, local usernames, real proxy ports, or database
backups.

## Narrow Windows workaround

Use process-scoped proxy variables only. Do not enable TUN, change Windows
global routes, set machine-wide proxy environment variables, or require a
special shortcut.

A generic process environment is:

```powershell
$env:HTTP_PROXY  = "http://127.0.0.1:<local-http-proxy-port>"
$env:HTTPS_PROXY = "http://127.0.0.1:<local-http-proxy-port>"
$env:ALL_PROXY   = "http://127.0.0.1:<local-http-proxy-port>"
$env:NO_PROXY    = "localhost,127.0.0.1,::1"
```

The variables must be present in the ChatGPT process tree that owns the Codex
app-server. A shell-only assignment is not proof that the already-running
desktop app inherited them.

On one Windows installation, loading the same four values from the user's
Codex environment file at cold start made Remote Control pairing succeed and
the QR code appear while preserving the normal ChatGPT entry point. Treat that
file-loading behavior as an environment-specific workaround, not a universal
OpenAI configuration contract. Verify the current desktop build before relying
on it.

## Verification

1. Confirm the local proxy listener is reachable without revealing its real
   port in a public report.
2. Compare direct access with an explicitly proxied request to the exact Remote
   Control WebSocket endpoint.
3. Redact the response and retain only the status class and transport outcome.
4. Start ChatGPT normally with the process-scoped values.
5. Check the app-server log for a successful Remote Control connection.
6. Complete pairing from the phone and confirm the host appears in Remote.
7. Remove the temporary process variables after the test if they were not
   persisted through an approved, user-controlled environment mechanism.

Changing proxy nodes is not a root-cause test if the application still bypasses
the proxy for the WebSocket. Do not modify DNS, hosts files, firewall rules,
TUN mode, or global routing while collecting this evidence.

## Account and workspace checks

The desktop and phone must use the same ChatGPT account and workspace. A
workspace permission or authentication error can be a separate blocker, but it
does not explain a repeated Remote Control WebSocket timeout when the transport
evidence above is present.

## Upstream reporting

The closest existing upstream report is
[openai/codex#38768](https://github.com/openai/codex/issues/38768). Add a
sanitized version-specific result there rather than opening a duplicate.

Official setup and prerequisite documentation:
[Remote connections](https://learn.chatgpt.com/docs/remote-connections).

This workaround was verified on one Windows desktop installation. It is not a
guarantee that every proxy supports authenticated WebSocket upgrades.
