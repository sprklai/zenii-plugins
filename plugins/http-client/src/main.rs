use serde_json::{json, Value};
use std::io::{self, BufRead, Write};
use std::time::Instant;

fn handle_info() -> Value {
    json!({
        "name": "http-client",
        "description": "Make HTTP requests with configurable method, headers, and body",
        "version": "1.0.0",
        "parameters_schema": {
            "type": "object",
            "properties": {
                "action": {
                    "type": "string",
                    "enum": ["request"],
                    "description": "Make an HTTP request"
                },
                "method": {
                    "type": "string",
                    "enum": ["GET", "POST", "PUT", "DELETE", "PATCH", "HEAD"],
                    "description": "HTTP method"
                },
                "url": {
                    "type": "string",
                    "description": "The URL to request"
                },
                "headers": {
                    "type": "object",
                    "description": "Optional HTTP headers as key-value pairs"
                },
                "body": {
                    "type": "string",
                    "description": "Optional request body"
                },
                "timeout_secs": {
                    "type": "integer",
                    "description": "Request timeout in seconds (default 30)"
                }
            },
            "required": ["action", "method", "url"]
        }
    })
}

fn handle_execute(params: &Value) -> Value {
    let method = params.get("method").and_then(|v| v.as_str()).unwrap_or("GET");
    let url = match params.get("url").and_then(|v| v.as_str()) {
        Some(u) => u,
        None => {
            return json!({
                "output": "Error: url parameter is required",
                "success": false,
                "metadata": null
            });
        }
    };

    let timeout = params
        .get("timeout_secs")
        .and_then(|v| v.as_u64())
        .unwrap_or(30);

    let agent = ureq::AgentBuilder::new()
        .timeout(std::time::Duration::from_secs(timeout))
        .build();

    let mut request = match method.to_uppercase().as_str() {
        "GET" => agent.get(url),
        "POST" => agent.post(url),
        "PUT" => agent.put(url),
        "DELETE" => agent.delete(url),
        "PATCH" => agent.request("PATCH", url),
        "HEAD" => agent.head(url),
        _ => {
            return json!({
                "output": format!("Error: unsupported HTTP method '{}'", method),
                "success": false,
                "metadata": null
            });
        }
    };

    if let Some(headers) = params.get("headers").and_then(|v| v.as_object()) {
        for (key, value) in headers {
            if let Some(val_str) = value.as_str() {
                request = request.set(key, val_str);
            }
        }
    }

    let start = Instant::now();
    let body_str = params.get("body").and_then(|v| v.as_str());

    let result = if let Some(body) = body_str {
        request.send_string(body)
    } else {
        request.call()
    };

    let elapsed_ms = start.elapsed().as_millis() as u64;

    match result {
        Ok(response) => {
            let status = response.status();
            let content_type = response
                .header("content-type")
                .unwrap_or("unknown")
                .to_string();
            let status_text = response.status_text().to_string();

            let body = if method.to_uppercase() == "HEAD" {
                String::new()
            } else {
                response.into_string().unwrap_or_default()
            };

            let output = format!(
                "HTTP {} {}\nContent-Type: {}\n\n{}",
                status, status_text, content_type, body
            );

            json!({
                "output": output,
                "success": true,
                "metadata": {
                    "status_code": status,
                    "content_type": content_type,
                    "response_time_ms": elapsed_ms
                }
            })
        }
        Err(ureq::Error::Status(status, response)) => {
            let content_type = response
                .header("content-type")
                .unwrap_or("unknown")
                .to_string();
            let body = response.into_string().unwrap_or_default();

            let output = format!(
                "HTTP {} Error\nContent-Type: {}\n\n{}",
                status, content_type, body
            );

            json!({
                "output": output,
                "success": true,
                "metadata": {
                    "status_code": status,
                    "content_type": content_type,
                    "response_time_ms": elapsed_ms
                }
            })
        }
        Err(e) => {
            json!({
                "output": format!("Error: {}", e),
                "success": false,
                "metadata": {
                    "response_time_ms": elapsed_ms
                }
            })
        }
    }
}

fn main() {
    let stdin = io::stdin();
    let stdout = io::stdout();
    let mut stdout = stdout.lock();

    for line in stdin.lock().lines() {
        let line = match line {
            Ok(l) => l,
            Err(_) => break,
        };
        let line = line.trim().to_string();
        if line.is_empty() {
            continue;
        }

        let request: Value = match serde_json::from_str(&line) {
            Ok(v) => v,
            Err(_) => continue,
        };

        let method = request.get("method").and_then(|v| v.as_str()).unwrap_or("");
        let id = request.get("id").cloned().unwrap_or(Value::Null);

        let response = match method {
            "info" => json!({"jsonrpc": "2.0", "result": handle_info(), "id": id}),
            "execute" => {
                let params = request.get("params").cloned().unwrap_or(json!({}));
                json!({"jsonrpc": "2.0", "result": handle_execute(&params), "id": id})
            }
            "shutdown" => {
                let resp = json!({"jsonrpc": "2.0", "result": null, "id": id});
                let _ = writeln!(stdout, "{}", resp);
                let _ = stdout.flush();
                std::process::exit(0);
            }
            _ => json!({"jsonrpc": "2.0", "error": {"code": -32601, "message": "Method not found"}, "id": id}),
        };

        let _ = writeln!(stdout, "{}", response);
        let _ = stdout.flush();
    }
}
