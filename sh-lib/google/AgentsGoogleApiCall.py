#!/usr/bin/env python3
## AgentsGoogleApiCall.py -- the read-side Google API worker behind the --google-* operations of AgentsTools.MemberCommsGoogle.decl.include.
## Credentials arrive through the environment only, never argv, and a failed call exits non-zero: the answer is unknown, never empty.
## Environment contract, stdin content and exit statuses: MAGIC.md, section sh-lib/google/AgentsGoogleApiCall.py.

import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

## A multipart upload carries at most 5 MB; past that Drive wants a resumable upload.
UPLOAD_LIMIT = 5 * 1024 * 1024


def fail(exitStatus, failMessage):
    """Every exit path names the op's own question, never just the HTTP fact."""
    sys.stderr.write("⛔ ERROR: AgentsGoogleApiCall.py: %s\n" % failMessage)
    sys.exit(exitStatus)


def http_json(requestUrl, bodyBytes=None, requestHeaders=None, httpMethod=None):
    """One request, returning parsed JSON. HTTPError is raised with its body, where Google puts the reason."""
    urlRequest = urllib.request.Request(requestUrl, data=bodyBytes, method=httpMethod)
    for headerName, headerValue in (requestHeaders or {}).items():
        urlRequest.add_header(headerName, headerValue)
    with urllib.request.urlopen(urlRequest, timeout=120) as urlResponse:
        responseText = urlResponse.read().decode("utf-8", errors="replace")
    if not responseText.strip():
        return {}
    return json.loads(responseText)


def exchange_refresh_token(client_id, client_secret, refresh_token):
    """Trade the refresh token for an access token. invalid_grant exits 4: it needs a new consent, not a retry."""
    try:
        apiReply = http_json(
            "https://oauth2.googleapis.com/token",
            bodyBytes=urllib.parse.urlencode({
                "client_id": client_id,
                "client_secret": client_secret,
                "refresh_token": refresh_token,
                "grant_type": "refresh_token",
            }).encode("utf-8"),
            requestHeaders={"Content-Type": "application/x-www-form-urlencoded"},
        )
    except urllib.error.HTTPError as apiError:
        errorDetail = apiError.read().decode("utf-8", errors="replace")
        if "invalid_grant" in errorDetail:
            fail(4, "the stored GOOGLE_REFRESH_TOKEN is no longer valid "
                    "(invalid_grant). It was revoked, expired, or the account "
                    "password changed. This is NOT a transient failure and a "
                    "retry will not fix it -- the token must be re-issued by "
                    "performing the one-time consent again. Google's own "
                    "response: %s" % errorDetail.strip())
        fail(2, "the OAuth2 refresh-token exchange failed with HTTP %s -- no "
                "API call was made and the answer is UNKNOWN, not empty. "
                "Google's own response: %s" % (apiError.code, errorDetail.strip()))
    except urllib.error.URLError as apiError:
        fail(2, "the OAuth2 refresh-token exchange could not be performed "
                "(%s) -- no API call was made and the answer is UNKNOWN, not "
                "empty." % apiError.reason)
    access_token = apiReply.get("access_token")
    if not access_token:
        fail(2, "the OAuth2 refresh-token exchange returned no access_token. "
                "The answer is UNKNOWN, not empty -- this is a POSITIVE test "
                "on what is present, so a malformed success body fails here "
                "rather than being treated as an empty result.")
    return access_token


def api_get(access_token, requestUrl, askedQuestion):
    """One authenticated GET. `question` names what the caller actually asked."""
    try:
        return http_json(requestUrl, requestHeaders={"Authorization": "Bearer " + access_token})
    except urllib.error.HTTPError as apiError:
        errorDetail = apiError.read().decode("utf-8", errors="replace")
        errorHint = ""
        if apiError.code in (401, 403) and "insufficient" in errorDetail.lower():
            errorHint = (" This reads as a SCOPE problem rather than a wrong "
                    "credential: the refresh token is valid but was minted "
                    "without the scope this call needs. Widening scopes "
                    "requires performing the consent again -- it cannot be "
                    "done by the per-call token exchange.")
        fail(3, "%s -- the call failed with HTTP %s, so the answer is UNKNOWN, "
                "not empty.%s Google's own response: %s"
                % (askedQuestion, apiError.code, errorHint, errorDetail.strip()))
    except urllib.error.URLError as apiError:
        fail(3, "%s -- the call could not be performed (%s), so the answer is "
                "UNKNOWN, not empty." % (askedQuestion, apiError.reason))


