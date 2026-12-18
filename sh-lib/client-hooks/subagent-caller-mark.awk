#!/usr/bin/env awk
# subagent-caller-mark.awk, installed beside its hook subagent-caller-mark.sh: takes the payload of a PreToolUse hook on stdin and gives the hook answer that adds
# `caller_agent_id` to the tool input, its value the payload's own top-level `agent_id`. Gives nothing where the
# payload has no such id (a call of the main session), no tool_input object, or an id that is no bare name.
# A tool input that already carries the key is denied: the key is set here alone.
# Only the top level of the payload is read for the id, so text inside the tool input never names an agent. Run with LC_ALL=C.

{ payloadText = payloadText $0 "\n"; }

END {
	textLength = length(payloadText);
	depthNow = 0; inString = 0; escapeNext = 0; wantKey = "";
	objStart = 0; objEnd = 0; agentId = ""; keyForged = 0; lastString = "";
	for (charAt = 1; charAt <= textLength; charAt++) {
		oneChar = substr(payloadText, charAt, 1);
		if (inString) {
			# Only what the two readings need is kept: a top-level string, and a short key of the tool input.
			if (escapeNext) { escapeNext = 0; }
			else if (oneChar == "\\") { escapeNext = 1; }
			else if (oneChar == "\"") {
				inString = 0;
				if (depthNow == 1 && wantKey == "agent_id" && agentId == "") { agentId = stringText; wantKey = ""; }
				lastString = stringText;
				continue;
			}
			if (depthNow == 1 || (keepShort && length(stringText) <= 16)) { stringText = stringText oneChar; }
			continue;
		}
		if (oneChar == "\"") { inString = 1; stringText = ""; keepShort = (depthNow == 2 && objStart > 0 && objEnd == 0); }
		else if (oneChar == ":" && depthNow == 1) { wantKey = lastString; }
		else if (oneChar == ":" && depthNow == 2 && objStart > 0 && objEnd == 0 && lastString == "caller_agent_id") { keyForged = 1; }
		else if (oneChar == "," && depthNow == 1) { wantKey = ""; }
		else if (oneChar == "{" || oneChar == "[") {
			depthNow++;
			if (oneChar == "{" && depthNow == 2 && wantKey == "tool_input" && objStart == 0) { objStart = charAt; }
			wantKey = "";
		}
		else if (oneChar == "}" || oneChar == "]") {
			if (oneChar == "}" && depthNow == 2 && objStart > 0 && objEnd == 0) { objEnd = charAt; }
			depthNow--;
		}
	}
	if (keyForged) {
		printf "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"deny\",\"permissionDecisionReason\":\"caller_agent_id is set by the client hook alone: leave it out of the call.\"}}\n";
		exit 0;
	}
	if (agentId == "" || objStart == 0 || objEnd == 0) exit 0;
	if (agentId !~ /^[A-Za-z0-9_-]+$/) exit 0;
	innerText = substr(payloadText, objStart + 1, objEnd - objStart - 1);
	if (innerText ~ /^[ \t\r\n]*$/) { newInput = "{\"caller_agent_id\":\"" agentId "\"}"; }
	else { newInput = "{" innerText ",\"caller_agent_id\":\"" agentId "\"}"; }
	printf "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"updatedInput\":%s}}\n", newInput;
}
