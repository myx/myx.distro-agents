#!/usr/bin/env awk

# One single-line JSON-RPC message on stdin -> one `<field><TAB><value>` line per field on stdout, no file: a value's
# backslash, newline and tab are written \\, \n and \t, for the reader's printf %b to give back.
# Caller must set LC_ALL=C for byte safety. Emitted field names: see MAGIC.md.

# Must be a real 0: "" would build "arg_env_name_" with no index.
BEGIN { envEntryCount = 0; }

function skipws(   c) {
	while (p <= n) {
		c = substr(s, p, 1)
		if (c == " " || c == "\t" || c == "\n" || c == "\r") p++
		else break
	}
}

function hex2dec(h,   i, c, v, r) {
	r = 0
	for (i = 1; i <= length(h); i++) {
		c = tolower(substr(h, i, 1))
		v = index("0123456789abcdef", c) - 1
		r = r * 16 + v
	}
	return r
}

# Decomposes to bytes <= 255 before any %c, which is what keeps this byte-safe.
function utf8enc(cp,   c1, c2, c3, c4) {
	if (cp < 128) {
		return sprintf("%c", cp)
	} else if (cp < 2048) {
		c1 = 192 + int(cp / 64)
		c2 = 128 + (cp % 64)
		return sprintf("%c%c", c1, c2)
	} else if (cp < 65536) {
		c1 = 224 + int(cp / 4096)
		c2 = 128 + int(cp / 64) % 64
		c3 = 128 + (cp % 64)
		return sprintf("%c%c%c", c1, c2, c3)
	} else {
		c1 = 240 + int(cp / 262144)
		c2 = 128 + int(cp / 4096) % 64
		c3 = 128 + int(cp / 64) % 64
		c4 = 128 + (cp % 64)
		return sprintf("%c%c%c%c", c1, c2, c3, c4)
	}
}

function parseString(   c, out, hex, code, hex2, code2, cp) {
	p++ # skip opening quote
	out = ""
	while (p <= n) {
		c = substr(s, p, 1)
		if (c == "\"") { p++; break; }
		if (c == "\\") {
			p++
			c = substr(s, p, 1)
			if (c == "\"") out = out "\""
			else if (c == "\\") out = out "\\"
			else if (c == "/") out = out "/"
			else if (c == "b") out = out "\b"
			else if (c == "f") out = out "\f"
			else if (c == "n") out = out "\n"
			else if (c == "r") out = out "\r"
			else if (c == "t") out = out "\t"
			else if (c == "u") {
				hex = substr(s, p + 1, 4)
				code = hex2dec(hex)
				p += 4
				if (code >= 55296 && code <= 56319 && substr(s, p + 1, 2) == "\\u") {
					hex2 = substr(s, p + 3, 4)
					code2 = hex2dec(hex2)
					if (code2 >= 56320 && code2 <= 57343) {
						cp = 65536 + (code - 55296) * 1024 + (code2 - 56320)
						out = out utf8enc(cp)
						p += 6
					} else {
						out = out utf8enc(code)
					}
				} else {
					out = out utf8enc(code)
				}
			}
			else out = out c
			p++
		} else {
			out = out c
			p++
		}
	}
	return out
}

# A field, one line. Each backslash, newline and tab is found by index(), a literal match on every awk, and the run before it
# copied whole: a bracket expression and gsub read a backslash differently between awks.
function emitField(name, v,   out, at, atNl, atTab, ch) {
	out = ""
	while (1) {
		at = index(v, "\\") ; atNl = index(v, "\n") ; atTab = index(v, "\t")
		if (atNl && (!at || atNl < at)) at = atNl
		if (atTab && (!at || atTab < at)) at = atTab
		if (!at) break
		ch = substr(v, at, 1)
		out = out substr(v, 1, at - 1) (ch == "\\" ? "\\\\" : (ch == "\n" ? "\\n" : "\\t"))
		v = substr(v, at + 1)
	}
	print name "\t" out v
}

