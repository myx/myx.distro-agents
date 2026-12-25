#!/usr/bin/awk -f
##
## AgentsBoardItemFrontmatterPrint.awk -- prints every `key: value` frontmatter
## line of one file (given as the sole ARGV argument), verbatim, in order.
## Shared by AgentsTools.InternOpSessionContextScan.exec.include's own all-headers case and
## AgentsTools.Member.exec.include's --intern-op-member-work-session-input-scan (identical
## need, applied to a member's own inbox/ files instead of board/<state>/
## files) -- one shared script rather than duplicating the same logic in both
## callers, per this package's own externalize-awk/py convention.
##
## Frontmatter is delimited by two literal `---` lines; everything strictly
## between them is printed as-is. A file with no closing `---` (malformed)
## simply prints everything from the first `---` to EOF -- not this script's
## job to validate frontmatter shape.
##
$0 == "---" { frontFence++ ; next ; }
frontFence == 1 { print ; }
frontFence >= 2 { exit ; }
