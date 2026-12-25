#!/usr/bin/env awk

# One single-line JSON-RPC message on stdin -> one `<field><TAB><value>` line per field on stdout, no file: a value's
# backslash, newline and tab are written \\, \n and \t, for the reader's printf %b to give back.
# Caller must set LC_ALL=C for byte safety. Emitted field names: see MAGIC.md.

# Must be a real 0: "" would build "arg_env_name_" with no index.
BEGIN { envEntryCount = 0; }

function jsonSkipWs(   jsonChar) {
	while (jsonPos <= jsonLen) {
		jsonChar = substr(jsonSrc, jsonPos, 1)
		if (jsonChar == " " || jsonChar == "\t" || jsonChar == "\n" || jsonChar == "\r") jsonPos++
		else break
	}
}

function hexToDecimal(jsonHexDigits,   jsonHexAt, jsonChar, jsonVal, jsonResult) {
	jsonResult = 0
	for (jsonHexAt = 1; jsonHexAt <= length(jsonHexDigits); jsonHexAt++) {
		jsonChar = tolower(substr(jsonHexDigits, jsonHexAt, 1))
		jsonVal = index("0123456789abcdef", jsonChar) - 1
		jsonResult = jsonResult * 16 + jsonVal
	}
	return jsonResult
}

# Decomposes to bytes <= 255 before any %c, which is what keeps this byte-safe.
function utf8Encode(jsonCp,   byteOne, byteTwo, byteThree, byteFour) {
	if (jsonCp < 128) {
		return sprintf("%c", jsonCp)
	} else if (jsonCp < 2048) {
		byteOne = 192 + int(jsonCp / 64)
		byteTwo = 128 + (jsonCp % 64)
		return sprintf("%c%c", byteOne, byteTwo)
	} else if (jsonCp < 65536) {
		byteOne = 224 + int(jsonCp / 4096)
		byteTwo = 128 + int(jsonCp / 64) % 64
		byteThree = 128 + (jsonCp % 64)
		return sprintf("%c%c%c", byteOne, byteTwo, byteThree)
	} else {
		byteOne = 240 + int(jsonCp / 262144)
		byteTwo = 128 + int(jsonCp / 4096) % 64
		byteThree = 128 + int(jsonCp / 64) % 64
		byteFour = 128 + (jsonCp % 64)
		return sprintf("%c%c%c%c", byteOne, byteTwo, byteThree, byteFour)
	}
}

function parseString(   jsonChar, jsonOut, jsonHexText, jsonCode, hexSecond, codeSecond, jsonCp) {
	jsonPos++ # skip opening quote
	jsonOut = ""
	while (jsonPos <= jsonLen) {
		jsonChar = substr(jsonSrc, jsonPos, 1)
		if (jsonChar == "\"") { jsonPos++; break; }
		if (jsonChar == "\\") {
			jsonPos++
			jsonChar = substr(jsonSrc, jsonPos, 1)
			if (jsonChar == "\"") jsonOut = jsonOut "\""
			else if (jsonChar == "\\") jsonOut = jsonOut "\\"
			else if (jsonChar == "/") jsonOut = jsonOut "/"
			else if (jsonChar == "b") jsonOut = jsonOut "\b"
			else if (jsonChar == "f") jsonOut = jsonOut "\f"
			else if (jsonChar == "n") jsonOut = jsonOut "\n"
			else if (jsonChar == "r") jsonOut = jsonOut "\r"
			else if (jsonChar == "t") jsonOut = jsonOut "\t"
			else if (jsonChar == "u") {
				jsonHexText = substr(jsonSrc, jsonPos + 1, 4)
				jsonCode = hexToDecimal(jsonHexText)
				jsonPos += 4
				if (jsonCode >= 55296 && jsonCode <= 56319 && substr(jsonSrc, jsonPos + 1, 2) == "\\u") {
					hexSecond = substr(jsonSrc, jsonPos + 3, 4)
					codeSecond = hexToDecimal(hexSecond)
					if (codeSecond >= 56320 && codeSecond <= 57343) {
						jsonCp = 65536 + (jsonCode - 55296) * 1024 + (codeSecond - 56320)
						jsonOut = jsonOut utf8Encode(jsonCp)
						jsonPos += 6
					} else {
						jsonOut = jsonOut utf8Encode(jsonCode)
					}
				} else {
					jsonOut = jsonOut utf8Encode(jsonCode)
				}
			}
			else jsonOut = jsonOut jsonChar
			jsonPos++
		} else {
			jsonOut = jsonOut jsonChar
			jsonPos++
		}
	}
	return jsonOut
}

# A field, one line. Each backslash, newline and tab is found by index(), a literal match on every awk, and the run before it
# copied whole: a bracket expression and gsub read a backslash differently between awks.
function emitField(jsonName, jsonVal,   jsonOut, jsonAt, atNl, atTab, jsonFoundChar) {
	jsonOut = ""
	while (1) {
		jsonAt = index(jsonVal, "\\") ; atNl = index(jsonVal, "\n") ; atTab = index(jsonVal, "\t")
		if (atNl && (!jsonAt || atNl < jsonAt)) jsonAt = atNl
		if (atTab && (!jsonAt || atTab < jsonAt)) jsonAt = atTab
		if (!jsonAt) break
		jsonFoundChar = substr(jsonVal, jsonAt, 1)
		jsonOut = jsonOut substr(jsonVal, 1, jsonAt - 1) (jsonFoundChar == "\\" ? "\\\\" : (jsonFoundChar == "\n" ? "\\n" : "\\t"))
		jsonVal = substr(jsonVal, jsonAt + 1)
	}
	print jsonName "\t" jsonOut jsonVal
}