function emitLeaf(path, raw, val,   f, idx, argName) {
	if (path == "method") { emitField("method", val); }
	else if (path == "id") {
		emitField("id", raw);
		emitField("has_id", "1");
	}
	else if (path == "params.name") { emitField("tool_name", val); }
	else if (path == "params.uri") { emitField("uri", val); }
	else if (path == "params.requestId") { emitField("cancel_request_id", raw); }
	else if (path == "params._meta.progressToken") { emitField("progress_token", raw); }
	else if (path == "params.clientInfo.name") { emitField("client_name", val); }
	else if (path == "params.clientInfo.version") { emitField("client_version", val); }
	else if (path == "params.clientInfo.sessionId") { emitField("client_session", val); }
	else if (path == "params.arguments.args.__count") { emitField("arg_args_count", val); }
	else if (index(path, "params.arguments.args.") == 1) {
		idx = substr(path, length("params.arguments.args.") + 1)
		emitField("arg_args_" idx, val);
	}
	else if (index(path, "params.arguments.env.") == 1) {
		idx = substr(path, length("params.arguments.env.") + 1)
		if (idx ~ /^[A-Za-z_][A-Za-z0-9_]*$/) {
			emitField("arg_env_name_" envEntryCount, idx);
			emitField("arg_env_val_" envEntryCount, val);
			envEntryCount++
			emitField("arg_env_count", envEntryCount);
		}
	}
	# The name becomes a shell variable name, so the env gate above applies to every argument alike.
	else if (index(path, "params.arguments.") == 1) {
		argName = substr(path, length("params.arguments.") + 1)
		if (argName ~ /^[A-Za-z_][A-Za-z0-9_]*$/) { emitField("arg_" argName, val); }
		else print "# myx.distro agentMcp: argument dropped, name is not [A-Za-z_][A-Za-z0-9_]*: " argName > "/dev/stderr"
	}
}

function parseValue(path,   c, startp, val, raw, f) {
	skipws()
	c = substr(s, p, 1)
	if (c == "\"") {
		startp = p
		val = parseString()
		raw = substr(s, startp, p - startp)
		emitLeaf(path, raw, val)
	} else if (c == "{") {
		startp = p
		parseObject(path)
		# The tool arguments as the bytes of the request, for a served tool that takes them whole (call-path audit row 14):
		# already escaped for JSON, so the reader hands them over unchanged.
		if (path == "params.arguments") { emitField("arguments_raw", substr(s, startp, p - startp)); }
	} else if (c == "[") {
		parseArray(path)
	} else if (c == "t") {
		p += 4
		emitLeaf(path, "true", "true")
	} else if (c == "f") {
		p += 5
		emitLeaf(path, "false", "false")
	} else if (c == "n") {
		p += 4
		emitLeaf(path, "null", "")
	} else {
		startp = p
		while (p <= n) {
			c = substr(s, p, 1)
			if (c == "-" || c == "+" || c == "." || c == "e" || c == "E" || (c >= "0" && c <= "9")) p++
			else break
		}
		raw = substr(s, startp, p - startp)
		emitLeaf(path, raw, raw)
	}
}

function parseObject(path,   key, keypath, c) {
	p++ # skip {
	skipws()
	if (substr(s, p, 1) == "}") { p++; return; }
	while (1) {
		skipws()
		key = parseString()
		skipws()
		p++ # skip :
		keypath = (path == "") ? key : path "." key
		parseValue(keypath)
		skipws()
		c = substr(s, p, 1)
		if (c == ",") { p++; continue; }
		else if (c == "}") { p++; break; }
		else break
	}
}

function parseArray(path,   idx, c) {
	p++ # skip [
	skipws()
	idx = 0
	if (substr(s, p, 1) == "]") { p++; emitLeaf(path ".__count", idx, idx); return; }
	while (1) {
		parseValue(path "." idx)
		idx++
		skipws()
		c = substr(s, p, 1)
		if (c == ",") { p++; continue; }
		else if (c == "]") { p++; break; }
		else break
	}
	emitLeaf(path ".__count", idx, idx)
}

{ s = $0; n = length(s); p = 1; parseValue(""); }
