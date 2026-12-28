set -T
trap 'case "$BASH_COMMAND" in *AgentsToolsSessionStoreSessionFoldersFind*|*spawned-sessions.registry*) printf "%s\n" "$BASH_COMMAND" >> "$DBGLOG" ;; esac' DEBUG
