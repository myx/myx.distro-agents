#!/usr/bin/env python3
## AgentsRigPortalPartCut.py <names, one a line> <closed calls, one a line> -- the answer of a part, from stdin to stdout, without what the person may not have. The columns and fields of these names go from every table, record and form, at any depth, and so do their values.
## So does every button, page, option, field and form that leads to a closed call. What waits for the person, and a node, stay without the call. Values are data, and are not searched for calls.

import json
import sys

cutNames, closedCalls = ([wordText for wordText in wordLines.split("\n") if wordText] for wordLines in sys.argv[1:3])


def isClosed(leadingEntry):
    return isinstance(leadingEntry, dict) and (leadingEntry.get("call") in closedCalls or leadingEntry.get("address") in closedCalls or isClosed(leadingEntry.get("block")))


def openNode(nodeData, nodeName=""):
    if isinstance(nodeData, dict):
        return {keyName: childData if keyName in ("value", "values", "cells") else openNode(childData, keyName)
                for keyName, childData in nodeData.items() if keyName in ("value", "values", "cells") or not isClosed(childData)}
    if not isinstance(nodeData, list):
        return nodeData
    if nodeName == "rows":
        return [openNode(rowData) if isinstance(rowData, dict) and "cells" in rowData else rowData for rowData in nodeData]
    if nodeName in ("entries", "nodes"):
        return [{keyName: childData for keyName, childData in entryData.items() if keyName not in ("call", "values")} if isClosed(entryData) else entryData for entryData in nodeData]
    return [openNode(childData) for childData in nodeData if not isClosed(childData)]


def isCut(declaredEntry):
    ## a column may be its bare name, and a field a pair of name and value
    return (declaredEntry.get("name") if isinstance(declaredEntry, dict) else declaredEntry[0] if isinstance(declaredEntry, list) and declaredEntry else declaredEntry) in cutNames


def cutValue(declaredEntry, givenValue):
    ## the value of a field that holds rows has columns of its own
    if isinstance(declaredEntry, dict) and isinstance(declaredEntry.get("fields"), list) and isinstance(givenValue, list):
        return [cutRow(declaredEntry["fields"], rowData) for rowData in givenValue]
    return cutNode(givenValue)


def cutRow(declaredList, rowData):
    if isinstance(rowData, dict) and "cells" in rowData:
        return dict(rowData, cells=cutRow(declaredList, rowData["cells"]))
    if isinstance(rowData, dict):
        namedEntries = {declaredEntry.get("name"): declaredEntry for declaredEntry in declaredList if isinstance(declaredEntry, dict)}
        return {cellName: cutValue(namedEntries.get(cellName), cellValue) for cellName, cellValue in rowData.items() if cellName not in cutNames}
    if isinstance(rowData, list):
        return [cutValue(declaredList[cellIndex] if cellIndex < len(declaredList) else None, cellValue) for cellIndex, cellValue in enumerate(rowData) if cellIndex >= len(declaredList) or not isCut(declaredList[cellIndex])]
    return rowData


def cutNode(nodeData):
    if isinstance(nodeData, list):
        return [cutNode(childData) for childData in nodeData]
    if not isinstance(nodeData, dict):
        return nodeData
    declaredList = next((nodeData[listName] for listName in ("columns", "fields") if isinstance(nodeData.get(listName), list)), None)
    if declaredList is None:
        return {keyName: cutNode(childData) for keyName, childData in nodeData.items()}
    cutData = {}
    for keyName, childData in nodeData.items():
        if childData is declaredList:
            cutData[keyName] = [cutNode(declaredEntry) for declaredEntry in declaredList if not isCut(declaredEntry)]
        elif keyName == "rows" and isinstance(childData, list):
            cutData[keyName] = [cutRow(declaredList, rowData) for rowData in childData]
        elif keyName == "values" and isinstance(childData, dict):
            cutData[keyName] = cutRow(declaredList, childData)
        elif keyName == "value":
            cutData[keyName] = cutValue(nodeData, childData)
        else:
            cutData[keyName] = cutNode(childData)
    return cutData


json.dump(cutNode(openNode(json.load(sys.stdin))), sys.stdout, separators=(",", ":"))
