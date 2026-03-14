#!/usr/bin/env python3
import sys
import json
import csv
import statistics
import os


def handle_info():
    return {
        "name": "csv-analyzer",
        "description": "Analyze CSV files with statistics, preview, column descriptions, and filtering",
        "version": "1.0.0",
        "parameters_schema": {
            "type": "object",
            "properties": {
                "action": {
                    "type": "string",
                    "enum": ["stats", "head", "describe", "filter"],
                    "description": "stats: row/column counts + numeric summaries. head: first N rows. describe: column types and samples. filter: filter rows by column value"
                },
                "file": {
                    "type": "string",
                    "description": "Path to the CSV file"
                },
                "rows": {
                    "type": "integer",
                    "description": "Number of rows for head action (default 10)"
                },
                "column": {
                    "type": "string",
                    "description": "Column name for filter action"
                },
                "value": {
                    "type": "string",
                    "description": "Value to filter by"
                },
                "operator": {
                    "type": "string",
                    "enum": ["eq", "neq", "gt", "lt", "gte", "lte", "contains"],
                    "description": "Comparison operator for filter (default: eq)"
                }
            },
            "required": ["action", "file"]
        }
    }


def read_csv(filepath):
    if not os.path.isfile(filepath):
        return None, f"Error: file not found at {filepath}"
    with open(filepath, "r", newline="", encoding="utf-8-sig") as f:
        reader = csv.DictReader(f)
        rows = list(reader)
        headers = reader.fieldnames or []
    return {"rows": rows, "headers": headers}, None


def is_numeric(value):
    try:
        float(value)
        return True
    except (ValueError, TypeError):
        return False


def format_table(headers, rows):
    if not rows:
        return "(no rows)"
    col_widths = {h: len(h) for h in headers}
    for row in rows:
        for h in headers:
            col_widths[h] = max(col_widths[h], len(str(row.get(h, ""))))

    header_line = "| " + " | ".join(h.ljust(col_widths[h]) for h in headers) + " |"
    sep_line = "|" + "|".join("-" * (col_widths[h] + 2) for h in headers) + "|"
    data_lines = []
    for row in rows:
        data_lines.append("| " + " | ".join(str(row.get(h, "")).ljust(col_widths[h]) for h in headers) + " |")
    return "\n".join([header_line, sep_line] + data_lines)


def handle_execute(params):
    action = params.get("action", "")
    filepath = params.get("file", "")

    if not filepath:
        return {"output": "Error: file parameter is required", "success": False, "metadata": None}

    data, err = read_csv(filepath)
    if err:
        return {"output": err, "success": False, "metadata": None}

    rows = data["rows"]
    headers = data["headers"]

    if action == "stats":
        num_rows = len(rows)
        num_cols = len(headers)

        lines = [
            f"Rows: {num_rows}",
            f"Columns: {num_cols}",
            f"Headers: {', '.join(headers)}"
        ]

        numeric_cols = {}
        for h in headers:
            vals = [float(r[h]) for r in rows if r.get(h) and is_numeric(r[h])]
            if len(vals) > len(rows) * 0.5:
                numeric_cols[h] = vals

        if numeric_cols:
            lines.append("")
            lines.append("Numeric columns:")
            for col, vals in numeric_cols.items():
                mn = min(vals)
                mx = max(vals)
                mean = round(statistics.mean(vals), 1)
                med = round(statistics.median(vals), 1)
                if mn == int(mn) and mx == int(mx):
                    lines.append(f"  {col}: min={int(mn)} max={int(mx)} mean={mean} median={med}")
                else:
                    lines.append(f"  {col}: min={mn} max={mx} mean={mean} median={med}")

        return {"output": "\n".join(lines), "success": True, "metadata": {"rows": num_rows, "columns": num_cols}}

    if action == "head":
        n = params.get("rows", 10)
        try:
            n = int(n)
        except (ValueError, TypeError):
            n = 10
        subset = rows[:n]
        table = format_table(headers, subset)
        return {"output": table, "success": True, "metadata": {"rows_shown": len(subset)}}

    if action == "describe":
        lines = []
        for h in headers:
            vals = [r.get(h, "") for r in rows if r.get(h)]
            numeric_count = sum(1 for v in vals if is_numeric(v))
            col_type = "numeric" if numeric_count > len(vals) * 0.5 else "string"
            non_null = len(vals)
            samples = vals[:3]
            lines.append(f"{h}:")
            lines.append(f"  Type: {col_type}")
            lines.append(f"  Non-null: {non_null}/{len(rows)}")
            lines.append(f"  Samples: {', '.join(str(s) for s in samples)}")
        return {"output": "\n".join(lines), "success": True, "metadata": {"columns": len(headers)}}

    if action == "filter":
        column = params.get("column", "")
        value = params.get("value", "")
        op = params.get("operator", "eq")

        if not column:
            return {"output": "Error: column parameter is required for filter", "success": False, "metadata": None}
        if column not in headers:
            return {"output": f"Error: column '{column}' not found. Available: {', '.join(headers)}", "success": False, "metadata": None}

        filtered = []
        for row in rows:
            cell = row.get(column, "")
            match = False
            if op == "eq":
                match = cell == value
            elif op == "neq":
                match = cell != value
            elif op == "contains":
                match = value.lower() in cell.lower()
            elif op in ("gt", "lt", "gte", "lte"):
                try:
                    cell_f = float(cell)
                    val_f = float(value)
                    if op == "gt":
                        match = cell_f > val_f
                    elif op == "lt":
                        match = cell_f < val_f
                    elif op == "gte":
                        match = cell_f >= val_f
                    elif op == "lte":
                        match = cell_f <= val_f
                except (ValueError, TypeError):
                    match = False

            if match:
                filtered.append(row)

        table = format_table(headers, filtered)
        return {"output": f"{len(filtered)} rows matched\n\n{table}", "success": True, "metadata": {"matched_rows": len(filtered)}}

    return {"output": f"Error: unknown action '{action}'", "success": False, "metadata": None}


for line in sys.stdin:
    line = line.strip()
    if not line:
        continue

    try:
        request = json.loads(line)
    except json.JSONDecodeError:
        continue

    method = request.get("method")
    req_id = request.get("id")

    if method == "info":
        result = handle_info()
    elif method == "execute":
        result = handle_execute(request.get("params") or {})
    elif method == "shutdown":
        response = json.dumps({"jsonrpc": "2.0", "result": None, "id": req_id})
        print(response, flush=True)
        sys.exit(0)
    else:
        response = json.dumps({"jsonrpc": "2.0", "error": {"code": -32601, "message": "Method not found"}, "id": req_id})
        print(response, flush=True)
        continue

    response = json.dumps({"jsonrpc": "2.0", "result": result, "id": req_id})
    print(response, flush=True)
