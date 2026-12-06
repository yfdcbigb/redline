#!/usr/bin/env python3
"""Print a realm's Render(path) output via the node's JSON-RPC (vm/qrender).

usage: qrender.py <rpc host:port or URL> <pkgpath> [path]
Example: qrender.py 127.0.0.1:26657 gno.land/r/g1a39g87mv43s5v8kwpmmpv844g2j3tn6uq3zcyt/redline/v0 ""
Read-only: an ABCI query, no transaction, no key.
"""
import base64
import json
import sys
import urllib.parse
import urllib.request


def qrender(remote, pkgpath, path):
    if not remote.startswith("http"):
        remote = "http://" + remote
    data = (pkgpath + ":" + path).encode()
    url = remote.rstrip("/") + "/abci_query?" + urllib.parse.urlencode(
        {"path": '"vm/qrender"', "data": "0x" + data.hex()})
    with urllib.request.urlopen(url, timeout=60) as r:
        res = json.load(r)["result"]["response"]
    base = res.get("ResponseBase", res)
    if base.get("Error"):
        raise SystemExit("query error: " + json.dumps(base.get("Error")) + " " + (base.get("Log") or ""))
    return base64.b64decode(base.get("Data") or "").decode("utf-8")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    out = qrender(sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "")
    sys.stdout.buffer.write(out.encode("utf-8"))
