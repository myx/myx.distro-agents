#!/usr/bin/env awk

# Adds the arguments every tool takes (epic S20, AgentsTools.ToolTask.decl.include) to the schema of each tool declaration on stdin, one declaration a line:
# `background`, `sync`, `async`, `timeout` and `timeout_action`. A tool that already declares its own `timeout` (Bash, WorkspaceContextExecute) keeps it and gets the others.
# The tools that block by design on their own bound, the handback and BatchTools are left as they are: the dispatcher does not wrap them.
# The five tools that ask do take them, as every other tool does.
# A line that is no declaration, or whose schema has no properties object, is passed on as it is.

BEGIN {
	split("Wait ThisSession TaskOutput TaskStop PostHandback BatchTools", skipName, " ") ;
	for (skipAt in skipName) { skipSet[skipName[skipAt]] = 1 ; }
	backgroundSchema = "\"background\":{\"type\":\"boolean\",\"description\":\"true returns at once with TASK-ID=process-N and the call goes on as a task: Wait sources=process:process-N, TaskOutput handle=process-N and TaskStop handle=process-N work on it.\"}" ;
	timeoutSchema = "\"timeout\":{\"type\":\"integer\",\"description\":\"Seconds after which the call returns early as a task, or is ended with timeout_action kill. With none, the call returns early at the window of this tool, 10 to 300 seconds.\"}" ;
	syncFlag = "\"sync\":{\"type\":\"boolean\",\"description\":\"true overrides the window and waits with no window at all: the call runs to its own end before this returns.\"}" ;
	asyncFlag = "\"async\":{\"type\":\"boolean\",\"description\":\"true overrides the window and returns at once with TASK-ID=process-N, without waiting for the window of this tool.\"}" ;
	actionSchema = "\"timeout_action\":{\"type\":\"string\",\"enum\":[\"return\",\"kill\"],\"description\":\"What happens at timeout: return (the default) hands back TASK-ID=process-N and the call goes on, kill ends it and returns what it wrote.\"}" ;
}

{
	declLine = $0 ;
	if ( ! match(declLine, /"name":"[A-Za-z0-9_]+"/) ) { print declLine ; next ; }
	toolName = substr(declLine, RSTART + 8, RLENGTH - 9) ;
	if ( toolName in skipSet ) { print declLine ; next ; }
	propsAt = index(declLine, "\"properties\":{") ;
	if ( propsAt == 0 ) { print declLine ; next ; }
	headText = substr(declLine, 1, propsAt + 13) ;
	tailText = substr(declLine, propsAt + 14) ;
	addText = backgroundSchema ;
	if ( index(declLine, "\"timeout\":") == 0 ) { addText = addText "," timeoutSchema ; }
	addText = addText "," actionSchema "," syncFlag "," asyncFlag ;
	if ( substr(tailText, 1, 1) != "}" ) { addText = addText "," ; }
	print headText addText tailText ;
}
