##
## AgentsManagerScreen.Products.py -- the root Products: the products of the team, beside Planning and Progress.
## A product is a keyword with a home: its name and summary, its Confluence space keys and its Jira project keys, recorded in the Contacts store of the team data. Plainly where none is recorded.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the products of the team data ----

## What `--manager-team-data-products` printed: after the store’s row, a row a product (`product <id> <name> <summary> <Confluence keys> <Jira keys>`), `-` where a record gives nothing.
def parseProductRows(text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "product" and len(fields) >= 6:
            product = {"id": fields[1], "name": fields[2], "summary": fields[3], "confluence": fields[4], "jira": fields[5]}
            row = newRow(fields[1], "%s  %s" % (product["name"], product["id"]), "product", False, fields)
            row["product"] = product
            rows.append(row)
    return rows


## The levels of the `products` read: registered with the list, so the list asks the read’s form rather than naming this parser.
def productsLevels(readKey, level, text):
    return {level: parseProductRows(text)}


ROW_FORMS["products"] = {"parse": productsLevels}


## The table of Products: each by its name, its id, its summary, and its Confluence and Jira keys. Plainly where none is recorded.
def productsSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    products = [held["product"] for held in rows if held.get("product")]
    if not products:
        return [looked("No product is recorded in this team data.", BOLD)]
    return tableSummaryLines(state, ("NAME", "ID", "SUMMARY", "CONFLUENCE", "JIRA"),
                             [[one["name"], one["id"], one["summary"], one["confluence"], one["jira"]] for one in products],
                             ("key", "text", "text", "text", "text"))


## ---- the plugin: `Products` ----

PRODUCTS_READS = {
    ## Every product of the team data, one read.
    "list:products": {"operation": ["--manager-team-data-products"], "rows": "products"},
    ## One record, whole, read once it is selected.
    "view:products:product": {"operation": ["--manager-team-data-products", "{id}"], "once": True},
}

registerPlugin({
    "name": "products",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "products", "label": "Products", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "summaries": {"products": {"lines": "productsSummary"}},
    "reads": PRODUCTS_READS,
    "integrates": {
        "markdown": {"on": ("products:product",)},
    },
})
