## For AgentsSlackClientPersonaCheck: whether the build call stands between the two parts of the install and
## after the member homes. Takes: the arm's text. Gives: ordered or not ordered.
/DistroAgentsTools --install-workspace-integrations / { if ( ! firstInstall ) { firstInstall = NR ; } else { secondInstall = NR ; } ; }
/DistroAgentsTools --intern-member-home-register / { homesAt = NR ; }
/DistroAgentsTools --make-(harness|agents)-indices / { buildAt = NR ; }
END { print ( firstInstall && firstInstall < homesAt && homesAt < buildAt && buildAt < secondInstall ) ? "ordered" : "not ordered" ; }
