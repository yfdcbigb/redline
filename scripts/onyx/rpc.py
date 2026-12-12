#!/usr/bin/env python3
"""Read-only chain helpers for scripts/onyx (no keys, no transactions).

usage:
  rpc.py network <remote>              chain id the node reports (/status)
  rpc.py height  <remote>              latest block height
  rpc.py qfile   <remote> <pkgpath>    exit 0 and print the file list if the package is live
  rpc.py qeval   <remote> <pkg> <expr> first result of vm/qeval_json, printed as plain text
  rpc.py qevalall <remote> <pkg> <expr> all results, tab-separated
  rpc.py blocktime <remote> <height>   UTC time of a block (YYYY-MM-DD HH:MM:SS)
  rpc.py balance <remote> <addr>       ugnot balance (0 for an unknown account)
  rpc.py gpas    <base url> <pkgpath>  "<status>\t<verdict at>\t<detail>" from the onyx package
                                       status page, or "unknown"
  rpc.py pkgmeta <remote> <pkgpath> [gpas url]
                                       "<live|inert|absent>\t<creator>\t<submit height>\t<max deposit>\t<reason>"
                                       from vm/qpkgmeta_json (v1.8.1); a node without that query
                                       falls back to vm/qfile (live) and the gpas page (inert).
                                       Exits non-zero when the node cannot be reached.
  rpc.py sequence <remote> <addr>      "<sequence>\t<account number>" (0\t- for an unknown account)
  rpc.py storage <remote> <pkgpath>    "<bytes>\t<deposit ugnot>" from vm/qstorage
<remote> is host:port or an http(s) URL.
"""
import base64
import html
import json
import re
import sys
import time
import urllib.parse
import urllib.request


def url_of(remote):
    if not remote.startswith("http"):
        remote = "http://" + remote
    return remote.rstrip("/")


def fetch(req, tries=4):
    """Body of a GET/POST, retried on network errors and timeouts (read-only calls only)."""
    for i in range(tries):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except urllib.error.HTTPError:
            raise
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError):
            if i == tries - 1:
                raise
            time.sleep(5)


def get_json(url):
    return json.loads(fetch(url))


def abci(remote, path, data):
    # JSON-RPC POST, as gnokey does (gnodev's lazy loader only sees this form)
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "abci_query",
                       "params": {"path": path, "data": base64.b64encode(data.encode()).decode()}}).encode()
    req = urllib.request.Request(url_of(remote), body, {"Content-Type": "application/json"})
    res = json.loads(fetch(req))["result"]["response"]
    base = res.get("ResponseBase", res)
    if base.get("Error"):
        return None, (base.get("Log") or json.dumps(base.get("Error")))
    return base64.b64decode(base.get("Data") or "").decode("utf-8"), None


def status(remote):
    return get_json(url_of(remote) + "/status")["result"]


def plain(v):
    """Render one qeval_json result value as text."""
    if isinstance(v, dict):
        val = v.get("V")
        if isinstance(val, dict):
            for k in ("value", "N"):
                if k in val:
                    return str(val[k])
        if "value" in v:
            return str(v["value"])
        if isinstance(v.get("N"), str):  # integers: 8 bytes, little-endian, base64
            return str(int.from_bytes(base64.b64decode(v["N"]), "little", signed=True))
        if (v.get("T") or {}).get("@type") == "/gno.PrimitiveType" and "N" not in v:
            return "0"  # zero values carry no N
    return json.dumps(v)


def gpas(base, pkgpath):
    url = base.rstrip("/") + "/?" + urllib.parse.urlencode({"path": pkgpath})
    try:
        with urllib.request.urlopen(url, timeout=60) as r:
            page = r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:  # unknown paths come back as 404 with the same page
        page = e.read().decode("utf-8", "replace")
    m = re.search(r'<a href="/\?path=' + re.escape(pkgpath) + r'">[^<]*</a></td><td>([^<]*)</td><td>([^<]*)</td>', page)
    if not m:
        return "unknown"
    rest = page[m.end():]
    end = rest.find("All packages")
    detail = re.sub(r"<[^>]+>", " ", rest[:end if end >= 0 else 2000])
    detail = re.sub(r"\s+", " ", html.unescape(detail)).replace("\\", "").strip()
    return "\t".join([html.unescape(m.group(1)).strip(), m.group(2).strip(), detail[:600]])


