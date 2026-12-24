#!/usr/bin/env bash
## AgentsRigLocalCarrier.sh <place name> -- the carrier of `local://<place name>`: the stream of a rig gateway that runs in a workspace on this same computer. The place is looked up by name in the registry of the
## calling workspace (the installer registers the places), and the gateway is started by the tooling installed in that place, with a clean environment and the place name as the rig name the proof signs, as the
## forced command of an SSH rig account starts it. The key proof of the client is unchanged: a client key must be registered in the rig of that place. Reads its stream from stdin, answers on stdout.
set -u
carName="${1:-}"
case "$carName" in ''|-*|*[!A-Za-z0-9.-]*) echo "⛔ ERROR: ${0##*/}: the place name is letters, digits, dot and hyphen, and does not start with a hyphen: ${carName:-<nothing>}" >&2 ; exit 2 ;; esac
[ -n "${MMDAPP:-}" ] && [ -n "${MDLT_ORIGIN:-}" ] || { echo "⛔ ERROR: ${0##*/}: MMDAPP and MDLT_ORIGIN name the calling workspace and its tooling" >&2 ; exit 2 ; }
. "$MDLT_ORIGIN/myx/myx.distro-.local/sh-lib/places/LocalTools.Places.include" || exit 2
carPath="$( LocalToolsPlacesResolve "${MMDAPP%/}" "$carName" 2> /dev/null )" || { echo "⛔ ERROR: ${0##*/}: no place is registered by the name $carName in this workspace" >&2 ; exit 3 ; }
carOrigin="$carPath/.local"
[ -f "$carOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" ] || { echo "⛔ ERROR: ${0##*/}: the place $carName has no installed tooling at its .local" >&2 ; exit 3 ; }
exec env -i HOME="${HOME:-/nonexistent}" PATH="${PATH:-/usr/bin:/bin}" MMDAPP="$carPath" MDLT_ORIGIN="$carOrigin" MDLT_OPTION="--run-from-path $carOrigin" \
	bash "$carOrigin/myx/myx.distro-agents/sh-scripts/DistroAgentsTools.fn.sh" --intern-rig-gateway --stdio --rig-name "$carName"
