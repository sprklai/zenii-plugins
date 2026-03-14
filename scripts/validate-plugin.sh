#!/usr/bin/env bash
set -euo pipefail

# Usage: ./scripts/validate-plugin.sh <path-to-binary>
# Validates JSON-RPC 2.0 protocol compliance for a Zenii plugin.
# Returns exit code 0 if all checks pass, 1 otherwise.

if [ $# -lt 1 ]; then
    echo "Usage: $0 <path-to-binary>"
    exit 1
fi

BINARY="$1"
PASS=0
FAIL=0

check() {
    local name="$1"
    local input="$2"
    local expected_field="$3"
    local response

    response=$(echo "$input" | "$BINARY" 2>/dev/null | head -1)

    if [ -z "$response" ]; then
        echo "  FAIL: $name — no response received"
        FAIL=$((FAIL + 1))
        return 1
    fi

    if echo "$response" | grep -qF -- "$expected_field"; then
        echo "  PASS: $name"
        PASS=$((PASS + 1))
        return 0
    else
        echo "  FAIL: $name — expected '$expected_field' in response"
        echo "        Got: $response"
        FAIL=$((FAIL + 1))
        return 1
    fi
}

echo "Validating: $BINARY"
echo ""

# Check 1: info method returns valid response
echo "[1/4] Testing info method..."
check "info returns name" \
    '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' \
    '"name"'

check "info returns description" \
    '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' \
    '"description"'

check "info returns version" \
    '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' \
    '"version"'

check "info returns parameters_schema" \
    '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' \
    '"parameters_schema"'

# Check 2: execute method returns valid response
echo ""
echo "[2/4] Testing execute method..."
check "execute returns output" \
    '{"jsonrpc":"2.0","method":"execute","params":{"action":"test"},"id":2}' \
    '"output"'

check "execute returns success" \
    '{"jsonrpc":"2.0","method":"execute","params":{"action":"test"},"id":2}' \
    '"success"'

# Check 3: shutdown method causes clean exit
echo ""
echo "[3/4] Testing shutdown method..."
SHUTDOWN_RESPONSE=$(printf '%s\n%s\n' \
    '{"jsonrpc":"2.0","method":"info","params":null,"id":1}' \
    '{"jsonrpc":"2.0","method":"shutdown","params":null,"id":2}' \
    | "$BINARY" 2>/dev/null)
SHUTDOWN_EXIT=$?

SHUTDOWN_LINES=$(echo "$SHUTDOWN_RESPONSE" | wc -l)
SHUTDOWN_LAST=$(echo "$SHUTDOWN_RESPONSE" | tail -1)

if [ "$SHUTDOWN_LINES" -ge 2 ] && echo "$SHUTDOWN_LAST" | grep -q '"result"'; then
    echo "  PASS: shutdown returns response"
    PASS=$((PASS + 1))
else
    echo "  FAIL: shutdown — expected 2+ response lines with result"
    echo "        Got $SHUTDOWN_LINES lines: $SHUTDOWN_RESPONSE"
    FAIL=$((FAIL + 1))
fi

if [ "$SHUTDOWN_EXIT" -eq 0 ]; then
    echo "  PASS: shutdown exits cleanly (code 0)"
    PASS=$((PASS + 1))
else
    echo "  FAIL: shutdown — process exited with code $SHUTDOWN_EXIT"
    FAIL=$((FAIL + 1))
fi

# Check 4: unknown method returns -32601
echo ""
echo "[4/4] Testing unknown method..."
check "unknown method returns error -32601" \
    '{"jsonrpc":"2.0","method":"foobar","params":null,"id":99}' \
    '-32601'

# Summary
echo ""
TOTAL=$((PASS + FAIL))
echo "Results: $PASS/$TOTAL passed"

if [ "$FAIL" -gt 0 ]; then
    echo "FAILED: $FAIL check(s) did not pass"
    exit 1
else
    echo "ALL CHECKS PASSED"
    exit 0
fi
