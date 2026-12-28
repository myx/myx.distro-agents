##
## AgentsManagerScreen.Products.py -- the root Products: the products of the team, beside Planning and Progress.
## A product is a keyword with a home: its name and summary, its Confluence space keys and its Jira project keys, recorded in the Contacts store of the team data, and the projects that name it in their own `project.inf`
## (`Declares: magic-team:product:<id>`). A product is listed too where only a project names it, or only a contact holds a tier for it (`--scope-tier <id>=<tier>`): it reads as not recorded, with the access of the contacts
## in the ACCESS column. A product that a Confluence card names (the cache of `--product-cards-refresh`) is listed too, with its card’s page id in the CARD column. Plainly where there is none.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## ---- the products of the team data ----

## What `--manager-team-data-products` printed: the store’s row, `noproduct <count of projects that name no product>`, then a row a product (`product <id> <name> <summary> <Confluence keys> <Jira keys> <projects> <recorded|unrecorded> <access> <card page id>`),
## `-` where there is nothing.
def parseProductRows(text):
    rows = []
    outside = "0"
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "noproduct" and len(fields) >= 2:
            outside = fields[1]
        elif fields[0] == "product" and len(fields) >= 9:
            product = {"id": fields[1], "name": fields[2], "summary": fields[3] if fields[7] == "recorded" else "not recorded", "confluence": fields[4], "jira": fields[5],
                       "projects": fields[6], "state": fields[7], "access": fields[8], "card": fields[9] if len(fields) >= 10 else "-", "outside": outside}
            row = newRow(fields[1], "%s  %s" % (product["name"], product["id"]), "product", False, fields)
            row["product"] = product
            rows.append(row)
    for row in rows:
        row["product"]["outside"] = outside
    return rows


## The levels of the `products` read: registered with the list, so the list asks the read’s form rather than naming this parser.
def productsLevels(readKey, level, text):
    return {level: parseProductRows(text)}


ROW_FORMS["products"] = {"parse": productsLevels}


## What `--manager-product-list` printed, of which the `tier <product id> <contact id> <tier> <via>` rows are read here: a row for each contact that holds a tier at a product; any other row is passed over.
def productTiersLevels(readKey, level, text):
    rows = []
    for line in text.splitlines():
        fields = line.split("\t")
        if fields[0] == "tier" and len(fields) >= 5:
            row = newRow("%s:%s" % (fields[1], fields[2]), "%s  %s" % (fields[1], fields[2]), "product-tier", False, fields)
            row["productTier"] = fields[1:5]
            rows.append(row)
    return {level: rows}


ROW_FORMS["product-tiers"] = {"parse": productTiersLevels}


## The table of Products: each by its name, its id, its summary, its Confluence and Jira keys, and the projects that name it; then how many projects name no product. Plainly, with the way to record one, where there is none.
def productsSummary(state, path, row, form):
    rows = state.rows.get(levelKey(path))
    if rows is None:
        return None
    products = [held["product"] for held in rows if held.get("product")]
    if not products:
        return [looked("No product is recorded in this team data.", BOLD),
                "No project names one either. Record one with DistroAgentsContacts.fn.sh --collect-product --id <id> --name <text>, and name it in a project.inf with `Declares: magic-team:product:<id>`."]
    lines = tableSummaryLines(state, ("NAME", "ID", "SUMMARY", "ACCESS", "PROJECTS", "CONFLUENCE", "JIRA", "CARD"),
                              [[one["name"], one["id"], one["summary"], one["access"], one["projects"], one["confluence"], one["jira"], one["card"]] for one in products],
                              ("key", "text", "text", "text", "text", "text", "text", "text"))
    lines += ["", "%s projects name no product." % products[0]["outside"]]
    tiers = [held["productTier"] for held in state.rows.get(pluginLevel("products", "tiers")) or () if held.get("productTier")]
    if tiers:
        lines += [""] + tableSummaryLines(state, ("PRODUCT", "CONTACT", "TIER", "VIA"), [list(tier) for tier in tiers], ("key", "text", "enum", "text"))
    return lines


## ---- the plugin: `Products` ----

PRODUCTS_READS = {
    ## Every product of the team data, recorded or named by a project, one read.
    "list:products": {"operation": ["--manager-team-data-products"], "rows": "products", "also": ("list:products/tiers",)},
    ## The tiers held at each product, read beside the list.
    "list:products/tiers": {"operation": ["--manager-product-list"], "rows": "product-tiers"},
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
