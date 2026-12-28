## For the member workspace checks: the dispatcher's entry, up to the context include it sources.
/^DistroAgentsTools\(\)\{/ { takeOn = 1 ; } takeOn { print ; } takeOn && /^\t\. "\$MDLT_ORIGIN\/myx\/myx.distro-agents\/sh-lib\/harness\/AgentsContext.UseAgentsTools.exec.include"/ { exit ; }
