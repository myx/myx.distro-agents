#!/usr/bin/env awk
# Prints the section text of the duty note template (sh-lib/templates/claude-md.duty-note.section.format.md):
# its `## section` block under `# Skeleton`. The shared template reader is loaded ahead of this file
# (AgentsToolsToolingTemplateFill, AgentsToolingTemplateFill.awk). The template has no slot.
# Exit 3: the template has no such block.

BEGIN {
	if ( ! ttRead( ARGV[1] ) || ! ( ( "Skeleton" SUBSEP "section" ) in ttHas ) ) { exit 3 ; }
	print ttBlock["Skeleton", "section"] ;
	exit 0 ;
}
