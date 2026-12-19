# Private Agent Marketplace

Marketplace repo hosting portable plugins under `plugins/<name>/` for Claude
Code, Codex, and Antigravity. `AGENTS.md` defines the host-neutral maintenance
contract.

## Maintainer workflow

The source of truth is deliberately host-neutral:

- `marketplace/catalog.json` owns plugin ordering and availability policy.
- `plugins/<name>/plugin.json` is the portable Agent Plugins manifest.
- `plugins/<name>/capabilities.json` maps every skill workflow to Claude Code,
  Codex, and Antigravity support evidence.

Run `scripts/marketplace sync` to generate `.claude-plugin/marketplace.json`,
`.agents/plugins/marketplace.json`, `.agents/plugins.json`, compatibility
manifests inside each plugin (`.claude-plugin/plugin.json`,
`.codex-plugin/plugin.json`, and `.antigravity-plugin/plugin.json`), and
[`marketplace/support-matrix.md`](marketplace/support-matrix.md).
Generated files are byte-checked and must not be edited by hand.

```bash
scripts/marketplace sync
scripts/marketplace validate
scripts/marketplace test
scripts/verify-plugin-edits mentor
```

Create and release through the same primitive:

```bash
scripts/marketplace new <plugin-name>
scripts/marketplace publish <plugin-name> --bump patch|minor|major
```

`new` starts with a `multi-core` contract: all supported hosts (Claude Code,
Codex, and Antigravity) must be supported and name executable evidence.
`multi-core` and `multi-enhanced` (as well as legacy `dual-*`) releases fail
validation when any workflow loses support on any host. A genuinely
host-specific workflow must use `host-specialized` plus an owner, fallback,
expiry date, and exit criteria; expired waivers fail validation.

## Installation smoke checks

Claude Code validates each plugin with `claude plugin validate
plugins/<name>`. Codex can exercise the local marketplace in an isolated cache:

```bash
export CODEX_HOME="$(mktemp -d)"
codex plugin marketplace add "$PWD"
codex plugin add mentor@private-marketplace
codex plugin list
```

Antigravity can install any plugin directly from a local checkout or GitHub
subfolder URL, or load all catalog plugins live by inheriting
`.agents/plugins.json` in `~/.gemini/config/plugins.json` (or a workspace
`.agents/plugins.json`):

```bash
# Install one plugin globally in Antigravity
agy plugin install "$PWD/plugins/mentor"
agy plugin list

# Or test in an isolated disposable HOME cache
tmp_home="$(mktemp -d)"
HOME="$tmp_home" agy plugin install "$PWD/plugins/mentor"
HOME="$tmp_home" agy plugin list --json
rm -rf "$tmp_home"
```

```json
{
  "inherits": [
    {
      "path": "/absolute/path/to/private-claude-marketplace/.agents/plugins.json"
    }
  ]
}
```

Use a disposable `CODEX_HOME`, `CLAUDE_CONFIG_DIR`, or `HOME` for release
checks so an older personal cache cannot make a broken package appear healthy.
