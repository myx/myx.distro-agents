## AgentsWordingMarkup.awk -- does a reply hold a tool call in a model's own markup? Exit 0 when one does, 1 when none.
## The runner carries out action lines alone. A call written as markup is lost, so the run is not the model's answer to
## the team text: it is marked and left out. A line counts when it opens with a tag naming a call, such as
## <invoke name=...>, <function_calls>, <tool_call> or a vendor's <｜DSML｜...>; the same words inside a line are prose.
/^[ \t]*<[^<>]*(DSML|function_calls|tool_call|tool[^<>]*calls|invoke name=)/ { callFound = 1 ; }
END { exit !callFound ; }
