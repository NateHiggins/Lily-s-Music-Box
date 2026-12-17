"""Coverage checker and renderer for the PROPOSED year revision of the two papers.

Reads the live archive in game/data/newspapers/ (read only) and the batch
decision files in ./batches/*.json. Every printed slot of every date in a
batch must carry exactly one decision. Writes:
  ./batches/<batch>.md   the batch for reading: proposed prose beside the old
  ./COVERAGE.md          one row per date: decided slots, changes, batch

Nothing here touches game data. Run from anywhere:
  python distribution/showcase/reviews/press-year/coverage.py [--root <checkout>]
"""
from __future__ import annotations

import argparse
import datetime as dt
import glob
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STATUSES = {"KEEP", "PROTECT", "RECUT", "REPLACE", "ADD", "CUT"}
CHANGES = {"RECUT", "REPLACE", "ADD"}
FIRST = dt.date(1928, 11, 10)
LAST = dt.date(1929, 11, 9)


def batch_windows():
    """52 batches: seven days from Saturday 10 Nov 1928; the last runs 1-9 Nov 1929."""
    out, start, n = [], FIRST, 1
    while start <= LAST:
        end = start + dt.timedelta(days=6)
        if n == 52:
            end = LAST
        out.append((n, start, min(end, LAST)))
        start, n = end + dt.timedelta(days=1), n + 1
    return out


def text_of(v):
    if isinstance(v, str):
        return v
    return json.dumps(v, ensure_ascii=False, sort_keys=True)


def sha(v):
    return hashlib.sha1(text_of(v).replace("\r\n", "\n").encode("utf-8")).hexdigest()[:10]


def load_slots(root):
    news = os.path.join(root, "game", "data", "newspapers")
    slots = {}
    for f in sorted(glob.glob(os.path.join(news, "1*.json"))):
        for issue in json.load(open(f, encoding="utf-8"))["issues"]:
            d = issue["date"]
            for paper in ("record", "speaker"):
                e = issue.get(paper) or {}
                for k in ("ear", "lead", "wire", "editorial"):
                    if k in e:
                        slots[f"{d}/{paper}/{k}"] = e[k]
                for i, c in enumerate(e.get("columns", []), 1):
                    slots[f"{d}/{paper}/col{i}"] = c
                for i, c in enumerate((e.get("back") or {}).get("columns", []), 1):
                    slots[f"{d}/{paper}/back{i}"] = c
    pics = json.load(open(os.path.join(news, "pictures.json"), encoding="utf-8"))
    for kind in ("fronts", "features", "dramas", "sections"):
        for p in pics.get(kind, []):
            key = f"{p['date']}/{p.get('paper', 'speaker')}/{kind[:-1]}"
            n, k = 2, key
            while k in slots:
                k, n = f"{key}{n}", n + 1
            slots[k] = p
    for c in json.load(open(os.path.join(news, "cartoons.json"), encoding="utf-8"))["cartoons"]:
        slots[f"{c['date']}/speaker/cartoon"] = c
    return slots


def short(v, n=140):
    if isinstance(v, str):
        s = v
    elif isinstance(v, dict):
        s = " | ".join(str(v.get(k)) for k in ("headline", "title", "caption") if v.get(k)) or text_of(v)
    else:
        s = text_of(v)
    return s if len(s) <= n else s[: n - 1] + "…"


def render_value(v):
    if isinstance(v, str):
        return "> " + v
    lines = []
    for k in ("headline", "deck", "title", "byline", "kind", "body", "caption", "foot", "next"):
        if v.get(k):
            lines.append(f"> **{k}:** {v[k]}")
    if v.get("stills"):
        for s in v["stills"]:
            lines.append(f"> **still:** {s.get('caption', '')}")
    if v.get("pictures"):
        for s in v["pictures"]:
            lines.append(f"> **picture:** {s.get('caption', '')}")
    return "\n>\n".join(lines) if lines else "> " + text_of(v)


