#!/bin/zsh
# With `connectors`: reads connectors.catalog, list, accounts, policy.get and tools (one slug) on crew-test and records scrubbed Tests/fixtures/connectors/*.v1.0.0.json; writes nothing on the server.
# With `gallery`: adds the gallery's GitHub (fake token), Zapier and Granola entries to a throwaway crew-test-gallery bot, checks the stored config holds only a key reference and that sign-in returns an authorization URL, then deletes the bot.
# With `toollist`: adds deepwiki to crew-test and checks platform_toolsets.cli follows add, disable, enable and remove, records Tests/fixtures/mcp/config-toollist.v0.23.6.json and restores the original list.
# With `addto`: adds deepwiki, a dummy API Key server and linear to crew-test, then to two throwaway crew-test-add-* bots (one with its own dummy key), records Tests/fixtures/mcp/config-raw-target.v0.23.1.json and deletes everything.
# Connection page edit probe against the real server, crew-test only: adds deepwiki and a dummy API Key server, switches a tool, changes an address, rotates the dummy key, records Tests/fixtures/mcp/config-raw.v0.23.1.json, then removes both and the dummy key.
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$(mktemp -d)"
S="$ROOT/Sources"
swiftc -swift-version 6 -default-isolation MainActor -enable-upcoming-feature NonisolatedNonsendingByDefault -enable-upcoming-feature InferIsolatedConformances \
  "$S/Gateway.swift" "$S/GatewayTypes.swift" "$S/Hermes.swift" "$S/Inspector/MCP.swift" "$S/Inspector/ConnectionGallery.swift" \
  "$(dirname "$0")/main.swift" -o "$OUT/connectionprobe"
set -a
source "${CREW_ENV_TEST:-$ROOT/.env.test}"
set +a
"$OUT/connectionprobe" "$@"
