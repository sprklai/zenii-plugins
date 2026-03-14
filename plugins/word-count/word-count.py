#!/usr/bin/env python3
import sys
import json
import re


def handle_info():
    return {
        "name": "word-count",
        "description": "Count words, characters, lines, sentences, and paragraphs in text",
        "version": "1.0.0",
        "parameters_schema": {
            "type": "object",
            "properties": {
                "action": {
                    "type": "string",
                    "enum": ["count", "detailed"],
                    "description": "count: basic word/char/line counts. detailed: adds sentences, paragraphs, avg word length, reading time"
                },
                "text": {
                    "type": "string",
                    "description": "The text to analyze"
                }
            },
            "required": ["action", "text"]
        }
    }


def handle_execute(params):
    action = params.get("action", "")
    text = params.get("text", "")

    if action not in ("count", "detailed"):
        return {"output": f"Error: unknown action '{action}'", "success": False, "metadata": None}

    if not text:
        return {"output": "Error: text parameter is required", "success": False, "metadata": None}

    words = len(text.split())
    characters = len(text)
    lines = text.count("\n") + 1 if text else 0

    if action == "count":
        output = f"Words: {words}\nCharacters: {characters}\nLines: {lines}"
        metadata = {"words": words, "characters": characters, "lines": lines}
        return {"output": output, "success": True, "metadata": metadata}

    # detailed action
    sentences = len([s for s in re.split(r'[.!?]+(?:\s|$)', text) if s.strip()])
    paragraphs = len([p for p in re.split(r'\n\s*\n', text) if p.strip()])
    if paragraphs == 0:
        paragraphs = 1 if text.strip() else 0

    word_lengths = [len(w) for w in text.split()]
    avg_word_length = round(sum(word_lengths) / len(word_lengths), 1) if word_lengths else 0

    reading_time_seconds = round(words / 200 * 60)
    if reading_time_seconds < 60:
        reading_time_str = f"~{reading_time_seconds} sec"
    else:
        reading_time_str = f"~{round(reading_time_seconds / 60)} min"

    output = (
        f"Words: {words}\n"
        f"Characters: {characters}\n"
        f"Lines: {lines}\n"
        f"Sentences: {sentences}\n"
        f"Paragraphs: {paragraphs}\n"
        f"Avg word length: {avg_word_length}\n"
        f"Reading time: {reading_time_str}"
    )
    metadata = {
        "words": words,
        "characters": characters,
        "lines": lines,
        "sentences": sentences,
        "paragraphs": paragraphs,
        "avg_word_length": avg_word_length,
        "reading_time_seconds": reading_time_seconds
    }
    return {"output": output, "success": True, "metadata": metadata}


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