def tsv_escape(cellValue):
    """One cell made safe for a TSV row, reversibly: backslash first, then tab, carriage return, newline."""
    if cellValue is None:
        return ""
    cellText = cellValue if isinstance(cellValue, str) else str(cellValue)
    cellText = cellText.replace("\\", "\\\\")
    cellText = cellText.replace("\t", "\\t")
    cellText = cellText.replace("\r", "\\r")
    cellText = cellText.replace("\n", "\\n")
    return cellText


def emit_tsv_row(rowCells):
    sys.stdout.write("\t".join(tsv_escape(cellValue) for cellValue in rowCells) + "\n")


def column_letters_to_index(columnLetters):
    """'A' -> 1, 'D' -> 4, 'AA' -> 27. Returns None when not a column ref."""
    if not columnLetters:
        return None
    columnIndex = 0
    for letterChar in columnLetters:
        if not letterChar.isalpha():
            return None
        columnIndex = columnIndex * 26 + (ord(letterChar.upper()) - ord("A") + 1)
    return columnIndex


def range_width(a1_range):
    """Columns of an A1 range, or None. Sheets omits trailing empty cells, so rows are padded to the named width."""
    if not a1_range:
        return None
    rangeSpec = a1_range.split("!")[-1]
    if ":" not in rangeSpec:
        return None
    startRef, endRef = rangeSpec.split(":", 1)
    start_letters = "".join(refChar for refChar in startRef if refChar.isalpha())
    end_letters = "".join(refChar for refChar in endRef if refChar.isalpha())
    start_index = column_letters_to_index(start_letters)
    end_index = column_letters_to_index(end_letters)
    if start_index is None or end_index is None:
        return None
    if end_index < start_index:
        return None
    return end_index - start_index + 1


def op_whoami(access_token, _opArgs):
    """Which account the refresh token acts as: a wrong consent has no other symptom."""
    apiReply = api_get(
        access_token,
        "https://www.googleapis.com/drive/v3/about" + "?" + urllib.parse.urlencode({"fields": "user"}),
        "could not determine which Google account this credential belongs to",
    )
    userRecord = apiReply.get("user") or {}
    if not userRecord.get("emailAddress"):
        fail(3, "the Drive about.get call returned no user record, so the "
                "acting account is UNKNOWN. This is a POSITIVE test on what is "
                "present: an empty user is not evidence of an anonymous "
                "identity, it is evidence the question was not answered.")
    sys.stdout.write("GOOGLE_ACCOUNT_EMAIL=%s\n" % userRecord.get("emailAddress", ""))
    sys.stdout.write("GOOGLE_ACCOUNT_NAME=%s\n" % userRecord.get("displayName", ""))
    sys.stdout.write("GOOGLE_ACCOUNT_ID=%s\n" % userRecord.get("permissionId", ""))


def drive_quote(searchTerm):
    """Escape a caller term for a single-quoted Drive q string, backslash first."""
    return searchTerm.replace("\\", "\\\\").replace("'", "\\'")


def op_file_find(access_token, opArgs):
    """Drive search. A plain term is wrapped into a q query, since a bare word is HTTP 400; --raw-query passes it as given."""
    driveQuery = opArgs.get("query")
    if not driveQuery:
        fail(1, "file-find requires a query")

    if not opArgs.get("raw_query"):
        quotedTerm = drive_quote(driveQuery)
        if opArgs.get("full_text"):
            driveQuery = "(name contains '%s' or fullText contains '%s')" % (quotedTerm, quotedTerm)
        else:
            driveQuery = "name contains '%s'" % quotedTerm
        ## Trashed files are excluded unless --include-trashed is given: otherwise a deleted file reads like a live one.
        if not opArgs.get("include_trashed"):
            driveQuery = driveQuery + " and trashed=false"
    ## The limit is validated as an integer here, so a bad value is refused in the caller's words, not as an opaque HTTP 400.
    raw_limit = opArgs.get("limit") or ""
    if raw_limit:
        if not raw_limit.isdigit() or int(raw_limit) < 1:
            fail(1, "limit must be a positive whole number, got: %s" % raw_limit)
        pageSize = int(raw_limit)
    else:
        pageSize = 50
    requestUrl = "https://www.googleapis.com/drive/v3/files" + "?" + urllib.parse.urlencode({
        "q": driveQuery,
        "fields": "files(id,name,mimeType,modifiedTime)",
        "pageSize": pageSize,
        "supportsAllDrives": "true",
        "includeItemsFromAllDrives": "true",
    })
    apiReply = api_get(access_token, requestUrl, "could not search Drive")
    foundFiles = apiReply.get("files")
    if foundFiles is None:
        fail(3, "the Drive files.list call returned no files field, so the "
                "result is UNKNOWN rather than an empty result set.")
    for fileEntry in foundFiles:
        emit_tsv_row([
            fileEntry.get("id", ""),
            fileEntry.get("name", ""),
            fileEntry.get("mimeType", ""),
            fileEntry.get("modifiedTime", ""),
        ])


