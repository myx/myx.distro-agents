#!/bin/sh
## AgentsManagerSessionKillCheck's id, installed as <rig>/bin/id beside id.real: the console's user is `rig`,
## whoever runs the check.
[ "$*" != "-un" ] || { echo rig ; exit 0 ; }
exec "${0%/*}/id.real" "$@"
