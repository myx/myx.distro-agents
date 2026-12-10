## Takes a DistroAgentsConsole.sh; exit 0 where it holds both marks a current console carries, 1 otherwise.
/cli-configured/ { hasCli = 1 ; }
/MDAT_SPAWN_LAUNCH_MARKER/ { hasMarker = 1 ; }
END { exit ! ( hasCli && hasMarker ) ; }