def op_sheet_read(access_token, opArgs):
    """Cell values for one A1 range, as TSV rows padded to the range width."""
    sheet_id = opArgs.get("sheet_id")
    a1_range = opArgs.get("range")
    if not sheet_id or not a1_range:
        fail(1, "sheet-read requires sheet_id and range")
    requestUrl = "%s/%s/values/%s?%s" % (
        "https://sheets.googleapis.com/v4/spreadsheets",
        urllib.parse.quote(sheet_id, safe=""),
        urllib.parse.quote(a1_range, safe=""),
        ## FORMATTED_VALUE is what a reader of the sheet sees; UNFORMATTED_VALUE returns serials for dates.
        urllib.parse.urlencode({"valueRenderOption": opArgs.get("render") or "FORMATTED_VALUE"}),
    )
    apiReply = api_get(access_token, requestUrl,
                      "could not read range %s" % a1_range)
    cellValues = apiReply.get("values")
    if cellValues is None:
        ## A range with no data omits values: a real empty answer, exit 0, distinct from a failed call, which exits 3.
        return
    padWidth = range_width(a1_range)
    if padWidth is None:
        padWidth = max((len(sheetRow) for sheetRow in cellValues), default=0)
    for sheetRow in cellValues:
        emit_tsv_row(list(sheetRow) + [""] * (padWidth - len(sheetRow)))


def op_sheet_info(access_token, opArgs):
    """Tab names and dimensions -- what a caller needs to build a range."""
    sheet_id = opArgs.get("sheet_id")
    if not sheet_id:
        fail(1, "sheet-info requires sheet_id")
    requestUrl = "%s/%s?%s" % (
        "https://sheets.googleapis.com/v4/spreadsheets",
        urllib.parse.quote(sheet_id, safe=""),
        urllib.parse.urlencode({
            "fields": "properties.title,sheets.properties("
                      "title,sheetId,index,gridProperties)",
        }),
    )
    apiReply = api_get(access_token, requestUrl,
                      "could not read spreadsheet metadata")
    sys.stdout.write("SPREADSHEET_TITLE=%s\n" % tsv_escape((apiReply.get("properties") or {}).get("title", "")))
    sheetTabs = apiReply.get("sheets")
    if sheetTabs is None:
        fail(3, "the spreadsheets.get call returned no sheets field, so the "
                "tab list is UNKNOWN rather than empty.")
    ## A header row names the columns after the KEY=VALUE title line, since callers read this table by position.
    emit_tsv_row(["TAB_TITLE", "TAB_ID", "TAB_INDEX", "ROWS", "COLUMNS"])
    for tabEntry in sheetTabs:
        tabProperties = tabEntry.get("properties") or {}
        gridSize = tabProperties.get("gridProperties") or {}
        emit_tsv_row([
            tabProperties.get("title", ""),
            tabProperties.get("sheetId", ""),
            tabProperties.get("index", ""),
            gridSize.get("rowCount", ""),
            gridSize.get("columnCount", ""),
        ])


TSV_UNESCAPES = {"t": "\t", "n": "\n", "r": "\r", "\\": "\\"}


def tsv_unescape(cellText):
    """Inverse of tsv_escape, as one scan: chained replaces turn an escaped backslash before t into a tab."""
    outputChars = []
    scanIndex = 0
    while scanIndex < len(cellText):
        scanChar = cellText[scanIndex]
        if scanChar == "\\" and scanIndex + 1 < len(cellText) and cellText[scanIndex + 1] in TSV_UNESCAPES:
            outputChars.append(TSV_UNESCAPES[cellText[scanIndex + 1]])
            scanIndex += 2
            continue
        outputChars.append(scanChar)
        scanIndex += 1
    return "".join(outputChars)


def read_stdin_content(contentKind):
    """Content for a write arrives on stdin; credentials never do."""
    stdinText = sys.stdin.read()
    if not stdinText:
        fail(1, "no %s supplied on stdin -- nothing was written" % contentKind)
    return stdinText