def main(argv):
    if len(argv) < 3:
        raise SystemExit(__doc__)
    cmd, remote = argv[1], argv[2]
    if cmd == "network":
        print(status(remote)["node_info"]["network"])
    elif cmd == "height":
        print(status(remote)["sync_info"]["latest_block_height"])
    elif cmd == "qfile":
        out, err = abci(remote, "vm/qfile", argv[3])
        if err is not None or not out.strip():
            lines = (err or "empty package").strip().splitlines()
            why = next((l for l in lines if re.search(r"not available|not found|unknown|invalid", l)), lines[-1])
            sys.stderr.write(re.sub(r"^\s*\d+\s+\S+:\d+ - ", "", why).strip() + "\n")
            return 1
        print(" ".join(out.split()))
    elif cmd == "qeval":
        out, err = abci(remote, "vm/qeval_json", argv[3] + "." + argv[4])
        if err is not None:
            sys.stderr.write(err.strip() + "\n")
            return 1
        res = json.loads(out).get("results") or []
        sys.stdout.buffer.write((plain(res[0]) if res else "").encode("utf-8"))
    elif cmd == "qevalall":
        out, err = abci(remote, "vm/qeval_json", argv[3] + "." + argv[4])
        if err is not None:
            sys.stderr.write(err.strip() + "\n")
            return 1
        res = json.loads(out).get("results") or []
        sys.stdout.buffer.write("\t".join(plain(r) for r in res).encode("utf-8"))
    elif cmd == "blocktime":
        t = get_json(url_of(remote) + "/block?height=" + argv[3])["result"]["block_meta"]["header"]["time"]
        print(t[:19].replace("T", " "))
    elif cmd == "balance":
        out, err = abci(remote, "bank/balances/" + argv[3], "")
        m = re.search(r"(\d+)ugnot", out or "")
        print(m.group(1) if m else 0)
    elif cmd == "gpas":
        print(gpas(remote, argv[3]))
    elif cmd == "pkgmeta":
        out, err = abci(remote, "vm/qpkgmeta_json", argv[3])
        if err is None:
            m = json.loads(out)
            print("\t".join([m.get("status", ""), m.get("creator", ""), str(m.get("height", "")),
                             m.get("max_deposit", ""), m.get("reason", "")]))
        else:
            # no qpkgmeta_json on this node: live via qfile, parked via gpas
            out, err2 = abci(remote, "vm/qfile", argv[3])
            if err2 is None and out.strip():
                print("live\t\t\t\t(qfile; no qpkgmeta_json)")
            elif not re.search(r"not available|not found|unknown|invalid", err2 or "empty"):
                sys.stderr.write((err2 or "") + "\n")
                return 3
            elif len(argv) > 4 and argv[4] and gpas(argv[4], argv[3]) != "unknown":
                print("inert\t\t\t\t(gpas; no qpkgmeta_json)")
            else:
                print("absent\t\t\t\t(qfile and gpas; no qpkgmeta_json)")
    elif cmd == "sequence":
        out, err = abci(remote, "auth/accounts/" + argv[3], "")
        if err is not None:
            sys.stderr.write(err.strip() + "\n")
            return 1
        acc = (json.loads(out) or {}) if out and out.strip() not in ("", "null") else {}
        base = acc.get("BaseAccount", acc) if isinstance(acc, dict) else {}
        print("%s\t%s" % (base.get("sequence", "0"), base.get("account_number", "-")))
    elif cmd == "storage":
        out, err = abci(remote, "vm/qstorage", argv[3])
        if err is not None:
            sys.stderr.write(err.strip() + "\n")
            return 1
        m = re.search(r"storage: (\d+), deposit: (\d+)", out)
        print("%s\t%s" % (m.group(1), m.group(2)) if m else "0\t0")
    else:
        raise SystemExit(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
