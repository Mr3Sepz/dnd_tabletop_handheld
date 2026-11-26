# Gemeinsame Einstellungen für Testserver und Testläufe (wird von den Skripten eingebunden).
# Alles per Umgebungsvariable überschreibbar.
HANDHELD_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export HANDHELD_ROOT
export DND_REPO="${DND_REPO:-$(cd "$HANDHELD_ROOT/.." && pwd)/dnd_tabletop}"   # Tabletop-Repo (Server)
export DND_PORT="${DND_PORT:-7788}"                                              # Testport, stört kein echtes Spiel auf 7777
export DND_DATA_DIR_TEST="${DND_DATA_DIR_TEST:-/tmp/dndtest-data}"               # Wegwerf-Spielstand
export DND_URL="${DND_URL:-http://127.0.0.1:$DND_PORT}"
export DNDH_SERVER="${DNDH_SERVER:-127.0.0.1:$DND_PORT}"                          # Adresse, die der Client eintippt
