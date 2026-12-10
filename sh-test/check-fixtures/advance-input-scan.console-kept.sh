## Sourced by a stand-in console of AgentsAdvanceInputScanStatesCheck: the console stays, five seconds at most, until
## the launcher has kept its process on the spawn's record. Takes: MDAT_SPAWN_SANDBOX_ROOT, MDAT_SPAWN_SESSION_ID.
rigKeptNo=0
while [ "$rigKeptNo" -lt 50 ] && ! grep -q "^run-process: " "$MDAT_SPAWN_SANDBOX_ROOT/$MDAT_SPAWN_SESSION_ID.spawn.md" 2> /dev/null ; do
	rigKeptNo=$(( rigKeptNo + 1 ))
	sleep 0.1
done