def words(v):
    if isinstance(v, str):
        return len(v.split())
    return sum(len(str(v.get(k, "")).split()) for k in ("headline", "deck", "body", "caption"))


# Mirrors tools/audit_newspapers.py budgets and vocabulary for proposed copy.
FORBIDDEN = ["email", "e-mail", "computer", "online", "internet", "television", "televis", "app ",
             "antibiotic", "penicillin", "nazi", "hitler", "world war ii", "second world war", "orison",
             "okay", "ok ", "teenager", "robot", "laser", "nylon", "plastic", "microwave", "jet ", "radar",
             "transistor"]
# The quarter's line is never named or pictured (Lily, 14 Dec 2026); whole words only.
UNSAID = ["ghetto", "mist", "mists", "barrier", "boundary", "confined", "confinement", "prisoner", "prisoners"]
RESIDENTS = ["peter wren", "cal dwyer", "omar bell", "mae kessler", "juno kells", "rhea sato", "nadia quell",
             "evelyn marsh", "teresa vale", "lena ortiz", "mina"]


def _strings(v):
    """Every printed string in a proposal, nested lists and dicts included."""
    if isinstance(v, str):
        return [v]
    if isinstance(v, dict):
        return [s for k, x in v.items() if k not in ("image", "paper", "date", "treatment") for s in _strings(x)]
    if isinstance(v, list):
        return [s for x in v for s in _strings(x)]
    return []


# Souvenir features (SPINE.md): word budgets per new slot part.
SOUVENIR = {"corner": (12, 50), "notice": (8, 35), "inkaffairs": (40, 90), "inkwell": (50, 110),
            "advice": (50, 110), "serial": (80, 130), "serialnote": (5, 25), "stars": (120, 170), "recipe": (50, 100),
            "map": (60, 120), "interview": (60, 130), "letter": (30, 90)}


def souvenir_check(part, p, wc):
    out = []
    base = part.rstrip("0123456789")
    if base in SOUVENIR:
        lo, hi = SOUVENIR[base]
        n = wc(" ".join(_strings({k: v for k, v in p.items() if k not in ("headline", "byline", "title", "chapter")})))
        if not lo <= n <= hi:
            out.append(f"{base} {n} words ({lo}-{hi})")
    elif base == "riddle":
        if not 4 <= wc(p.get("ask", "")) <= 25:
            out.append(f"riddle ask {wc(p.get('ask', ''))} words (4-25)")
        if "answer" in p and not 2 <= wc(p["answer"]) <= 25:
            out.append(f"riddle answer {wc(p['answer'])} words (2-25)")
    elif base == "card":
        for r in p.get("residents", []):
            n = wc(" ".join(_strings(r)))
            if n > 70:
                out.append(f"card resident {n} words (<=70)")
    elif base == "strip":
        panels = p.get("panels", [])
        if len(panels) != 3:
            out.append(f"strip has {len(panels)} panels (3)")
        for x in panels:
            if wc(x.get("staging", "")) > 25 or wc(x.get("lettering", "")) > 12:
                out.append("strip panel over budget (staging 25, lettering 12)")
    elif base == "crossword":
        g = p.get("grid", [])
        if len(g) != 5 or any(len(r) != 5 for r in g):
            out.append("crossword grid must be 5 rows of 5 (use # for a block)")
        else:
            words = {}
            for i, r in enumerate(g):
                for m in __import__("re").finditer(r"[A-Z]{2,}", r):
                    words[("A", i, m.start())] = m.group(0)
            cols = ["".join(r[j] for r in g) for j in range(5)]
            for j, c in enumerate(cols):
                for m in __import__("re").finditer(r"[A-Z]{2,}", c):
                    words[("D", m.start(), j)] = m.group(0)
            given = {x.get("answer", "").upper() for x in p.get("across", []) + p.get("down", [])}
            missing = sorted(set(words.values()) - given)
            extra = sorted(given - set(words.values()))
            if missing or extra:
                out.append(f"crossword clues do not match grid (unclued {missing}, not in grid {extra})")
    return out


