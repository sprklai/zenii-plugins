# Contributing to zenii-plugins

Plugins can be written in any programming language. This guide walks you through creating a new plugin from scratch.

## Step 1: Create Plugin Directory

Start from the included template:

```bash
cp -r template/ plugins/my-plugin
```

## Step 2: Edit the Manifest

Update `zenii-plugin.toml` with your plugin's details:

```toml
[plugin]
name = "my-plugin"          # Alphanumeric, hyphens, underscores only
version = "1.0.0"           # Semver string
description = "What it does"

[[tools]]
name = "my-tool"
description = "What the tool does"
binary = "run.sh"           # Must be a relative path from plugin root
```

**Name constraints:** `plugin.name` must contain only alphanumeric characters, hyphens (`-`), and underscores (`_`). No spaces or special characters.

**Binary path:** `tools[*].binary` must be a relative path from the plugin root directory. Never use absolute paths.

## Step 3: Implement the JSON-RPC Handler

Your plugin must read newline-delimited JSON-RPC 2.0 from stdin and write responses to stdout. Here are minimal boilerplate examples for each language:

### Python

```python
#!/usr/bin/env python3
import sys, json

for line in sys.stdin:
    request = json.loads(line.strip())
    method, req_id = request["method"], request["id"]
    # dispatch method...
    print(json.dumps({"jsonrpc": "2.0", "result": result, "id": req_id}), flush=True)
```

### Node.js

```javascript
#!/usr/bin/env node
const readline = require('readline');
const rl = readline.createInterface({ input: process.stdin, terminal: false });

rl.on('line', (line) => {
  const { method, params, id } = JSON.parse(line.trim());
  // dispatch method...
  console.log(JSON.stringify({ jsonrpc: "2.0", result, id }));
});
```

### Bash

```bash
#!/usr/bin/env bash
while IFS= read -r line; do
    method=$(echo "$line" | grep -o '"method":"[^"]*"' | head -1 | cut -d'"' -f4)
    id=$(echo "$line" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)
    # dispatch method...
done
```

### Go

```go
scanner := bufio.NewScanner(os.Stdin)
for scanner.Scan() {
    var req Request
    json.Unmarshal(scanner.Bytes(), &req)
    // dispatch method...
    out, _ := json.Marshal(resp)
    fmt.Println(string(out))
}
```

### Rust

```rust
let stdin = io::stdin();
for line in stdin.lock().lines() {
    let req: Value = serde_json::from_str(&line.unwrap()).unwrap();
    // dispatch method...
    println!("{}", serde_json::to_string(&resp).unwrap());
}
```

### Ruby

```ruby
#!/usr/bin/env ruby
require 'json'
$stdin.each_line do |line|
  request = JSON.parse(line.strip)
  # dispatch method...
  puts JSON.generate(response)
  $stdout.flush
end
```

### C++

```cpp
std::string line;
while (std::getline(std::cin, line)) {
    auto req = json::parse(line);
    // dispatch method...
    std::cout << resp.dump() << std::endl;
}
```

### C#

```csharp
while (true) {
    var line = Console.ReadLine();
    if (line == null) break;
    using var doc = JsonDocument.Parse(line);
    // dispatch method...
    Console.WriteLine(response);
    Console.Out.Flush();
}
```

## Step 4: Handle the Three Methods

Every plugin must handle these three JSON-RPC methods:

### `info` -- Return Tool Metadata

Return your tool's name, description, version, and a JSON Schema describing accepted parameters:

```json
{
  "jsonrpc": "2.0",
  "result": {
    "name": "my-tool",
    "description": "What my tool does",
    "version": "1.0.0",
    "parameters_schema": {
      "type": "object",
      "properties": {
        "action": { "type": "string", "enum": ["do_something"] },
        "input": { "type": "string" }
      },
      "required": ["action"]
    }
  },
  "id": 1
}
```

### `execute` -- Run the Tool

Process the request parameters and return results:

```json
{
  "jsonrpc": "2.0",
  "result": {
    "output": "Human-readable result text",
    "success": true,
    "metadata": {}
  },
  "id": 2
}
```

### `shutdown` -- Clean Exit

Respond with `result: null` and exit with code 0:

```json
{"jsonrpc": "2.0", "result": null, "id": 3}
```

For unknown methods, return a JSON-RPC error with code `-32601`:

```json
{"jsonrpc": "2.0", "error": {"code": -32601, "message": "Method not found"}, "id": 4}
```

## Step 5: Test Your Plugin

```bash
# Make it executable (interpreted languages)
chmod +x plugins/my-plugin/run.sh

# Test info method
echo '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' | ./plugins/my-plugin/run.sh

# Test execute method
echo '{"jsonrpc":"2.0","method":"execute","params":{"action":"do_something","input":"hello"},"id":2}' | ./plugins/my-plugin/run.sh

# Run the validation script
./scripts/validate-plugin.sh plugins/my-plugin/run.sh
```

## Step 6: Install and Verify

```bash
zenii plugin install /path/to/plugins/my-plugin --local
zenii plugin info my-plugin
```

## Common Pitfalls

- **Writing debug output to stdout** -- Use stderr for logging. Stdout is reserved for JSON-RPC responses only.
- **Forgetting to flush stdout** -- Always flush after each response. Some languages buffer stdout by default.
- **Not handling the `shutdown` method** -- Your plugin must respond to shutdown and exit cleanly.
- **Using absolute paths in the manifest** -- `binary` and `file` paths must be relative to the plugin root.
- **Blocking stdin reads** -- Read line-by-line, not the entire stdin stream.
- **Forgetting build instructions** -- Compiled plugins should include a `build.sh` script.

## Submitting a Plugin

1. Fork this repository
2. Add your plugin to the `plugins/` directory
3. Ensure CI passes (JSON-RPC protocol validation)
4. Submit a pull request with a description of what your plugin does
