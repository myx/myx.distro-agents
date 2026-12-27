#!/usr/bin/env python3
## AgentsRigPortalPartCut.py <names, one a line> -- the answer of a part, from stdin to stdout, without the columns and fields of these names: in every table, record and form, at any depth, what declares them goes and so do their values.

import json
import sys

cutNames = [cutName for cutName in sys.argv[1].split("\n") if cutName]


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


json.dump(cutNode(json.load(sys.stdin)), sys.stdout)
