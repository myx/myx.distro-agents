## AgentsRigPortalPanelNames.awk -- the panels of rig-portal-panels.list that the tier in VIEWER_TIER may see: a line a group, its name and then those of its panels, in the order of the list, and then a line `chart: <name>` a chart. A tier that is none sees none, and a row whose tier is none is seen by nobody.
BEGIN {
	FS = "\t"
	tierCount = split( "tier-moot tier-contact tier-client tier-admin tier-owner", tierWords, " " )
	for ( tierAt = 1 ; tierAt <= tierCount ; tierAt++ ) { tierRank[tierWords[tierAt]] = tierAt ; }
	viewerRank = tierRank[ENVIRON["VIEWER_TIER"]] + 0
}
$1 == "panel" && ( $4 in tierRank ) && tierRank[$4] <= viewerRank {
	if ( ! ( $2 in groupPanels ) ) { groupOrder[++groupCount] = $2 ; }
	groupPanels[$2] = groupPanels[$2] " " $3
}
$1 == "chart" && ( $3 in tierRank ) && tierRank[$3] <= viewerRank { chartLines = chartLines "chart: " $2 "\n" ; }
END {
	for ( groupAt = 1 ; groupAt <= groupCount ; groupAt++ ) { print groupOrder[groupAt] groupPanels[groupOrder[groupAt]] ; }
	printf "%s", chartLines
}
