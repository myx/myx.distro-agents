#!/usr/bin/env awk
# Renders the skillset install report: one row per member, sorted, with its worst outcome rank.
{
	InstallSkillsetReportRenderSeen[$1] = 1 ; InstallSkillsetReportRenderRefs[$1]++
	## a row with no resolved target never overwrites one that has it
	if ( $5 != "-" && $5 != "" ) { InstallSkillsetReportRenderWho[$1] = $3 ; InstallSkillsetReportRenderHome[$1] = $4 ; InstallSkillsetReportRenderWspace[$1] = $5 ; }
	else if ( InstallSkillsetReportRenderWho[$1] == "" ) InstallSkillsetReportRenderWho[$1] = $3
	if ( $2 == "error" ) InstallSkillsetReportRenderRank[$1] = 4
	else if ( $2 == "deleted" && InstallSkillsetReportRenderRank[$1] < 3 ) InstallSkillsetReportRenderRank[$1] = 3
	else if ( $2 == "updated" && InstallSkillsetReportRenderRank[$1] < 2 ) InstallSkillsetReportRenderRank[$1] = 2
	else if ( InstallSkillsetReportRenderRank[$1] < 1 ) InstallSkillsetReportRenderRank[$1] = 1
}
END {
	InstallSkillsetReportRenderN = 0
	for ( InstallSkillsetReportRenderM in InstallSkillsetReportRenderSeen ) InstallSkillsetReportRenderOrder[++InstallSkillsetReportRenderN] = InstallSkillsetReportRenderM
	for ( InstallSkillsetReportRenderI = 1 ; InstallSkillsetReportRenderI < InstallSkillsetReportRenderN ; InstallSkillsetReportRenderI++ ) for ( InstallSkillsetReportRenderJ = InstallSkillsetReportRenderI + 1 ; InstallSkillsetReportRenderJ <= InstallSkillsetReportRenderN ; InstallSkillsetReportRenderJ++ ) if ( InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderJ] < InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderI] ) { InstallSkillsetReportRenderT = InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderI] ; InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderI] = InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderJ] ; InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderJ] = InstallSkillsetReportRenderT ; }
	printf "🔗 magic-team skillset: %d members\n", InstallSkillsetReportRenderN
	printf "   %-2s %-20s %-8s %5s %5s %6s\n", "", "MEMBER", "OP", "REFS", "HOME", "WSPACE"
	for ( InstallSkillsetReportRenderI = 1 ; InstallSkillsetReportRenderI <= InstallSkillsetReportRenderN ; InstallSkillsetReportRenderI++ ) {
		InstallSkillsetReportRenderM = InstallSkillsetReportRenderOrder[InstallSkillsetReportRenderI]
		InstallSkillsetReportRenderOp = ( InstallSkillsetReportRenderRank[InstallSkillsetReportRenderM] == 4 ) ? "ERROR" : ( InstallSkillsetReportRenderRank[InstallSkillsetReportRenderM] == 3 ) ? "DELETED" : ( InstallSkillsetReportRenderRank[InstallSkillsetReportRenderM] == 2 ) ? "UPDATED" : "KEPT"
		if ( InstallSkillsetReportRenderWspace[InstallSkillsetReportRenderM] == "" ) { InstallSkillsetReportRenderHome[InstallSkillsetReportRenderM] = "-" ; InstallSkillsetReportRenderWspace[InstallSkillsetReportRenderM] = "-" ; }
		printf "   %-2s %-20s %-8s %5d %5s %6s\n", InstallSkillsetReportRenderWho[InstallSkillsetReportRenderM], InstallSkillsetReportRenderM, InstallSkillsetReportRenderOp, InstallSkillsetReportRenderRefs[InstallSkillsetReportRenderM], InstallSkillsetReportRenderHome[InstallSkillsetReportRenderM], InstallSkillsetReportRenderWspace[InstallSkillsetReportRenderM]
	}
}