def stdin_tsv_values():
    """The TSV on stdin as the API's values array. A blank line inside is a row; the final newline is not."""
    rowLines = read_stdin_content("TSV content").split("\n")
    if rowLines and rowLines[-1] == "":
        rowLines.pop()
    return [[tsv_unescape(cellText) for cellText in rowLine.split("\t")] for rowLine in rowLines]


def api_send(access_token, requestUrl, sendPayload, askedQuestion, httpMethod="POST", raw_body=None, content_type="application/json"):
    """One authenticated write. Same failure doctrine as api_get. A raw body is sent as given."""
    bodyBytes = raw_body if raw_body is not None else json.dumps(sendPayload).encode("utf-8")
    try:
        return http_json(
            requestUrl,
            bodyBytes=bodyBytes,
            requestHeaders={
                "Authorization": "Bearer " + access_token,
                "Content-Type": content_type,
            },
            httpMethod=httpMethod,
        )
    except urllib.error.HTTPError as apiError:
        errorDetail = apiError.read().decode("utf-8", errors="replace")
        errorHint = ""
        if apiError.code in (401, 403):
            errorHint = (" A scope or permission problem: the credential may be "
                    "valid but minted without write scope, or the account may "
                    "not have edit access to this file. Neither is fixed by "
                    "retrying.")
        if "SERVICE_DISABLED" in errorDetail:
            errorHint = (" The API itself is not enabled on the Cloud project. That "
                    "is a console setting, independent of scopes, and looks "
                    "like a permission error without being one.")
        fail(3, "%s -- the write failed with HTTP %s. Whether anything was "
                "changed is UNKNOWN; do not assume it was not.%s Google's own "
                "response: %s" % (askedQuestion, apiError.code, errorHint, errorDetail.strip()))
    except urllib.error.URLError as apiError:
        fail(3, "%s -- the write could not be performed (%s). Whether anything "
                "was changed is UNKNOWN." % (askedQuestion, apiError.reason))


def op_sheet_write(access_token, opArgs):
    """Write TSV from stdin into one A1 range."""
    sheet_id = opArgs.get("sheet_id")
    a1_range = opArgs.get("range")
    if not sheet_id or not a1_range:
        fail(1, "sheet-write requires sheet_id and range")
    ## RAW is the default: under USER_ENTERED a cell starting with = becomes a live formula in a document people open.
    input_option = "USER_ENTERED" if opArgs.get("user_entered") else "RAW"
    cellValues = stdin_tsv_values()
    if opArgs.get("append"):
        requestUrl = "%s/%s/values/%s:append?%s" % (
            "https://sheets.googleapis.com/v4/spreadsheets",
            urllib.parse.quote(sheet_id, safe=""),
            urllib.parse.quote(a1_range, safe=""),
            urllib.parse.urlencode({
                "valueInputOption": input_option,
                "insertDataOption": "INSERT_ROWS",
            }),
        )
        apiReply = api_send(access_token, requestUrl, {"values": cellValues},
                           "could not append to %s" % a1_range)
        appendUpdates = apiReply.get("updates") or {}
        sys.stderr.write("# appended %s cell(s) to %s\n"
                         % (appendUpdates.get("updatedCells", "?"),
                            appendUpdates.get("updatedRange", a1_range)))
        return
    requestUrl = "%s/%s/values/%s?%s" % (
        "https://sheets.googleapis.com/v4/spreadsheets",
        urllib.parse.quote(sheet_id, safe=""),
        urllib.parse.quote(a1_range, safe=""),
        urllib.parse.urlencode({"valueInputOption": input_option}),
    )
    apiReply = api_send(access_token, requestUrl, {"values": cellValues},
                       "could not write %s" % a1_range, httpMethod="PUT")
    sys.stderr.write("# wrote %s cell(s) to %s\n"
                     % (apiReply.get("updatedCells", "?"),
                        apiReply.get("updatedRange", a1_range)))


def op_sheet_clear(access_token, opArgs):
    """Clear the values in one A1 range. Its own op because it destroys data."""
    sheet_id = opArgs.get("sheet_id")
    a1_range = opArgs.get("range")
    if not sheet_id or not a1_range:
        fail(1, "sheet-clear requires sheet_id and range")
    requestUrl = "%s/%s/values/%s:clear" % (
        "https://sheets.googleapis.com/v4/spreadsheets",
        urllib.parse.quote(sheet_id, safe=""),
        urllib.parse.quote(a1_range, safe=""),
    )
    apiReply = api_send(access_token, requestUrl, {},
                       "could not clear %s" % a1_range)
    sys.stderr.write("# cleared %s\n"
                     % apiReply.get("clearedRange", a1_range))


