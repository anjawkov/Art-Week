#!/usr/bin/env python3
"""Assemble ArtWeek/Resources/Content/content.json from tools/content/*.py and tools/artworks.json."""
import importlib.util, json, os, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "content")
OUT = os.path.join(ROOT, "ArtWeek", "Resources", "Content", "content.json")
IMG_DIR = os.path.join(ROOT, "ArtWeek", "Resources", "Artworks")


def load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(SRC, name + ".py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def main():
    manifest = json.load(open(os.path.join(ROOT, "tools", "artworks.json")))
    artists = []
    for name in ["classic_a", "classic_b", "classic_c", "contemporary"]:
        artists += load(name).ARTISTS
    ids = [a["id"] for a in artists]
    assert len(ids) == len(set(ids)), "duplicate artist id"

    # Famous works from Wikimedia Commons, downloaded at build time (tools/fetch_iconic.sh).
    iconic, counts = {}, {}
    for it in json.load(open(os.path.join(ROOT, "tools", "iconic.json"))):
        counts[it["artist"]] = counts.get(it["artist"], 0) + 1
        iconic.setdefault(it["artist"], []).append({
            "file": f'{it["artist"]}-icon-{counts[it["artist"]]}.jpg', "title": it["title"], "date": it["date"],
            "source": f'{it["location"]} (Wikimedia Commons)',
            "page": "https://commons.wikimedia.org/wiki/File:" + it["commons"].replace(" ", "_")})

    out_artists = []
    for a in artists:
        works = list(iconic.get(a["id"], []))
        famous = {w["title"].lower() for w in works}
        for w in manifest.get(a["id"], []):
            if os.path.exists(os.path.join(IMG_DIR, w["file"])) and w["title"].lower() not in famous:
                works.append({k: w[k] for k in ("file", "title", "date", "source", "page")})
        out_artists.append({
            "id": a["id"], "name": a["name"], "lifespan": a["lifespan"], "nationality": a["nationality"],
            "era": a["era"], "group": a["group"], "bio": a["bio"], "career": a["career"],
            "topWorks": [{"title": t, "year": y, "location": l} for t, y, l in a["topWorks"]],
            "marketFact": a["marketFact"], "marketSource": a["marketSource"],
            "whyMarketCares": a["whyMarketCares"], "artworks": works,
        })

    lessons_mod = load("lessons")
    lessons, quiz = [], []
    for l in lessons_mod.LESSONS:
        qids = []
        for i, q in enumerate(l["questions"], 1):
            qid = f"q-{l['id']}-{i}"
            qids.append(qid)
            quiz.append({"id": qid, "kind": "lesson", **q})
        lessons.append({k: l[k] for k in ("id", "chapter", "number", "title", "financeTerms", "cards", "keyTakeaway")} | {"quizIds": qids})

    # Text questions from key works: "Who made X?" with distractors from the same group.
    rng = random.Random(7)
    for a in artists:
        peers = [p["name"] for p in artists if p["id"] != a["id"] and p["group"] == a["group"]]
        others = [p["name"] for p in artists if p["id"] != a["id"] and p["group"] != a["group"]]
        for i, (title, year, location) in enumerate(a["topWorks"][:2], 1):
            pool = rng.sample(peers, min(2, len(peers)))
            pool += rng.sample(others, 3 - len(pool))
            options = pool + [a["name"]]
            rng.shuffle(options)
            quiz.append({"id": f"q-{a['id']}-w{i}", "kind": "artist-fact",
                         "prompt": f"Who made {title} ({year})?", "options": options,
                         "answerIndex": options.index(a["name"]),
                         "explanation": f"{title} is by {a['name']}. You can see it at: {location}."})

    extras = load("extras")
    for p in extras.PRICES:
        assert p["artistId"] in ids, p["artistId"]
    prices = [{"id": f"price-{i}", **p} for i, p in enumerate(extras.PRICES, 1)]
    glossary = [{"term": t, "definition": d} for t, d in sorted(extras.GLOSSARY, key=lambda x: x[0].lower())]

    content = {"lessons": lessons, "artists": out_artists, "quiz": quiz,
               "newsSources": lessons_mod.NEWS_SOURCES, "newsKeywords": lessons_mod.NEWS_KEYWORDS,
               "prices": prices, "fairs": extras.FAIRS, "glossary": glossary}
    json.dump(content, open(OUT, "w"), ensure_ascii=False, indent=1)
    imgs = sum(len(a["artworks"]) for a in out_artists)
    print(f"artists={len(out_artists)} with_images={sum(1 for a in out_artists if a['artworks'])} "
          f"images={imgs} lessons={len(lessons)} text_questions={len(quiz)} prices={len(prices)} "
          f"fairs={len(extras.FAIRS)} glossary={len(glossary)}")


if __name__ == "__main__":
    main()
