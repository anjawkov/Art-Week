#!/usr/bin/env python3
"""Collect public-domain artworks for each artist and download app-sized images.

Sources: Art Institute of Chicago API (CC0 images) and The Met Open Access
API v1.1 (CC0). Writes tools/artworks.json and ArtWeek/Resources/Artworks/*.jpg.

Usage: python3 tools/fetch_artworks.py [--per-artist 6] [--only id,id]
"""
import argparse, hashlib, io, json, os, sys, time, unicodedata, urllib.parse, urllib.request
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "ArtWeek", "Resources", "Artworks")
MANIFEST = os.path.join(ROOT, "tools", "artworks.json")
UA = {"User-Agent": "ArtWeek-app-content-builder", "AIC-User-Agent": "ArtWeek-app-content-builder"}
MAX_SIDE = 1100
GOOD_CLASSES = ("paint", "oil", "tempera", "fresco", "watercolor", "woodblock", "hanging scroll",
                "handscroll", "album leaf", "print", "pastel", "sculpture", "gouache")


def norm(s):
    s = unicodedata.normalize("NFKD", s or "").encode("ascii", "ignore").decode().lower()
    return " ".join(s.replace("-", " ").split())


def get(url, data=None, tries=3):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, data=data, headers={**UA, **({"Content-Type": "application/json"} if data else {})})
            with urllib.request.urlopen(req, timeout=40) as r:
                return r.read()
        except Exception as e:
            if i == tries - 1:
                print(f"  ! {url[:90]}: {e}", file=sys.stderr)
                return None
            time.sleep(5 * (i + 1))


CACHE_DIR = os.path.join("/tmp", "artweek-api-cache")
BAD_WORDS = ("workshop", "follower", "circle of", "school of", "style of", "after ", "copy", "attributed", "manner of", "studio of")


def name_matches(aliases, candidate):
    """Strict match: the credited artist must be one of the aliases, optionally followed by '(...)'."""
    c = norm(candidate)
    if not c or any(b in c for b in BAD_WORDS):
        return False
    for alias in aliases:
        a = norm(alias)
        if c == a or c.startswith(a + " (") or c.endswith(", called " + a):
            return True
    return False


def cached_get(url):
    os.makedirs(CACHE_DIR, exist_ok=True)
    key = os.path.join(CACHE_DIR, hashlib.md5(url.encode()).hexdigest() + ".json")
    if os.path.exists(key):
        return open(key, "rb").read()
    raw = get(url)
    if raw:
        open(key, "wb").write(raw)
    return raw


def aic(artist, aliases, limit=40):
    q = {"query": {"bool": {"must": [{"match_phrase": {"artist_title": artist}},
                                     {"term": {"is_public_domain": True}},
                                     {"exists": {"field": "image_id"}}]}},
         "sort": [{"is_boosted": "desc"}, "_score"],
         "fields": ["id", "title", "artist_title", "date_display", "image_id", "is_boosted",
                    "classification_title", "medium_display"], "limit": limit}
    raw = get("https://api.artic.edu/api/v1/artworks/search", json.dumps(q).encode())
    out = []
    for a in (json.loads(raw).get("data", []) if raw else []):
        if not name_matches(aliases, a.get("artist_title")):
            continue
        out.append({"source": "Art Institute of Chicago", "sourceId": str(a["id"]), "title": a["title"],
                    "date": a.get("date_display") or "", "classification": a.get("classification_title") or "",
                    "highlight": bool(a.get("is_boosted")),
                    "image": f"https://www.artic.edu/iiif/2/{a['image_id']}/full/843,/0/default.jpg",
                    "page": f"https://www.artic.edu/artworks/{a['id']}", "artistName": a.get("artist_title")})
    return out


def met(artist, aliases, limit=40, enough=14):
    ids = []
    for extra in ({"isHighlight": "true"}, {}):
        params = {"q": artist, "hasImages": "true", "isPublicDomain": "true", "artistOrCulture": "true", "limit": limit, **extra}
        raw = cached_get("https://collectionapi.metmuseum.org/public/collection/v1.1/search?" + urllib.parse.urlencode(params))
        for oid in ((json.loads(raw).get("objectIDs") or []) if raw else []):
            if oid not in ids:
                ids.append(oid)
    out = []
    for oid in ids:
        if len(out) >= enough:
            break
        r = cached_get(f"https://collectionapi.metmuseum.org/public/collection/v1/objects/{oid}")
        if not r:
            continue
        o = json.loads(r)
        if not o.get("isPublicDomain") or not o.get("primaryImageSmall"):
            continue
        if o.get("artistPrefix") or not name_matches(aliases, o.get("artistDisplayName")):
            continue
        out.append({"source": "The Metropolitan Museum of Art", "sourceId": str(oid), "title": o["title"],
                    "date": o.get("objectDate") or "", "classification": o.get("classification") or "",
                    "highlight": bool(o.get("isHighlight")), "image": o["primaryImageSmall"],
                    "page": o.get("objectURL") or "", "artistName": o.get("artistDisplayName")})
        time.sleep(0.1)
    return out


def rank(w):
    cls = norm(w["classification"])
    good = any(g in cls for g in GOOD_CLASSES) and "drawing" not in cls and "sketch" not in cls
    return (not w["highlight"], not good)


def pick(cands, n):
    seen, chosen = set(), []
    for w in sorted(cands, key=rank):
        key = norm(w["title"])
        if key in seen:
            continue
        seen.add(key)
        chosen.append(w)
        if len(chosen) == n:
            break
    return chosen


def download(url, path):
    raw = get(url)
    if not raw:
        return False
    img = Image.open(io.BytesIO(raw)).convert("RGB")
    img.thumbnail((MAX_SIDE, MAX_SIDE))
    img.save(path, "JPEG", quality=78, optimize=True, progressive=True)
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--per-artist", type=int, default=6)
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    artists = json.load(open(os.path.join(ROOT, "tools", "artists.json")))
    only = set(filter(None, args.only.split(",")))
    manifest = json.load(open(MANIFEST)) if os.path.exists(MANIFEST) else {}
    os.makedirs(OUT_DIR, exist_ok=True)
    for a in artists:
        if only and a["id"] not in only:
            continue
        aliases = [a["name"]] + a.get("aliases", [])
        cands = aic(a["name"], aliases) + met(a["name"], aliases)
        works = pick(cands, args.per_artist)
        kept = []
        for i, w in enumerate(works, 1):
            fname = f"{a['id']}-{i}.jpg"
            time.sleep(0.6)
            if download(w["image"], os.path.join(OUT_DIR, fname)):
                w["file"] = fname
                kept.append(w)
        manifest[a["id"]] = kept
        print(f"{a['id']:16} candidates={len(cands):3} kept={len(kept)}")
        json.dump(manifest, open(MANIFEST, "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
