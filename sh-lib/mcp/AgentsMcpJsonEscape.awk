#!/usr/bin/env awk

# Raw text on stdin -> JSON string body on stdout, without surrounding quotes.
# Caller must set LC_ALL=C for byte safety.

## The four controls JSON has a two-byte escape for use it: the backslash-u-0009 form
## costs six bytes for a tab, and every line of a Read result carries one, so a
## 2000-line read paid 8 KB for nothing.
## A byte that cannot start or continue a valid UTF-8 character is replaced by U+FFFD:
## a provider's own JSON parser refuses a request body carrying one unconverted, as "invalid
## unicode code point". A valid multi-byte sequence passes through unchanged, lead and every
## continuation byte checked; nothing here re-encodes what was already good UTF-8.
BEGIN {
	for (charAt = 1; charAt <= 31; charAt++) escapeMap[sprintf("%c", charAt)] = sprintf("\\u%04x", charAt)
	escapeMap["\t"] = "\\t" ; escapeMap["\r"] = "\\r" ; escapeMap["\b"] = "\\b" ; escapeMap["\f"] = "\\f"
	for (charAt = 128; charAt <= 255; charAt++) byteValue[sprintf("%c", charAt)] = charAt
	replacementText = "\357\277\275"
}
function isCont(byteChar) {
	return (byteChar in byteValue) && byteValue[byteChar] <= 191
}
{
	if (NR > 1) printf "\\n"
	lineSize = length($0)
	for (pieceAt = 1; pieceAt <= lineSize; pieceAt += pieceSize) {
		pieceSize = 256
		while (pieceSize < 259 && pieceAt + pieceSize <= lineSize && isCont(substr($0, pieceAt + pieceSize, 1))) pieceSize++
		lineText = substr($0, pieceAt, pieceSize)
		outText = ""
		lineLength = length(lineText)
		charAt = 1
		while (charAt <= lineLength) {
			charNow = substr(lineText, charAt, 1)
			if (!(charNow in byteValue)) {
				if (charNow == "\\") outText = outText "\\\\"
				else if (charNow == "\"") outText = outText "\\\""
				else if (charNow in escapeMap) outText = outText escapeMap[charNow]
				else outText = outText charNow
				charAt++
				continue
			}
			firstByte = byteValue[charNow]
			seqLen = 0
			if (firstByte >= 194 && firstByte <= 223) seqLen = 2
			else if (firstByte >= 224 && firstByte <= 239) seqLen = 3
			else if (firstByte >= 240 && firstByte <= 244) seqLen = 4
			sequenceValid = (seqLen > 0) && (charAt + seqLen - 1 <= lineLength)
			if (sequenceValid) {
				for (contAt = 1; contAt < seqLen; contAt++) if (!isCont(substr(lineText, charAt + contAt, 1))) { sequenceValid = 0 ; break ; }
			}
			if (sequenceValid && seqLen == 3) {
				secondByte = byteValue[substr(lineText, charAt + 1, 1)]
				if (firstByte == 224 && secondByte < 160) sequenceValid = 0
				else if (firstByte == 237 && secondByte > 159) sequenceValid = 0
			}
			if (sequenceValid && seqLen == 4) {
				secondByte = byteValue[substr(lineText, charAt + 1, 1)]
				if (firstByte == 240 && secondByte < 144) sequenceValid = 0
				else if (firstByte == 244 && secondByte > 143) sequenceValid = 0
			}
			if (sequenceValid) {
				outText = outText substr(lineText, charAt, seqLen)
				charAt += seqLen
			} else {
				outText = outText replacementText
				charAt++
			}
		}
		printf "%s", outText
	}
}
