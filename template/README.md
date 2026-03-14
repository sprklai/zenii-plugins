# Plugin Template

This is a starter template for creating Zenii plugins.

## Usage

1. Copy this directory to `plugins/my-plugin`:
   ```bash
   cp -r template/ plugins/my-plugin
   ```

2. Update `zenii-plugin.toml` with your plugin's name, description, and tool details.

3. Replace `run.sh` with your implementation in any language. The executable must:
   - Read JSON-RPC 2.0 requests from stdin (one per line)
   - Write JSON-RPC 2.0 responses to stdout (one per line)
   - Handle `info`, `execute`, and `shutdown` methods
   - Return error code `-32601` for unknown methods

4. See [CONTRIBUTING.md](../CONTRIBUTING.md) for the full development guide.
