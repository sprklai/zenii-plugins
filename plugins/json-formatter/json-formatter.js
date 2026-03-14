#!/usr/bin/env node
const readline = require('readline');
const rl = readline.createInterface({ input: process.stdin, terminal: false });

function handleInfo() {
  return {
    name: "json-formatter",
    description: "Format, minify, or validate JSON strings",
    version: "1.0.0",
    parameters_schema: {
      type: "object",
      properties: {
        action: {
          type: "string",
          enum: ["format", "minify", "validate"],
          description: "format: pretty-print with indentation. minify: remove whitespace. validate: check if valid JSON"
        },
        json: {
          type: "string",
          description: "The JSON string to process"
        },
        indent: {
          type: "integer",
          description: "Number of spaces for indentation (format only, default 2)"
        }
      },
      required: ["action", "json"]
    }
  };
}

function handleExecute(params) {
  const action = params.action;
  const jsonStr = params.json;
  const indent = params.indent || 2;

  if (!jsonStr) {
    return { output: "Error: json parameter is required", success: false, metadata: null };
  }

  if (action === "validate") {
    try {
      JSON.parse(jsonStr);
      return { output: "Valid JSON", success: true, metadata: { valid: true } };
    } catch (e) {
      const posMatch = e.message.match(/position\s+(\d+)/i);
      const errorPos = posMatch ? parseInt(posMatch[1]) : null;
      const metadata = { valid: false };
      if (errorPos !== null) metadata.error_position = errorPos;
      return { output: `Invalid JSON: ${e.message}`, success: false, metadata };
    }
  }

  let parsed;
  try {
    parsed = JSON.parse(jsonStr);
  } catch (e) {
    const posMatch = e.message.match(/position\s+(\d+)/i);
    const errorPos = posMatch ? parseInt(posMatch[1]) : null;
    const metadata = { valid: false };
    if (errorPos !== null) metadata.error_position = errorPos;
    return { output: `Invalid JSON: ${e.message}`, success: false, metadata };
  }

  if (action === "format") {
    const formatted = JSON.stringify(parsed, null, indent);
    return { output: formatted, success: true, metadata: { bytes: Buffer.byteLength(formatted) } };
  }

  if (action === "minify") {
    const minified = JSON.stringify(parsed);
    return { output: minified, success: true, metadata: { bytes: Buffer.byteLength(minified) } };
  }

  return { output: `Error: unknown action '${action}'`, success: false, metadata: null };
}

rl.on('line', (line) => {
  line = line.trim();
  if (!line) return;

  let request;
  try {
    request = JSON.parse(line);
  } catch (e) {
    return;
  }

  const { method, params, id } = request;

  if (method === 'info') {
    console.log(JSON.stringify({ jsonrpc: "2.0", result: handleInfo(), id }));
  } else if (method === 'execute') {
    console.log(JSON.stringify({ jsonrpc: "2.0", result: handleExecute(params || {}), id }));
  } else if (method === 'shutdown') {
    console.log(JSON.stringify({ jsonrpc: "2.0", result: null, id }));
    process.exit(0);
  } else {
    console.log(JSON.stringify({ jsonrpc: "2.0", error: { code: -32601, message: "Method not found" }, id }));
  }
});
