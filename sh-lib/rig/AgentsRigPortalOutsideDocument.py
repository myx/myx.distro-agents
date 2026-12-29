#!/usr/bin/env python3
## AgentsRigPortalOutsideDocument.py <source> <id> -- one page of Confluence or one task of Jira as the frame `outside-document` of the rig portal: {source, id, name, kind, state, person, version, since, text, said, isCut, isSaidCut}, each of `said` {member, since, text}.
## Takes the answer of the site as JSON on standard input: a page with its body in the storage format, a task with its rendered fields. Exit 1: the answer is no such document.
## The texts leave as the Markdown the Hub draws, so nothing of the site reaches the page as HTML. What would read as Markdown in a text is escaped.

import html
import html.parser
import json
import re
import sys
import urllib.parse

TEXT_LIMIT = 262144
SAID_LIMIT = 50
VOID_TAGS = ("area", "br", "col", "hr", "img", "input", "link", "meta", "wbr")
BLOCK_TAGS = ("p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "li", "table", "pre", "blockquote", "hr", "section", "ac:layout", "ac:layout-section", "ac:layout-cell", "ac:rich-text-body", "ac:task-list", "ac:structured-macro")
SKIPPED_TAGS = ("script", "style", "ac:parameter", "ac:placeholder")
MARK_SIGNS = {"b": "**", "strong": "**", "i": "*", "em": "*", "s": "~~", "del": "~~", "strike": "~~"}
BOX_MACROS = ("info", "note", "warning", "tip", "panel")
SILENT_MACROS = ("toc", "anchor")
INLINE_MACROS = {"status": "title", "jira": "key"}


class TreeReader(html.parser.HTMLParser):
    """The nodes of a text: a string, or (tag, attributes, nodes)."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.openNodes = [("", {}, [])]

    def handle_startendtag(self, tag, attrs):
        self.openNodes[-1][2].append((tag, {wordName: wordValue or "" for wordName, wordValue in attrs}, []))

    def handle_starttag(self, tag, attrs):
        self.handle_startendtag(tag, attrs)
        if tag not in VOID_TAGS:
            self.openNodes.append(self.openNodes[-1][2][-1])

    def handle_endtag(self, tag):
        for nodeIndex in range(len(self.openNodes) - 1, 0, -1):
            if self.openNodes[nodeIndex][0] == tag:
                del self.openNodes[nodeIndex:]
                break

    def handle_data(self, data):
        self.openNodes[-1][2].append(data)


def rawText(treeNode):
    if isinstance(treeNode, str):
        return treeNode
    return "\n" if treeNode[0] == "br" else "".join(map(rawText, treeNode[2]))


def childNodes(treeNode, *tagNames):
    return [childNode for childNode in treeNode[2] if not isinstance(childNode, str) and childNode[0] in tagNames]


## An address in a text stays as it is: the Hub makes a link of it.
def escapeText(plainText):
    return "".join(textPiece if textPiece.startswith("https://") else re.sub(r"([\\`*_\[\]<>|~])", r"\\\1", textPiece) for textPiece in re.split(r"(https://[^\s<>()\"]+)", plainText))


## The Hub reads no bracket inside the words of a link.
def linkText(shownText, addressText, leadSign=""):
    shownText = re.sub(r"\\?\[", "(", re.sub(r"\\?\]", ")", shownText)).replace("\n", " ").strip()
    return "%s[%s](%s)" % (leadSign, shownText, urllib.parse.quote(addressText, safe="%/:=&?~#+!$,;'@*")) if shownText else ""


## A fence longer than any in the code, so the code cannot end it.
def fenceBlock(codeText, languageName):
    fenceSign = "`" * max([3] + [len(signRun) + 1 for signRun in re.findall(r"`{3,}", codeText)])
    return ["%s%s\n%s\n%s" % (fenceSign, re.sub(r"\W", "", languageName), codeText.strip("\n"), fenceSign)] if codeText.strip() else []


def quoteBlock(innerBlocks):
    return [re.sub(r"(?m)^(?=(.?))", lambda lineMatch: "> " if lineMatch[1] else ">", "\n\n".join(innerBlocks))] if innerBlocks else []


## Each item is its sign and its nodes. What stands under an item is moved in by the width of the sign.
def listBlock(listItems):
    itemTexts = []
    for itemSign, itemNodes in listItems:
        itemText = ""
        for blockText in blockTexts(itemNodes):
            itemText += ("" if not itemText else "\n" if re.match(r"- |\d+\. ", blockText) else "\n\n") + blockText
        if itemText:
            itemTexts.append(itemSign + re.sub(r"\n(?=[^\n])", "\n" + " " * len(itemSign), itemText))
    return ["\n".join(itemTexts)]


def macroWords(macroNode):
    return {wordNode[1].get("ac:name", ""): rawText(wordNode).strip() for wordNode in childNodes(macroNode, "ac:parameter")}


def macroBlocks(macroNode):
    macroName, wordValues = macroNode[1].get("ac:name", ""), macroWords(macroNode)
    for bodyNode in childNodes(macroNode, "ac:plain-text-body"):
        return fenceBlock(rawText(bodyNode), wordValues.get("language", ""))
    for bodyNode in childNodes(macroNode, "ac:rich-text-body"):
        innerBlocks = (["**%s**" % escapeText(wordValues["title"])] if wordValues.get("title") else []) + blockTexts(bodyNode[2])
        return quoteBlock(innerBlocks) if macroName in BOX_MACROS else innerBlocks
    return [] if macroName in SILENT_MACROS else ["*(%s)*" % escapeText(macroName)]


def inlineText(treeNode):
    if isinstance(treeNode, str):
        return escapeText(re.sub(r"\s+", " ", treeNode))
    tagName, tagWords, innerNodes = treeNode
    if tagName in SKIPPED_TAGS:
        return ""
    if tagName == "br":
        return "\n"
    if tagName in ("code", "tt", "samp"):
        codeText = re.sub(r"\s+", " ", rawText(treeNode))
        return "`%s`" % codeText if codeText.strip() and not re.search(r"[`|]", codeText) else escapeText(codeText)
    if tagName == "img":
        return linkText(escapeText(tagWords.get("alt") or tagWords.get("src", "").rpartition("/")[2]), tagWords.get("src", ""), "!")
    if tagName == "ac:image":
        for sourceNode in childNodes(treeNode, "ri:attachment", "ri:url"):
            fileName = sourceNode[1].get("ri:filename") or sourceNode[1].get("ri:value", "")
            return linkText(escapeText(tagWords.get("ac:alt") or fileName.rpartition("/")[2]), urllib.parse.quote(fileName, safe="") if sourceNode[0] == "ri:attachment" else fileName, "!")
        return ""
    if tagName == "time":
        return escapeText(tagWords.get("datetime", ""))
    if tagName == "ac:emoticon":
        return tagWords.get("ac:emoji-fallback", "")
    if tagName == "ac:link":
        linkWords = "".join(map(inlineText, childNodes(treeNode, "ac:link-body", "ac:plain-text-link-body"))) or "".join(
            "@…" if targetNode[0] == "ri:user" else escapeText(targetNode[1].get("ri:content-title") or targetNode[1].get("ri:filename", "")) for targetNode in childNodes(treeNode, "ri:page", "ri:attachment", "ri:user"))
        ## a page in a link has no id there, only its title, and its space where that is another one
        for pageNode in childNodes(treeNode, "ri:page"):
            spaceKey = pageNode[1].get("ri:space-key") or pageSpace
            if spaceKey and pageNode[1].get("ri:content-title"):
                return linkText(linkWords, "%swiki/display/%s/%s" % (siteAddress, spaceKey, urllib.parse.quote_plus(pageNode[1]["ri:content-title"])))
        return "*%s*" % linkWords if linkWords.strip() else ""
    if tagName == "ac:structured-macro":
        macroName = tagWords.get("ac:name")
        if macroName not in INLINE_MACROS:
            return " ".join(macroBlocks(treeNode))
        macroValue = macroWords(treeNode).get(INLINE_MACROS[macroName]) or macroName
        return linkText(macroValue, "%sbrowse/%s" % (siteAddress, macroValue)) if macroName == "jira" and re.fullmatch(r"[A-Z][A-Z0-9_]*-[0-9]+", macroValue) else "**%s**" % escapeText(macroValue)
    innerText = "".join(map(inlineText, innerNodes))
    if tagName == "a" and not tagWords.get("href", "#").startswith("#"):
        linkAddress = urllib.parse.urljoin(siteAddress, tagWords["href"])
        return (linkText(innerText, linkAddress) or linkAddress) if re.match(r"(?:https?://|mailto:)", linkAddress) else innerText
    markSign = MARK_SIGNS.get(tagName)
    return innerText if not markSign or not innerText.strip() or markSign in innerText else re.sub(r"^(\s*)(.*?)(\s*)$", lambda textMatch: textMatch[1] + markSign + textMatch[2] + markSign + textMatch[3], innerText, flags=re.S)


def blockTexts(treeNodes):
    madeBlocks, lineRun = [], []
    for treeNode in [*treeNodes, None]:
        if treeNode is not None and (isinstance(treeNode, str) or treeNode[0] not in BLOCK_TAGS or treeNode[1].get("ac:name") in INLINE_MACROS):
            lineRun.append(inlineText(treeNode))
            continue
        ## what would begin a heading, a list or a rule at the start of a line is text here
        madeBlocks.append("\n".join(re.sub(r"^([-+#=])|^(\d+)(?=[.)])", lambda signMatch: "\\" + signMatch[1] if signMatch[1] else signMatch[2] + "\\", lineText.strip()) for lineText in "".join(lineRun).strip().split("\n")))
        lineRun = []
        if treeNode is None:
            break
        tagName, _, innerNodes = treeNode
        if re.fullmatch(r"h[1-6]", tagName):
            headingText = re.sub(r"\s+", " ", "".join(map(inlineText, innerNodes))).strip()
            madeBlocks.append(headingText and "#" * int(tagName[1]) + " " + headingText)
        elif tagName in ("ul", "ol"):
            madeBlocks += listBlock([("%d. " % itemNumber if tagName == "ol" else "- ", itemNode[2] if itemNode[0] == "li" else [itemNode]) for itemNumber, itemNode in enumerate((innerNode for innerNode in innerNodes if not isinstance(innerNode, str)), 1)])
        elif tagName == "ac:task-list":
            madeBlocks += listBlock([("- ", ["☑ " if "".join(map(rawText, childNodes(taskNode, "ac:task-status"))) == "complete" else "☐ ", *(bodyNode for taskBody in childNodes(taskNode, "ac:task-body") for bodyNode in taskBody[2])]) for taskNode in childNodes(treeNode, "ac:task")])
        elif tagName == "table":
            ## a cell is one line, so a block of code in it is plain text
            tableRows = [[" ".join(escapeText("\n".join(blockText.split("\n")[1:-1])) if blockText.startswith("```") else blockText for blockText in blockTexts(cellNode[2])).replace("\n", " ") for cellNode in childNodes(rowNode, "td", "th")]
                         for sectionNode in [treeNode, *childNodes(treeNode, "thead", "tbody", "tfoot")] for rowNode in childNodes(sectionNode, "tr")]
            columnCount = max(map(len, tableRows), default=0)
            rowLines = ["| %s |" % " | ".join(rowCells + [""] * (columnCount - len(rowCells))) for rowCells in tableRows]
            madeBlocks.append("\n".join([rowLines[0], "| %s |" % " | ".join(["---"] * columnCount), *rowLines[1:]]) if columnCount else "")
        elif tagName == "pre":
            madeBlocks += fenceBlock(rawText(treeNode), "")
        elif tagName == "hr":
            madeBlocks.append("---")
        elif tagName == "blockquote":
            madeBlocks += quoteBlock(blockTexts(innerNodes))
        else:
            madeBlocks += macroBlocks(treeNode) if tagName == "ac:structured-macro" else blockTexts(innerNodes)
    return [blockText for blockText in madeBlocks if blockText]


def readText(htmlText):
    treeReader = TreeReader()
    ## the parser ends a section of plain text at its first `>`
    treeReader.feed(re.sub(r"<!\[CDATA\[(.*?)\]\]>", lambda sectionMatch: html.escape(sectionMatch[1]), htmlText, flags=re.S))
    treeReader.close()
    return "\n\n".join(blockTexts(treeReader.openNodes[0][2]))


def fieldOf(siteData, *fieldNames):
    for fieldName in fieldNames:
        siteData = siteData.get(fieldName) if isinstance(siteData, dict) else None
    return "" if siteData is None else siteData


sourceName, documentId = sys.argv[1:]
siteAnswer = json.load(sys.stdin)
documentFacts = {
    "jira": {"name": ("fields", "summary"), "kind": ("fields", "issuetype", "name"), "state": ("fields", "status", "name"), "person": ("fields", "assignee", "displayName"), "since": ("fields", "updated"), "text": ("renderedFields", "description")},
    "confluence": {"name": ("title",), "version": ("version", "number"), "since": ("version", "createdAt"), "text": ("body", "storage", "value")},
}[sourceName]
documentData = {factName: str(fieldOf(siteAnswer, *documentFacts.get(factName, ("",)))) for factName in ("name", "kind", "state", "person", "version", "since", "text")}
if not documentData["name"]:
    sys.exit(1)
siteAddress = urllib.parse.urljoin(fieldOf(siteAnswer, "self") or fieldOf(siteAnswer, "_links", "base"), "/")
pageSpace = "".join(re.findall(r"^/spaces/([^/]+)/", str(fieldOf(siteAnswer, "_links", "webui"))))
documentText = readText(documentData["text"])
saidList = fieldOf(siteAnswer, "fields", "comment", "comments") or []
shownTexts = {commentData["id"]: commentData["body"] for commentData in fieldOf(siteAnswer, "renderedFields", "comment", "comments")}
json.dump({"command": "outside-document", "arguments": {
    "source": sourceName, "id": documentId, **documentData,
    "text": documentText if len(documentText) <= TEXT_LIMIT else documentText[:TEXT_LIMIT].rpartition("\n\n")[0] or documentText[:TEXT_LIMIT],
    "said": [{"member": fieldOf(commentData, "author", "displayName"), "since": fieldOf(commentData, "created"), "text": readText(shownTexts.get(commentData["id"], ""))} for commentData in saidList[-SAID_LIMIT:]],
    "isCut": len(documentText) > TEXT_LIMIT,
    "isSaidCut": max(len(saidList), fieldOf(siteAnswer, "fields", "comment", "total") or 0) > len(saidList[-SAID_LIMIT:]),
}}, sys.stdout, ensure_ascii=False)
print()