def doc_text(docRecord):
    """A Docs body as plain text: paragraph runs only, so tables, objects and footnotes are not rendered."""
    textPieces = []
    for bodyElement in (docRecord.get("body") or {}).get("content") or []:
        docParagraph = bodyElement.get("paragraph")
        if not docParagraph:
            continue
        for paragraphElement in docParagraph.get("elements") or []:
            text_run = paragraphElement.get("textRun")
            if text_run and text_run.get("content"):
                textPieces.append(text_run["content"])
    return "".join(textPieces)


def op_doc_read(access_token, opArgs):
    """Plain text of one Google Doc."""
    doc_id = opArgs.get("doc_id")
    if not doc_id:
        fail(1, "doc-read requires doc_id")
    apiReply = api_get(
        access_token,
        "https://docs.googleapis.com/v1/documents/%s"
        % urllib.parse.quote(doc_id, safe=""),
        "could not read document %s" % doc_id,
    )
    if apiReply.get("body") is None:
        fail(3, "the document returned no body, so its content is UNKNOWN "
                "rather than empty.")
    sys.stdout.write(doc_text(apiReply))


def op_doc_write(access_token, opArgs):
    """Append stdin to a Doc at endOfSegmentLocation, so no length is measured first."""
    doc_id = opArgs.get("doc_id")
    if not doc_id:
        fail(1, "doc-write requires doc_id")
    appendText = read_stdin_content("document text")
    requestUrl = "https://docs.googleapis.com/v1/documents/%s:batchUpdate" \
        % urllib.parse.quote(doc_id, safe="")
    apiReply = api_send(
        access_token,
        requestUrl,
        {"requests": [{
            "insertText": {
                "endOfSegmentLocation": {"segmentId": ""},
                "text": appendText,
            },
        }]},
        "could not append to document %s" % doc_id,
    )
    sys.stderr.write("# appended %d character(s) to document %s (revision %s)\n"
                     % (len(appendText), doc_id, apiReply.get("writeControl", {})
                        .get("requiredRevisionId", "?")))


def op_doc_replace(access_token, opArgs):
    """Replace a Doc's body with stdin, against the revision read, in one batchUpdate; it ends with a newline."""
    doc_id = opArgs.get("doc_id")
    if not doc_id:
        fail(1, "doc-replace requires doc_id")
    replaceText = read_stdin_content("document text")
    if not replaceText.strip():
        fail(1, "an empty body was supplied -- nothing was written, since replacing a document "
                "with nothing is indistinguishable from destroying it")
    if not replaceText.endswith("\n"):
        replaceText = replaceText + "\n"
    read_url = "https://docs.googleapis.com/v1/documents/%s" % urllib.parse.quote(doc_id, safe="")
    docBefore = api_get(access_token, read_url, "could not read document %s before replacing it" % doc_id)
    docBody = docBefore.get("body")
    if docBody is None:
        fail(3, "the document returned no body, so the extent to replace is UNKNOWN and nothing "
                "was written")
    bodyContent = docBody.get("content") or []
    if not bodyContent:
        fail(3, "the document returned an empty content list, so the extent to replace is "
                "UNKNOWN and nothing was written")
    body_end = bodyContent[-1].get("endIndex")
    if not isinstance(body_end, int) or body_end < 2:
        fail(3, "the document's body ends at %s, which is not an index this worker can replace "
                "down to, so nothing was written" % body_end)
    batchUpdate = {"requests": [
        {"deleteContentRange": {"range": {"startIndex": 1, "endIndex": body_end - 1}}},
        {"insertText": {"location": {"index": 1}, "text": replaceText}},
    ]}
    if docBefore.get("revisionId"):
        batchUpdate["writeControl"] = {"requiredRevisionId": docBefore["revisionId"]}
    requestUrl = "https://docs.googleapis.com/v1/documents/%s:batchUpdate" % urllib.parse.quote(doc_id, safe="")
    apiReply = api_send(access_token, requestUrl, batchUpdate, "could not replace the body of document %s" % doc_id)
    sys.stderr.write("# replaced the body of document %s with %d character(s) (revision %s)\n"
                     % (doc_id, len(replaceText), apiReply.get("writeControl", {})
                        .get("requiredRevisionId", "?")))