function emitLeaf(jsonPath, jsonRaw, jsonValue,   jsonFieldName, jsonIdx, argName) {
	if (jsonPath == "method") { emitField("method", jsonValue); }
	else if (jsonPath == "id") {
		emitField("id", jsonRaw);
		emitField("has_id", "1");
	}
	else if (jsonPath == "params.name") { emitField("tool_name", jsonValue); }
	else if (jsonPath == "params.uri") { emitField("uri", jsonValue); }
	else if (jsonPath == "params.requestId") { emitField("cancel_request_id", jsonRaw); }
	else if (jsonPath == "params._meta.progressToken") { emitField("progress_token", jsonRaw); }
	else if (jsonPath == "params.clientInfo.name") { emitField("client_name", jsonValue); }
	else if (jsonPath == "params.clientInfo.version") { emitField("client_version", jsonValue); }
	else if (jsonPath == "params.clientInfo.sessionId") { emitField("client_session", jsonValue); }
	else if (jsonPath == "params.arguments.args.__count") { emitField("arg_args_count", jsonValue); }
	else if (index(jsonPath, "params.arguments.args.") == 1) {
		jsonIdx = substr(jsonPath, length("params.arguments.args.") + 1)
		emitField("arg_args_" jsonIdx, jsonValue);
	}
	else if (index(jsonPath, "params.arguments.env.") == 1) {
		jsonIdx = substr(jsonPath, length("params.arguments.env.") + 1)
		if (jsonIdx ~ /^[A-Za-z_][A-Za-z0-9_]*$/) {
			emitField("arg_env_name_" envEntryCount, jsonIdx);
			emitField("arg_env_val_" envEntryCount, jsonValue);
			envEntryCount++
			emitField("arg_env_count", envEntryCount);
		}
	}
	# The name becomes a shell variable name, so the env gate above applies to every argument alike.
	else if (index(jsonPath, "params.arguments.") == 1) {
		argName = substr(jsonPath, length("params.arguments.") + 1)
		if (argName ~ /^[A-Za-z_][A-Za-z0-9_]*$/) { emitField("arg_" argName, jsonValue); }
		else print "# myx.distro agentMcp: argument dropped, name is not [A-Za-z_][A-Za-z0-9_]*: " argName > "/dev/stderr"
	}
}

function parseValue(jsonPath,   jsonChar, jsonStart, jsonValue, jsonRaw, jsonFieldName) {
	jsonSkipWs()
	jsonChar = substr(jsonSrc, jsonPos, 1)
	if (jsonChar == "\"") {
		jsonStart = jsonPos
		jsonValue = parseString()
		jsonRaw = substr(jsonSrc, jsonStart, jsonPos - jsonStart)
		emitLeaf(jsonPath, jsonRaw, jsonValue)
	} else if (jsonChar == "{") {
		jsonStart = jsonPos
		parseObject(jsonPath)
		# The tool arguments as the bytes of the request, for a served tool that takes them whole:
		# already escaped for JSON, so the reader hands them over unchanged.
		if (jsonPath == "params.arguments") { emitField("arguments_raw", substr(jsonSrc, jsonStart, jsonPos - jsonStart)); }
	} else if (jsonChar == "[") {
		parseArray(jsonPath)
	} else if (jsonChar == "t") {
		jsonPos += 4
		emitLeaf(jsonPath, "true", "true")
	} else if (jsonChar == "f") {
		jsonPos += 5
		emitLeaf(jsonPath, "false", "false")
	} else if (jsonChar == "n") {
		jsonPos += 4
		emitLeaf(jsonPath, "null", "")
	} else {
		jsonStart = jsonPos
		while (jsonPos <= jsonLen) {
			jsonChar = substr(jsonSrc, jsonPos, 1)
			if (jsonChar == "-" || jsonChar == "+" || jsonChar == "." || jsonChar == "e" || jsonChar == "E" || (jsonChar >= "0" && jsonChar <= "9")) jsonPos++
			else break
		}
		jsonRaw = substr(jsonSrc, jsonStart, jsonPos - jsonStart)
		emitLeaf(jsonPath, jsonRaw, jsonRaw)
	}
}

function parseObject(jsonPath,   jsonKey, jsonKeyPath, jsonChar) {
	jsonPos++ # skip {
	jsonSkipWs()
	if (substr(jsonSrc, jsonPos, 1) == "}") { jsonPos++; return; }
	while (1) {
		jsonSkipWs()
		jsonKey = parseString()
		jsonSkipWs()
		jsonPos++ # skip :
		jsonKeyPath = (jsonPath == "") ? jsonKey : jsonPath "." jsonKey
		parseValue(jsonKeyPath)
		jsonSkipWs()
		jsonChar = substr(jsonSrc, jsonPos, 1)
		if (jsonChar == ",") { jsonPos++; continue; }
		else if (jsonChar == "}") { jsonPos++; break; }
		else break
	}
}

function parseArray(jsonPath,   jsonIdx, jsonChar) {
	jsonPos++ # skip [
	jsonSkipWs()
	jsonIdx = 0
	if (substr(jsonSrc, jsonPos, 1) == "]") { jsonPos++; emitLeaf(jsonPath ".__count", jsonIdx, jsonIdx); return; }
	while (1) {
		parseValue(jsonPath "." jsonIdx)
		jsonIdx++
		jsonSkipWs()
		jsonChar = substr(jsonSrc, jsonPos, 1)
		if (jsonChar == ",") { jsonPos++; continue; }
		else if (jsonChar == "]") { jsonPos++; break; }
		else break
	}
	emitLeaf(jsonPath ".__count", jsonIdx, jsonIdx)
}

{ jsonSrc = $0; jsonLen = length(jsonSrc); jsonPos = 1; parseValue(""); }
