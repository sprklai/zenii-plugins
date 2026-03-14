# zenii-plugins

Official collection of example plugins for the Zenii AI assistant.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![CI](https://github.com/sprklai/zenii-plugins/actions/workflows/validate.yml/badge.svg)](https://github.com/sprklai/zenii-plugins/actions/workflows/validate.yml)

> **Note:** The Zenii plugin system is experimental. The JSON-RPC protocol and manifest format may change in future versions.

## What is Zenii?

[Zenii](https://github.com/sprklai/zenii) is an AI assistant with a plugin system that extends its capabilities through external tools written in any language. Plugins communicate with Zenii via newline-delimited JSON-RPC 2.0 over stdin/stdout, making it possible to write plugins in Python, Node.js, Bash, Rust, Go, C++, C#, Ruby, or any other language.

## Plugins

| Plugin | Language | Description | Permissions |
|--------|----------|-------------|-------------|
| [word-count](plugins/word-count/) | Python | Count words, characters, lines | None |
| [json-formatter](plugins/json-formatter/) | Node.js | Format, minify, validate JSON | None |
| [uuid-gen](plugins/uuid-gen/) | Bash | Generate UUID v4 identifiers | None |
| [timestamp](plugins/timestamp/) | Node.js | Epoch/ISO/RFC/human time conversion | None |
| [http-client](plugins/http-client/) | Rust | Make HTTP requests | Network |
| [hash-tool](plugins/hash-tool/) | Go | SHA-256/512/MD5 hashing | Filesystem |
| [base64-tool](plugins/base64-tool/) | C++ | Base64 encode/decode | None |
| [regex-tester](plugins/regex-tester/) | C# | Regex match/find/replace | None |
| [csv-analyzer](plugins/csv-analyzer/) | Python | CSV statistics and filtering | Filesystem |
| [color-converter](plugins/color-converter/) | Ruby | Hex/RGB/HSL/CSS color conversion | None |

## Quick Start

```bash
# Install a plugin from this repository
zenii plugin install https://github.com/sprklai/zenii-plugins.git

# Or install a specific plugin locally
git clone https://github.com/sprklai/zenii-plugins.git
zenii plugin install ./zenii-plugins/plugins/word-count --local

# List installed plugins
zenii plugin list

# Get plugin details
zenii plugin info word-count
```

## Building Compiled Plugins

Interpreted plugins (Python, Node.js, Bash, Ruby) work out of the box. Compiled plugins require building first:

```bash
# Rust plugins
cd plugins/http-client && ./build.sh

# Go plugins
cd plugins/hash-tool && ./build.sh

# C++ plugins
cd plugins/base64-tool && ./build.sh

# C# plugins
cd plugins/regex-tester && ./build.sh
```

## How Plugins Work

A plugin is a directory containing a `zenii-plugin.toml` manifest file and one or more executables. The manifest declares the plugin's metadata, tools, permissions, and optional skills.

Tools are executables that speak JSON-RPC 2.0 over stdin/stdout. Zenii spawns the plugin process, sends an `info` request to learn about the tool's capabilities and parameter schema, then sends `execute` requests whenever the AI agent needs to use the tool.

The plugin process is long-lived -- Zenii keeps it running across multiple `execute` calls for efficiency. When Zenii no longer needs the plugin, it sends a `shutdown` request and the plugin exits cleanly.

Permissions declared in the manifest (network access, filesystem paths, shell execution, credentials) inform Zenii's security policy. Zenii checks these declarations against the user's configured autonomy level before allowing tool execution.

## Best Practices

- Keep plugins focused -- one tool per plugin for simplicity
- Use stderr for debug/log output, never stdout (stdout is for JSON-RPC only)
- Handle unknown methods gracefully (return JSON-RPC error code -32601)
- Always flush stdout after writing a response
- Include a `parameters_schema` in the `info` response so the AI knows how to call your tool
- Test with the verification script (see [CONTRIBUTING.md](CONTRIBUTING.md))
- Prefer zero-dependency implementations when possible
- For compiled languages, include a `build.sh` script

## Creating Your Own Plugin

See the [template/](template/) directory for a starter template and [CONTRIBUTING.md](CONTRIBUTING.md) for a step-by-step guide.
