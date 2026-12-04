#!/usr/bin/env python3
"""Validate catalogue structure and report URL health without following redirects."""
import argparse
import json
import pathlib
import re
import urllib.error
import urllib.parse
import urllib.request
import concurrent.futures

PATH = pathlib.Path(__file__).resolve().parents[1] / "StreamHub" / "platforms.json"
HOST = re.compile(r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}")
CATEGORIES = {"Movies & TV", "Sports", "Live", "Anime", "Documentaries"}

def validate():
    raw = PATH.read_bytes()
    assert len(raw) <= 128 * 1024
    data = json.loads(raw)
    assert data["schemaVersion"] == 1 and type(data["revision"]) is int and data["revision"] > 0
    entries = data["platforms"]
    assert 1 <= len(entries) <= 100
    import uuid
    assert len({uuid.UUID(e["id"]) for e in entries}) == len(entries)
    for e in entries:
        assert 0 < len(e["name"].strip()) <= 80 and not any(ord(c) < 32 or ord(c) == 127 for c in e["name"])
        assert 0 < len(e["icon"]) <= 80
        regions = e["regions"]
        assert 0 < len(regions) <= 250 and len(set(regions)) == len(regions)
        assert all(r == "*" or re.fullmatch("[A-Z]{2}", r) for r in regions)
        assert "*" not in regions or regions == ["*"]
        assert e["categories"] and len(set(e["categories"])) == len(e["categories"]) and set(e["categories"]) <= CATEGORIES
        assert e["pricing"] in {"free", "mixed", "subscription"}
        assert e["playbackMode"] in {"embedded", "browser"}
        url = e["url"]
        assert not any(c.isspace() or c == "\\" for c in url)
        p = urllib.parse.urlsplit(url)
        assert p.scheme == "https" and p.hostname and HOST.fullmatch(p.hostname)
        assert not p.hostname.endswith((".local", ".localhost", ".internal", ".test", ".invalid", ".example", ".onion"))
        assert p.port in (None, 443) and p.username is None and p.password is None and not p.query and not p.fragment
    return entries

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

def check(entry):
    opener = urllib.request.build_opener(NoRedirect())
    try:
        req = urllib.request.Request(entry["url"], method="HEAD", headers={"User-Agent": "StreamHub-Catalogue-Health/1"})
        with opener.open(req, timeout=12) as response:
            return entry["name"], f"HTTP {response.status}"
    except urllib.error.HTTPError as exc:
        return entry["name"], f"HTTP {exc.code} - review (redirects / anti-bot / region may be expected)"
    except Exception as exc:
        return entry["name"], f"Unavailable - review ({type(exc).__name__})"

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--health", action="store_true")
    args = parser.parse_args()
    entries = validate()
    print(f"Catalogue valid: {len(entries)} platforms")
    if args.health:
        print("\n| Platform | HEAD result |\n|---|---|")
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as executor:
            for name, result in executor.map(check, entries):
                print(f"| {name} | {result} |")
        print("\nURL health is advisory, not playback availability. Redirects are never followed or applied.")