def house_check(slot, p):
    out, part = [], slot.split("/")[2]
    wc = lambda s: len(str(s).split())
    if isinstance(p, str):
        body = p
    else:
        body = " ".join(_strings(p))
        h = str(p.get("headline", ""))
        out += souvenir_check(part, p, wc)
        if part == "lead":
            if not 50 <= wc(p.get("body", "")) <= 100:
                out.append(f"lead body {wc(p.get('body', ''))} words (50-100)")
            if len(h) >= 80:
                out.append(f"lead headline {len(h)} chars (<80)")
        elif part.startswith("col") or part.startswith("back"):
            if not 22 <= wc(p.get("body", "")) <= 62:
                out.append(f"column body {wc(p.get('body', ''))} words (22-62)")
            if len(h) >= (90 if part.startswith("back") else 80):
                out.append(f"headline {len(h)} chars")
        elif part == "editorial" and not 100 <= wc(p.get("body", "")) <= 140:
            out.append(f"editorial body {wc(p.get('body', ''))} words (100-140)")
    low = " " + body.lower() + " "
    import re as _re  # whole words, as tools/audit_newspapers.py matches them
    out += [f"forbidden word '{w.strip()}'" for w in FORBIDDEN
            if _re.search(r"\b" + _re.escape(w.strip()) + ("" if w.strip() == "televis" else r"\b"), low)]
    out += [f"resident name '{r}'" for r in RESIDENTS if _re.search(r"\b" + _re.escape(r) + r"\b", low)]
    import re
    # 'the Barrier' (capital B) is Byrd's Ross Ice Barrier, real geography, and is allowed.
    text = body if isinstance(body, str) else str(body)
    out += [f"unsaid word '{w}' (read in context)" for w in UNSAID
            if re.search(rf"\b{w}\b", text if w == "barrier" else low)]
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=os.path.abspath(os.path.join(HERE, "..", "..", "..", "..")))
    ap.add_argument("--archive-root", default=None,
                    help="checkout whose game/data/newspapers is the source (default: --root)")
    a = ap.parse_args()
    slots = load_slots(a.archive_root or a.root)
    windows = {n: (s, e) for n, s, e in batch_windows()}
    errors, decided, per_date = [], {}, {}
    batches = []
    for f in sorted(glob.glob(os.path.join(HERE, "batches", "*.json"))):
        b = json.load(open(f, encoding="utf-8"))
        n = int(b["batch"])
        s, e = windows[n]
        dates = [(s + dt.timedelta(days=i)).isoformat() for i in range((e - s).days + 1)]
        mine = {k for k in slots if k[:10] in dates}
        seen = set()
        for d in b["decisions"]:
            k, st = d["slot"], d["status"]
            if st not in STATUSES:
                errors.append(f"{f}: {k}: bad status {st}")
            if k[:10] not in dates:
                errors.append(f"{f}: {k}: date outside batch {n}")
            if k in seen:
                errors.append(f"{f}: {k}: decided twice")
            seen.add(k)
            if st != "ADD" and k not in slots:
                errors.append(f"{f}: {k}: no such slot in the archive")
            if st == "ADD" and k in slots:
                errors.append(f"{f}: {k}: ADD on an existing slot")
            if st in CHANGES and not d.get("proposed"):
                errors.append(f"{f}: {k}: {st} without proposed text")
            if not d.get("reason"):
                errors.append(f"{f}: {k}: no reason")
            if k in slots and d.get("source_sha") and d["source_sha"] != sha(slots[k]):
                errors.append(f"{f}: {k}: archive changed since this decision (source_sha)")
            if k in slots and st in ("RECUT", "REPLACE") and not d.get("source_sha"):
                errors.append(f"{f}: {k}: change without source_sha")
            if d.get("proposed"):
                errors += [f"{f}: {k}: {m}" for m in house_check(k, d["proposed"])]
            decided[k] = (n, d)
        missing = sorted(mine - seen)
        if b.get("status") != "partial":
            errors += [f"{f}: {k}: undecided" for k in missing]
        batches.append((n, f, b, dates, missing))
        for k in seen | mine:
            per_date.setdefault(k[:10], []).append(k)

    for n, f, b, dates, missing in batches:
        out = [f"# Batch {n:02d}: {dates[0]} to {dates[-1]}", "",
               "Evidence class: **INERT**. Every RECUT, REPLACE and ADD below is **PROPOSED** copy for Lily's read "
               "(ruling **press_copy_drafting_20261216**). Nothing here is in game data.", "",
               f"Status: **{b.get('status', 'draft')}**. Theme: {b.get('theme', '')}", ""]
        if b.get("notes"):
            out += [b["notes"], ""]
        out += ["## Changes", ""]
        for d in b["decisions"]:
            if d["status"] not in CHANGES | {"CUT"}:
                continue
            k = d["slot"]
            out += [f"### {k} • {d['status']}", "", f"*Why:* {d['reason']}", ""]
            if k in slots:
                out += ["**Now:**", "", render_value(slots[k]), ""]
            if d.get("proposed"):
                out += [f"**Proposed** ({words(d['proposed'])} words):", "", render_value(d["proposed"]), ""]
        out += ["## Kept and protected", "", "| Slot | Status | Item | Reason |", "| --- | --- | --- | --- |"]
        for d in b["decisions"]:
            if d["status"] in ("KEEP", "PROTECT"):
                k = d["slot"]
                item = short(slots.get(k, ""), 90).replace("|", "/")
                out.append(f"| {k} | {d['status']} | {item} | {d['reason'].replace('|', '/')} |")
        if missing:
            out += ["", f"**Undecided ({len(missing)}):** " + ", ".join(missing)]
        with open(os.path.join(HERE, "batches", f"batch{n:02d}.md"), "w", encoding="utf-8", newline="\n") as fh:
            fh.write("\n".join(out) + "\n")

    all_dates = [(FIRST + dt.timedelta(days=i)).isoformat() for i in range((LAST - FIRST).days + 1)]
    by_date = {}
    for k in slots:
        by_date.setdefault(k[:10], []).append(k)
    done_dates = 0
    rows = []
    for d in all_dates:
        ks = by_date.get(d, [])
        dec = [k for k in ks if k in decided]
        adds = [k for k, (n, x) in decided.items() if k[:10] == d and x["status"] == "ADD"]
        chg = [k for k in dec if decided[k][1]["status"] in CHANGES | {"CUT"}] + adds
        prot = [k for k in dec if decided[k][1]["status"] == "PROTECT"]
        b = decided[dec[0]][0] if dec else ""
        full = len(dec) == len(ks) and ks
        done_dates += 1 if full else 0
        rows.append(f"| {d} | {b} | {len(dec)}/{len(ks)} | {len(chg)} | {len(prot)} | "
                    + ", ".join(k[11:] for k in chg) + " |")
    total = sum(1 for k in slots if k in decided)
    head = ["# Year revision coverage", "",
            "Evidence class: **INERT**. Generated by `coverage.py`. All changes are **PROPOSED**.", "",
            f"Dates fully decided: **{done_dates} / {len(all_dates)}**. Slots decided: **{total} / {len(slots)}**. "
            f"Batches written: {len(batches)} of 52.", ""]
    if errors:
        head += ["## Errors", ""] + [f"- {e}" for e in errors] + [""]
    head += ["| Date | Batch | Decided | Changes | Protected | Changed slots |", "| --- | --- | --- | --- | --- | --- |"]
    with open(os.path.join(HERE, "COVERAGE.md"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(head + rows) + "\n")
    print(f"dates {done_dates}/{len(all_dates)}  slots {total}/{len(slots)}  batches {len(batches)}  errors {len(errors)}")
    for e in errors[:40]:
        print("  " + e)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
