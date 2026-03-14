#!/usr/bin/env node
const readline = require('readline');
const rl = readline.createInterface({ input: process.stdin, terminal: false });

function handleInfo() {
  return {
    name: "timestamp",
    description: "Convert timestamps between formats: epoch, ISO 8601, RFC 2822, and human-readable",
    version: "1.0.0",
    parameters_schema: {
      type: "object",
      properties: {
        action: {
          type: "string",
          enum: ["now", "convert", "diff"],
          description: "now: current time in all formats. convert: convert input to all formats. diff: time difference between two timestamps"
        },
        input: {
          type: "string",
          description: "Timestamp string or epoch number (for convert/diff)"
        },
        input2: {
          type: "string",
          description: "Second timestamp (for diff action)"
        },
        timezone: {
          type: "string",
          description: "IANA timezone (e.g., 'America/New_York'). Default: UTC"
        }
      },
      required: ["action"]
    }
  };
}

function parseTimestamp(input) {
  if (!input) return null;
  const str = String(input).trim();
  // Check if it's an epoch (all digits, optionally with leading minus)
  if (/^-?\d+$/.test(str)) {
    const num = parseInt(str, 10);
    // If less than 1e12, treat as seconds; otherwise milliseconds
    return num < 1e12 ? new Date(num * 1000) : new Date(num);
  }
  const d = new Date(str);
  return isNaN(d.getTime()) ? null : d;
}

function formatDate(date, timezone) {
  const tz = timezone || "UTC";
  const epoch = Math.floor(date.getTime() / 1000);
  const iso = date.toISOString();
  const rfc = date.toUTCString();

  let human;
  try {
    human = date.toLocaleString("en-US", {
      year: "numeric", month: "long", day: "numeric",
      hour: "numeric", minute: "2-digit",
      timeZone: tz, timeZoneName: "short"
    });
  } catch (e) {
    human = date.toLocaleString("en-US", {
      year: "numeric", month: "long", day: "numeric",
      hour: "numeric", minute: "2-digit",
      timeZone: "UTC", timeZoneName: "short"
    });
  }

  const output = `Epoch: ${epoch}\nISO 8601: ${iso}\nRFC 2822: ${rfc}\nHuman: ${human}`;
  const metadata = { epoch, iso };
  return { output, metadata };
}

function handleExecute(params) {
  const action = params.action;
  const timezone = params.timezone;

  if (action === "now") {
    const { output, metadata } = formatDate(new Date(), timezone);
    return { output, success: true, metadata };
  }

  if (action === "convert") {
    const date = parseTimestamp(params.input);
    if (!date) {
      return { output: `Error: could not parse timestamp '${params.input}'`, success: false, metadata: null };
    }
    const { output, metadata } = formatDate(date, timezone);
    return { output, success: true, metadata };
  }

  if (action === "diff") {
    const date1 = parseTimestamp(params.input);
    const date2 = parseTimestamp(params.input2);
    if (!date1) {
      return { output: `Error: could not parse first timestamp '${params.input}'`, success: false, metadata: null };
    }
    if (!date2) {
      return { output: `Error: could not parse second timestamp '${params.input2}'`, success: false, metadata: null };
    }

    let diffMs = Math.abs(date2.getTime() - date1.getTime());
    const diffSeconds = Math.floor(diffMs / 1000);
    const days = Math.floor(diffSeconds / 86400);
    const hours = Math.floor((diffSeconds % 86400) / 3600);
    const minutes = Math.floor((diffSeconds % 3600) / 60);
    const seconds = diffSeconds % 60;

    const parts = [];
    if (days > 0) parts.push(`${days} day${days !== 1 ? 's' : ''}`);
    if (hours > 0) parts.push(`${hours} hour${hours !== 1 ? 's' : ''}`);
    if (minutes > 0) parts.push(`${minutes} minute${minutes !== 1 ? 's' : ''}`);
    if (seconds > 0 || parts.length === 0) parts.push(`${seconds} second${seconds !== 1 ? 's' : ''}`);

    const diffHuman = parts.join(', ');
    const output = `Difference: ${diffHuman}`;
    return { output, success: true, metadata: { diff_seconds: diffSeconds, diff_human: diffHuman } };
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
