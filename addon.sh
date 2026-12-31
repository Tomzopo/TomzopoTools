#!/bin/bash
# Runs the addon's tools, which are in Rust: see tools/src/addon.rs. `cargo addon` does the same without Bash.
set -euo pipefail
cd "$(dirname "$0")"
command -v cargo >/dev/null || { echo "The tools need Rust: see https://rustup.rs" >&2; exit 1; }
exec cargo run -q --locked --manifest-path tools/Cargo.toml -- "$@"
