##
## AgentsManagerScreen.Products.py -- the root Products: the products of the team, beside Planning and Progress.
## No product source is registered, so the page states that in one line and lists no rows.
## A part of the manager screen (LocalManagerScreen.py of `myx.distro-.local`): that file executes it, in its own namespace and in the
## order of its PARTS, and it is never run by itself.
##

## The page's empty state: one sentence, and no rows.
def productsSummary(state, path, row, form):
    return [looked("No product source is registered.", BOLD)]


registerPlugin({
    "name": "products",
    "apps": ("agents",),
    "mount": "magic-team",
    "root": {"id": "products", "label": "Products", "group": "team",
             "when": {"shown": "teamDataHere", "says": "no team data is configured for this workspace"}},
    "summaries": {"products": {"lines": "productsSummary"}},
})
