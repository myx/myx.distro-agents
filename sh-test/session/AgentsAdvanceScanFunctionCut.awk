## For AgentsAdvanceInputScanStatesCheck: the daemon line function's text, to run it alone under other shells.
## Takes: the include. Gives: AgentsToolsSpawnSandboxToolsDaemonLine from its first line to its closing brace.
/^AgentsToolsSpawnSandboxToolsDaemonLine\(\)/ { insideCut = 1 ; }
insideCut { print ; }
insideCut && /^}/ { exit ; }