def op_comment_read(access_token, opArgs):
    """Comments on one Drive file, newest API order, as TSV."""
    file_id = opArgs.get("file_id")
    if not file_id:
        fail(1, "comment-read requires file_id")
    requestUrl = "https://www.googleapis.com/drive/v3/files/%s/comments?%s" % (
        urllib.parse.quote(file_id, safe=""),
        urllib.parse.urlencode({
            "fields": "comments(id,author(displayName),createdTime,resolved,content)",
            "pageSize": 100,
        }),
    )
    apiReply = api_get(access_token, requestUrl,
                      "could not read comments on %s" % file_id)
    fileComments = apiReply.get("comments")
    if fileComments is None:
        fail(3, "the comments call returned no comments field, so the comment "
                "list is UNKNOWN rather than empty.")
    emit_tsv_row(["COMMENT_ID", "AUTHOR", "CREATED", "RESOLVED", "CONTENT"])
    for fileComment in fileComments:
        emit_tsv_row([
            fileComment.get("id", ""),
            (fileComment.get("author") or {}).get("displayName", ""),
            fileComment.get("createdTime", ""),
            "true" if fileComment.get("resolved") else "false",
            fileComment.get("content", ""),
        ])


def op_comment_post(access_token, opArgs):
    """Post one comment onto one Drive file. Works for Docs and Sheets alike."""
    file_id = opArgs.get("file_id")
    if not file_id:
        fail(1, "comment-post requires file_id")
    commentText = read_stdin_content("comment text")
    requestUrl = "https://www.googleapis.com/drive/v3/files/%s/comments?%s" % (
        urllib.parse.quote(file_id, safe=""),
        urllib.parse.urlencode({"fields": "id,createdTime"}),
    )
    apiReply = api_send(access_token, requestUrl, {"content": commentText},
                       "could not post a comment on %s" % file_id)
    if not apiReply.get("id"):
        fail(3, "the comment call returned no id, so whether the comment was "
                "posted is UNKNOWN -- this is a POSITIVE test on what is "
                "present rather than an assumption drawn from a 2xx status.")
    sys.stdout.write("COMMENT_ID=%s\n" % apiReply.get("id", ""))
    sys.stdout.write("COMMENT_CREATED=%s\n" % apiReply.get("createdTime", ""))


def drive_id(idValue, idLabel):
    """An id goes into a Drive query, so only the characters Drive ids are made of pass."""
    if not idValue or any(not (idChar.isascii() and (idChar.isalnum() or idChar in "-_")) for idChar in idValue):
        fail(1, "%s is not a Drive id: %s" % (idLabel, idValue))
    return idValue


def report_file(apiReply, askedQuestion):
    """The id and the link of a file just made, or a failure: a 2xx with no id proves nothing."""
    if not apiReply.get("id"):
        fail(3, "%s -- the call returned no id, so whether the file exists is UNKNOWN." % askedQuestion)
    sys.stdout.write("FILE_ID=%s\n" % apiReply.get("id", ""))
    sys.stdout.write("FILE_URL=%s\n" % apiReply.get("webViewLink", ""))


def op_folder_find(access_token, opArgs):
    """Folders named exactly <name>, as TSV of id, name, link. None found prints nothing and exits 0."""
    folderName = opArgs.get("name")
    if not folderName:
        fail(1, "folder-find requires name")
    driveQuery = "mimeType = '%s' and trashed = false and name = '%s'" % ("application/vnd.google-apps.folder", drive_quote(folderName))
    if opArgs.get("parent_id"):
        driveQuery += " and '%s' in parents" % drive_id(opArgs["parent_id"], "parent_id")
    requestUrl = "https://www.googleapis.com/drive/v3/files" + "?" + urllib.parse.urlencode({
        "q": driveQuery,
        "fields": "files(id,name,webViewLink)",
        "pageSize": 100,
        "corpora": "allDrives",
        "supportsAllDrives": "true",
        "includeItemsFromAllDrives": "true",
    })
    apiReply = api_get(access_token, requestUrl, "could not list the folders named %s" % folderName)
    foundFolders = apiReply.get("files")
    if foundFolders is None:
        fail(3, "the Drive files.list call returned no files field, so the folder list is "
                "UNKNOWN rather than empty.")
    for folderEntry in foundFolders:
        emit_tsv_row([folderEntry.get("id", ""), folderEntry.get("name", ""), folderEntry.get("webViewLink", "")])


def op_folder_create(access_token, opArgs):
    """One folder named <name> inside <parent>."""
    folderName = opArgs.get("name")
    parentId = drive_id(opArgs.get("parent_id"), "parent_id")
    if not folderName:
        fail(1, "folder-create requires name")
    requestUrl = "https://www.googleapis.com/drive/v3/files" + "?" + urllib.parse.urlencode({"supportsAllDrives": "true", "fields": "id,webViewLink"})
    askedQuestion = "could not create the folder %s" % folderName
    report_file(api_send(access_token, requestUrl, {"name": folderName, "mimeType": "application/vnd.google-apps.folder", "parents": [parentId]}, askedQuestion), askedQuestion)


