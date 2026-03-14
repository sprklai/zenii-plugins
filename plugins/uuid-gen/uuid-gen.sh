#!/usr/bin/env bash
set -euo pipefail

generate_uuid() {
    if [ -f /proc/sys/kernel/random/uuid ]; then
        cat /proc/sys/kernel/random/uuid
    elif command -v uuidgen &>/dev/null; then
        uuidgen | tr '[:upper:]' '[:lower:]'
    else
        # Pure bash fallback using /dev/urandom
        local hex
        hex=$(od -An -tx1 -N16 /dev/urandom | tr -d ' \n')
        # Set version 4 (bits 12-15 of time_hi_and_version)
        local v4="${hex:0:12}4${hex:13:3}"
        # Set variant (bits 6-7 of clock_seq_hi to 10)
        local byte8=$((16#${hex:16:2}))
        byte8=$(( (byte8 & 0x3f) | 0x80 ))
        local variant
        variant=$(printf '%02x' $byte8)
        local final="${v4}${variant}${hex:18:14}"
        echo "${final:0:8}-${final:8:4}-${final:12:4}-${final:16:4}-${final:20:12}"
    fi
}

while IFS= read -r line; do
    method=$(echo "$line" | grep -o '"method":"[^"]*"' | head -1 | cut -d'"' -f4)
    id=$(echo "$line" | grep -o '"id":[0-9]*' | head -1 | cut -d: -f2)

    case "$method" in
        info)
            echo "{\"jsonrpc\":\"2.0\",\"result\":{\"name\":\"uuid-gen\",\"description\":\"Generate one or more UUID v4 identifiers\",\"version\":\"1.0.0\",\"parameters_schema\":{\"type\":\"object\",\"properties\":{\"action\":{\"type\":\"string\",\"enum\":[\"generate\"],\"description\":\"generate: produce UUID v4 values\"},\"count\":{\"type\":\"integer\",\"description\":\"Number of UUIDs to generate (default 1, max 100)\"}},\"required\":[\"action\"]}},\"id\":$id}"
            ;;
        execute)
            count=$(echo "$line" | grep -o '"count":[0-9]*' | head -1 | cut -d: -f2 2>/dev/null || echo "")
            if [ -z "$count" ] || [ "$count" -lt 1 ] 2>/dev/null; then
                count=1
            fi
            if [ "$count" -gt 100 ] 2>/dev/null; then
                count=100
            fi

            uuids=""
            for ((i=0; i<count; i++)); do
                uuid=$(generate_uuid)
                if [ -z "$uuids" ]; then
                    uuids="$uuid"
                else
                    uuids="$uuids\\n$uuid"
                fi
            done

            echo "{\"jsonrpc\":\"2.0\",\"result\":{\"output\":\"$uuids\",\"success\":true,\"metadata\":{\"count\":$count}},\"id\":$id}"
            ;;
        shutdown)
            echo "{\"jsonrpc\":\"2.0\",\"result\":null,\"id\":$id}"
            exit 0
            ;;
        *)
            echo "{\"jsonrpc\":\"2.0\",\"error\":{\"code\":-32601,\"message\":\"Method not found\"},\"id\":$id}"
            ;;
    esac
done
