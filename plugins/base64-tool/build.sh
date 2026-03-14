#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Download vendored nlohmann/json.hpp if not present
if [ ! -f vendor/nlohmann/json.hpp ]; then
    mkdir -p vendor/nlohmann
    curl -sL https://github.com/nlohmann/json/releases/download/v3.11.3/json.hpp \
        -o vendor/nlohmann/json.hpp
fi

make