def upload_multipart(access_token, fileMetadata, mediaBytes, media_type, askedQuestion):
    """One multipart upload: the metadata part, then the bytes as given."""
    if len(mediaBytes) > UPLOAD_LIMIT:
        fail(1, "%s -- it is %d bytes, over the %d a single upload carries. Nothing was sent."
                % (askedQuestion, len(mediaBytes), UPLOAD_LIMIT))
    import uuid
    partBoundary = "agents-artifact-%s" % uuid.uuid4().hex
    multipartBody = b"".join([
        ("--%s\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n" % partBoundary).encode("ascii"),
        json.dumps(fileMetadata).encode("utf-8"),
        ("\r\n--%s\r\nContent-Type: %s\r\n\r\n" % (partBoundary, media_type)).encode("ascii"),
        mediaBytes,
        ("\r\n--%s--\r\n" % partBoundary).encode("ascii"),
    ])
    requestUrl = "https://www.googleapis.com/upload/drive/v3/files" + "?" + urllib.parse.urlencode({
        "uploadType": "multipart",
        "supportsAllDrives": "true",
        "fields": "id,webViewLink",
    })
    report_file(api_send(access_token, requestUrl, None, askedQuestion, raw_body=multipartBody,
                         content_type="multipart/related; boundary=%s" % partBoundary), askedQuestion)


def op_file_upload(access_token, opArgs):
    """One local file into <parent>, as it is, under <name> or its own base name."""
    import mimetypes
    parentId = drive_id(opArgs.get("parent_id"), "parent_id")
    uploadPath = opArgs.get("upload_path")
    if not uploadPath:
        fail(1, "file-upload requires upload_path")
    fileName = opArgs.get("name") or os.path.basename(uploadPath)
    try:
        with open(uploadPath, "rb") as uploadFile:
            mediaBytes = uploadFile.read()
    except OSError as apiError:
        fail(1, "file-upload cannot read %s: %s -- nothing was sent" % (uploadPath, apiError))
    upload_multipart(access_token, {"name": fileName, "parents": [parentId]}, mediaBytes,
                     mimetypes.guess_type(uploadPath)[0] or "application/octet-stream", "could not upload %s" % fileName)


def op_doc_import(access_token, opArgs):
    """The HTML on stdin, converted by Drive into a Google Doc named <name> inside <parent>."""
    parentId = drive_id(opArgs.get("parent_id"), "parent_id")
    docName = opArgs.get("name")
    if not docName:
        fail(1, "doc-import requires name")
    mediaBytes = sys.stdin.buffer.read()
    if not mediaBytes:
        fail(1, "no HTML supplied on stdin -- nothing was written")
    upload_multipart(access_token, {"name": docName, "mimeType": "application/vnd.google-apps.document", "parents": [parentId]}, mediaBytes,
                     "text/html; charset=UTF-8", "could not create the document %s" % docName)


def op_file_trash(access_token, opArgs):
    """Trash only, restorable: never files.delete, and no permanent delete is added beside it."""
    file_id = drive_id(opArgs.get("file_id"), "file_id")
    requestUrl = "%s/%s?%s" % ("https://www.googleapis.com/drive/v3/files", urllib.parse.quote(file_id, safe=""),
                        urllib.parse.urlencode({"supportsAllDrives": "true", "fields": "id,trashed"}))
    apiReply = api_send(access_token, requestUrl, {"trashed": True}, "could not move %s to the trash" % file_id, httpMethod="PATCH")
    if apiReply.get("trashed") is not True:
        fail(3, "the trash call for %s answered without trashed=true, so whether it is in the trash is "
                "UNKNOWN." % file_id)
    sys.stdout.write("FILE_ID=%s\nFILE_TRASHED=true\n" % apiReply.get("id", file_id))


