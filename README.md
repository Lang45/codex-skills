# Codex HTTP Fallback Skill

A single reusable Codex Skill that diagnoses repeated Responses WebSocket reconnects and, for a native ChatGPT/Codex subscription, lets other users safely adopt the corrected HTTP-only fallback.

## Install

Clone this repository, then copy either skill directory into the user's discoverable skills directory:

```powershell
git clone https://github.com/Lang45/codex-skills.git
Copy-Item -Recurse .\codex-skills\skills\codex-http-fallback "$env:USERPROFILE\.agents\skills\"
```

Restart Codex after installing or changing the Skill.

The HTTP fallback skill is for a native ChatGPT/Codex subscription. It does not configure a third-party API key or invent a proxy port. Review the dry-run output before applying its configuration change.

## Apply the HTTP fallback

After installing `codex-http-fallback`, use its bundled script from PowerShell:

```powershell
$script = "$env:USERPROFILE\.agents\skills\codex-http-fallback\scripts\enable-http-fallback.ps1"
pwsh -NoProfile -ExecutionPolicy Bypass -File $script -DryRun
pwsh -NoProfile -ExecutionPolicy Bypass -File $script
```

The script backs up `config.toml`, selects `openai_http`, sets `wire_api = "responses"`, requires the native OpenAI login, and disables Responses WebSocket transport. It refuses to overwrite conflicting duplicate provider settings. After applying it, fully restart Codex and create a new task; an already-open task keeps the provider selected when that task was created.

For a third-party relay or proxy, use that provider's documented base URL and credentials instead; this Skill deliberately does not guess proxy ports or write `.env` files.

## License

MIT. See [LICENSE](LICENSE).

