#!/usr/bin/env awk

## Rows of --vault-item-list: name, type, status, done, total, point count, then the points.
## A type with no closure form has - in done and total. With withTitle set, the first heading of the document ends its row.
## With typeWord `planning-folder`, a `.backlog.md` file is a backlog and a `.sketch.md` file is a sketch.

BEGIN { FS = "\t"; OFS = "\t" ; }

function flushFeature() {
	if (featureId != "" && featureOpen > 0) {
		openCount += featureOpen
		pointList[++pointCount] = featureId " - " featureTitle " (" featureOpen " open)"
	}
	featureId = ""
	featureTitle = ""
	featureOpen = 0
}

function emitRow() {
	if (typeWord == "epic-blueprint")
		flushFeature()
	if (typeWord == "planning") {
		openCount = 0
		for (questionAt = 1 ; questionAt <= questionCount ; questionAt++)
			if (!(questionId[questionAt] in doneIds)) {
				openCount++
				pointList[++pointCount] = questionText[questionAt]
			}
	}
	if (typeWord == "epic-blueprint" || typeWord == "planning")
		printf "%s\t%s\t%s\t%d\t%d\t%d", docName, docType, docStatus, doneCount, doneCount + openCount, pointCount
	else
		printf "%s\t%s\t%s\t-\t-\t%d", docName, docType, docStatus, pointCount
	for (pointIndex = 1 ; pointIndex <= pointCount ; pointIndex++)
		printf "\t%s", pointList[pointIndex]
	printf "%s\n", (withTitle ? "\t" docTitle : "")
}

FNR == 1 {
	if (filesSeen > 0)
		emitRow()
	filesSeen++
	for (pointIndex in pointList) delete pointList[pointIndex]
	for (questionAt in questionId) delete questionId[questionAt]
	for (questionAt in questionText) delete questionText[questionAt]
	for (doneId in doneIds) delete doneIds[doneId]
	doneCount = 0
	openCount = 0
	pointCount = 0
	questionCount = 0
	featureId = ""
	featureTitle = ""
	featureOpen = 0
	inQuestions = 0
	inDone = 0
	inNext = 0
	docName = FILENAME
	sub(/^.*\//, "", docName)
	docType = typeWord
	if (typeWord == "planning-folder") {
		docType = "unknown"
		if (docName ~ /\.backlog\.md$/)
			docType = "backlog"
		else if (docName ~ /\.sketch\.md$/)
			docType = "sketch"
	}
	docStatus = "unknown"
	docTitle = ""
	inFront = ($0 == "---")
	if (inFront)
		next
}

{
	if (inFront) {
		if ($0 == "---") {
			inFront = 0
			next
		}
		if ($0 ~ /^status:/) {
			docStatus = $0
			sub(/^status:[ \t]*/, "", docStatus)
			sub(/[ \t\r]+$/, "", docStatus)
			if (docStatus == "")
				docStatus = "unknown"
		}
		next
	}
	if (docTitle == "" && $0 ~ /^# /) {
		docTitle = substr($0, 3)
		gsub(/\t/, " ", docTitle)
	}
	if (typeWord == "epic-blueprint") {
		if ($0 ~ /^## /) {
			flushFeature()
			inDone = ($0 ~ /^## Done[ \t]*$/)
			if (!inDone && $0 ~ /^## S[0-9]+ - /) {
				featureHeading = substr($0, 4)
				featureMark = index(featureHeading, " - ")
				featureId = substr(featureHeading, 1, featureMark - 1)
				featureTitle = substr(featureHeading, featureMark + 3)
				sub(/[ \t]+$/, "", featureTitle)
			}
			next
		}
		if (inDone) {
			if ($0 ~ /^- /)
				doneCount++
			next
		}
		if (featureId != "" && $0 ~ /^[0-9]+\. /)
			featureOpen++
		next
	}
	if (typeWord == "planning") {
		if ($0 ~ /^## /) {
			inQuestions = ($0 ~ /^## Questions[ \t]*$/)
			inDone = ($0 ~ /^## Done[ \t]*$/)
			next
		}
		if (inQuestions) {
			if ($0 ~ /^- Q[0-9]/) {
				questionText[++questionCount] = substr($0, 3)
				questionId[questionCount] = substr($0, 4)
				sub(/[^0-9].*$/, "", questionId[questionCount])
				questionId[questionCount] = "Q" questionId[questionCount]
			}
			next
		}
		if (inDone) {
			if ($0 ~ /^- /)
				doneCount++
			if ($0 ~ /^- Q[0-9]/) {
				doneId = substr($0, 4)
				sub(/[^0-9].*$/, "", doneId)
				doneIds["Q" doneId] = 1
			}
			next
		}
		next
	}
	if (typeWord == "tracking") {
		if ($0 ~ /^## /) {
			inNext = ($0 ~ /^## Next[ \t]*$/)
			next
		}
		if (inNext && $0 ~ /^[0-9]+\. /) {
			pointText = $0
			sub(/^[0-9]+\.[ \t]*/, "", pointText)
			pointList[++pointCount] = pointText
		}
		next
	}
}

END {
	if (filesSeen > 0)
		emitRow()
}