def op_permission_domain(access_token, opArgs):
    """Share with the caller's own domain as reader, never type=anyone. Drive allows no notification email for a domain."""
    file_id = drive_id(opArgs.get("file_id"), "file_id")
    aboutReply = api_get(access_token, "https://www.googleapis.com/drive/v3/about" + "?" + urllib.parse.urlencode({"fields": "user"}),
                    "could not read which account this credential belongs to")
    accountEmail = (aboutReply.get("user") or {}).get("emailAddress", "")
    orgDomain = accountEmail.rsplit("@", 1)[1] if "@" in accountEmail else ""
    if not orgDomain:
        fail(3, "about.get named no account email, so the organisation domain is UNKNOWN; %s was "
                "not shared." % file_id)
    requestUrl = "%s/%s/permissions?%s" % ("https://www.googleapis.com/drive/v3/files", urllib.parse.quote(file_id, safe=""),
                                    urllib.parse.urlencode({"supportsAllDrives": "true", "fields": "id,type,role,domain"}))
    askedQuestion = "could not share %s with the organisation %s" % (file_id, orgDomain)
    apiReply = api_send(access_token, requestUrl, {"type": "domain", "role": "reader", "domain": orgDomain}, askedQuestion)
    if not apiReply.get("id") or apiReply.get("type") != "domain" or apiReply.get("domain") != orgDomain:
        fail(3, "%s -- the answer is not a reader permission for %s, so whether it is shared is "
                "UNKNOWN." % (askedQuestion, orgDomain))
    sys.stdout.write("PERMISSION_ID=%s\nPERMISSION_DOMAIN=%s\n" % (apiReply["id"], orgDomain))


OP_HANDLERS = {
    "whoami": op_whoami,
    "file-find": op_file_find,
    "sheet-read": op_sheet_read,
    "sheet-info": op_sheet_info,
    "sheet-write": op_sheet_write,
    "sheet-clear": op_sheet_clear,
    "doc-read": op_doc_read,
    "doc-write": op_doc_write,
    "doc-replace": op_doc_replace,
    "comment-read": op_comment_read,
    "comment-post": op_comment_post,
    "folder-find": op_folder_find,
    "folder-create": op_folder_create,
    "file-upload": op_file_upload,
    "doc-import": op_doc_import,
    "file-trash": op_file_trash,
    "permission-domain": op_permission_domain,
}


def main():
    client_id = os.environ.get("AGENTS_GOOGLE_CLIENT_ID", "").strip()
    client_secret = os.environ.get("AGENTS_GOOGLE_CLIENT_SECRET", "").strip()
    refresh_token = os.environ.get("AGENTS_GOOGLE_REFRESH_TOKEN", "").strip()
    op_name = os.environ.get("AGENTS_GOOGLE_OP", "").strip()

    if not client_id or not client_secret or not refresh_token:
        fail(1, "GOOGLE_CLIENT_ID/GOOGLE_CLIENT_SECRET/GOOGLE_REFRESH_TOKEN "
                "were not supplied in the environment. Credentials are passed "
                "through the environment and never through argv; nothing was "
                "attempted.")
    if not op_name:
        fail(1, "AGENTS_GOOGLE_OP was not supplied in the environment")

    opHandler = OP_HANDLERS.get(op_name)
    if opHandler is None:
        fail(1, "unknown op: %s -- known ops are %s"
                % (op_name, ", ".join(sorted(OP_HANDLERS))))

    opArgs = {
        "query": os.environ.get("AGENTS_GOOGLE_QUERY", "").strip(),
        "limit": os.environ.get("AGENTS_GOOGLE_LIMIT", "").strip(),
        "sheet_id": os.environ.get("AGENTS_GOOGLE_SHEET_ID", "").strip(),
        "range": os.environ.get("AGENTS_GOOGLE_RANGE", "").strip(),
        "render": os.environ.get("AGENTS_GOOGLE_RENDER", "").strip(),
        "full_text": os.environ.get("AGENTS_GOOGLE_FULLTEXT", "").strip() == "true",
        "include_trashed": os.environ.get("AGENTS_GOOGLE_INCLUDE_TRASHED", "").strip() == "true",
        "raw_query": os.environ.get("AGENTS_GOOGLE_RAW_QUERY", "").strip() == "true",
        "doc_id": os.environ.get("AGENTS_GOOGLE_DOC_ID", "").strip(),
        "file_id": os.environ.get("AGENTS_GOOGLE_FILE_ID", "").strip(),
        "append": os.environ.get("AGENTS_GOOGLE_APPEND", "").strip() == "true",
        "user_entered": os.environ.get("AGENTS_GOOGLE_USER_ENTERED", "").strip() == "true",
        "name": os.environ.get("AGENTS_GOOGLE_NAME", "").strip(),
        "parent_id": os.environ.get("AGENTS_GOOGLE_PARENT_ID", "").strip(),
        "upload_path": os.environ.get("AGENTS_GOOGLE_UPLOAD_PATH", "").strip(),
    }

    access_token = exchange_refresh_token(client_id, client_secret, refresh_token)
    opHandler(access_token, opArgs)


if __name__ == "__main__":
    main()
