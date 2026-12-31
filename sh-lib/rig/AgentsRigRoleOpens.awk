## AgentsRigRoleOpens.awk -- what a role opens in the manager console. Use as
## `RIG_ROLE=<role> awk -F '\t' -f AgentsRigRoleOpens.awk rowSource=role - rowSource=pair hub-console-parity.list rowSource=panel rig-portal-panels.list`, with the rows of `AgentsRigPortalConsole.py ... role <role>` on stdin.
## Gives the rows `role` and `shown` as they came, and one row `acting <role> <all|some>`: `all` for an admin or an owner of the whole team, whose rows are not narrowed. Then `opens <kind> <name>`:
## a read, an act, a command or a level of the console that the Hub has for this role. What the Hub lacks, and what a terminal alone has, is of `all`; a command of a terminal alone changes nothing on the rig, so each role has it.
## Last `closes panel <name>`: a panel of the Dashboard above the tier of the role, and a group that holds no other.
BEGIN { split("tier-moot tier-contact tier-client tier-admin tier-owner", tierNames, " "); for (tierIndex in tierNames) tierRanks[tierNames[tierIndex]] = tierIndex; }
/^#/ || !NF { next; }
rowSource == "role" && ($1 == "list" || $1 == "offer") { hubNames[$2] = 1; next; }
rowSource == "role" {
	if ($1 == "role" && $2 == ENVIRON["RIG_ROLE"]) {
		roleRank = tierRanks[$4]; isAll = $6 == "whole" && roleRank >= tierRanks["tier-admin"];
		print "acting\t" $2 "\t" (isAll ? "all" : "some");
	}
	print; next;
}
rowSource == "pair" && $1 != "limit" {
	isOpen = $3 == "hub" ? 0 : isAll || ($1 == "command" && $3 == "terminal");
	nameCount = $3 == "hub" ? split($4, pairNames, " ") : 0;
	for (nameIndex = 1; nameIndex <= nameCount; nameIndex++) if (pairNames[nameIndex] in hubNames) isOpen = 1;
	if (isOpen) print "opens\t" $1 "\t" $2;
}
rowSource == "panel" && $1 == "panel" {
	groupOpen[$2] += roleRank >= tierRanks[$4];
	if (roleRank < tierRanks[$4]) print "closes\tpanel\t" $3;
}
END { for (groupName in groupOpen) if (!groupOpen[groupName]) print "closes\tpanel\t" groupName; }
