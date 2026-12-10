## Whether the function AgentsToolsRegistryPendingRepliesCurrent calls the rebuild. Takes the include that defines it; rc 0 it does.
/^AgentsToolsRegistryPendingRepliesCurrent\(\)/ { inFn = 1 ; }
inFn && /AgentsToolsRegistryPendingRepliesRebuild/ { callFound = 1 ; }
inFn && /^}/ { exit ; }
END { exit ! callFound ; }
