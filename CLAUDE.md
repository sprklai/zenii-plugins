# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Official collection of example plugins for the **Zenii AI assistant** (`sprklai/zenii-plugins`). Plugins communicate with Zenii via **newline-delimited JSON-RPC 2.0** over stdin/stdout. Each plugin is a long-lived child process that implements three methods: `info`, `execute`, and `shutdown`.

The plugin system is **experimental**. The repository is currently in a specification/planning phase — `plan.md` is the authoritative spec for all implementation details.

## Repository Structure

```
plugins/           # 10 example plugins, each in its own directory
  word-count/      # Python — text analysis (includes a skill file)
  json-formatter/  # Node.js — JSON format/minify/validate
  uuid-gen/        # Bash — UUID v4 generation
  timestamp/       # Node.js — time format conversion
  http-client/     # Rust — HTTP requests
  hash-tool/       # Go — SHA-256/512/MD5 hashing
  base64-tool/     # C++ — Base64 encode/decode
  regex-tester/    # C# (.NET) — regex operations
  csv-analyzer/    # Python — CSV statistics/filtering
  color-converter/ # Ruby — color format conversion
template/          # Starter template for new plugins
scripts/           # validate-plugin.sh — protocol verification
.github/workflows/ # CI: validate.yml — JSON-RPC protocol tests
```

Each plugin directory must contain a `zenii-plugin.toml` manifest and the executable referenced in `tools[*].binary`.

## Testing & Validation

**Validate a single plugin's JSON-RPC protocol:**
```bash
./scripts/validate-plugin.sh plugins/<name>/<binary>
```

**Manual protocol tests (pipe JSON-RPC to stdin):**
```bash
# info method
echo '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' | python3 plugins/word-count/word-count.py

# execute method
echo '{"jsonrpc":"2.0","method":"execute","params":{"action":"count","text":"hello world"},"id":2}' | python3 plugins/word-count/word-count.py

# shutdown method
echo '{"jsonrpc":"2.0","method":"shutdown","params":null,"id":3}' | python3 plugins/word-count/word-count.py

# unknown method (should return -32601)
echo '{"jsonrpc":"2.0","method":"foobar","params":null,"id":99}' | python3 plugins/word-count/word-count.py
```

**Validate all interpreted plugins:**
```bash
for plugin in uuid-gen word-count json-formatter timestamp csv-analyzer color-converter; do
  echo "=== $plugin ==="
  ./scripts/validate-plugin.sh plugins/$plugin/$(grep 'binary' plugins/$plugin/zenii-plugin.toml | head -1 | cut -d'"' -f2)
done
```

**Build compiled plugins before testing:**
- Rust (`http-client`): `cd plugins/http-client && cargo build --release`
- Go (`hash-tool`): `cd plugins/hash-tool && go build -o hash-tool`
- C++ (`base64-tool`): `cd plugins/base64-tool && g++ -std=c++17 -O2 -o base64-tool base64-tool.cpp -I vendor`
- C# (`regex-tester`): `cd plugins/regex-tester && dotnet build -c Release`

## JSON-RPC 2.0 Protocol

Every plugin must implement these three methods over stdin/stdout:

1. **`info`** — Returns tool metadata including `name`, `description`, `version`, and `parameters_schema` (JSON Schema)
2. **`execute`** — Runs the tool; returns `{output, success, metadata}`
3. **`shutdown`** — Plugin responds with `result: null` then exits with code 0

Critical rules:
- Each message is a single line terminated by `\n`
- Only JSON-RPC goes to stdout; use **stderr** for logging/debug
- **Flush stdout** after every response
- Unknown methods must return error code `-32601`
- Execute timeout: 60s. Idle process timeout: 300s. Max restart attempts: 3

## Plugin Manifest (`zenii-plugin.toml`)

Required fields: `plugin.name` (alphanumeric, hyphens, underscores only), `plugin.version` (semver), `plugin.description`. Tool `binary` and skill `file` paths must be **relative** to the plugin root.

## Build Order

**Phase 1** — Repository scaffolding: LICENSE, README, CONTRIBUTING, template, CI, validate script
**Phase 2** — Interpreted plugins (no build step): uuid-gen, word-count, json-formatter, timestamp, csv-analyzer, color-converter
**Phase 3** — Compiled plugins: http-client (Rust), hash-tool (Go), base64-tool (C++), regex-tester (C#)

## Key Conventions

- Interpreted scripts must have shebangs (`#!/usr/bin/env python3`, `#!/usr/bin/env node`, etc.) and be `chmod +x`
- Compiled plugins produce a single binary — no shebang needed
- All plugins use stdlib only (no external dependencies) except: Rust uses `serde`, `serde_json`, `ureq`; C++ vendors `nlohmann/json.hpp`
- The `plan.md` file is the single source of truth for plugin specifications, parameter schemas, and expected responses
