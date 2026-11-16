#!/usr/bin/env python3
"""Safe CC0 Freesound search & download helper for THE UNCLE.

Reads API token strictly from .freesound_key (never prints or writes the token).
Filters strictly for Creative Commons 0 (CC0) sounds, caches raw previews in
../TheUncle_Assets/freesound_cache/ (outside the project export), and writes
provenance metadata to docs/freesound_cache_index.json.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parents[1]
KEY_FILE = ROOT / ".freesound_key"
CACHE_DIR = ROOT.parent / "TheUncle_Assets/freesound_cache"
INDEX_PATH = ROOT / "docs/freesound_cache_index.json"


def _token() -> str:
    if not KEY_FILE.exists():
        raise RuntimeError("Missing .freesound_key")
    return KEY_FILE.read_text(encoding="utf-8").strip()


def search_cc0(query: str, max_dur: float = 120.0, min_dur: float = 0.2, page_size: int = 8) -> list[dict]:
    tok = _token()
    flt = f'license:"Creative Commons 0" duration:[{min_dur} TO {max_dur}]'
    params = {
        "query": query,
        "filter": flt,
        "fields": "id,name,username,url,license,duration,previews,tags,description",
        "sort": "rating_desc",
        "page_size": page_size,
        "token": tok,
    }
    r = requests.get("https://freesound.org/apiv2/search/text/", params=params, timeout=20)
    r.raise_for_status()
    return r.json().get("results", [])


def download_cc0(sound_id: int) -> tuple[Path, dict]:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    index: dict = json.loads(INDEX_PATH.read_text(encoding="utf-8")) if INDEX_PATH.exists() else {}
    sid = str(sound_id)
    if sid in index:
        cached = Path(index[sid]["local_path"])
        if cached.exists() and cached.stat().st_size > 1000:
            return cached, index[sid]

    tok = _token()
    r = requests.get(
        f"https://freesound.org/apiv2/sounds/{sound_id}/",
        params={"fields": "id,name,username,url,license,duration,previews,tags", "token": tok},
        timeout=20,
    )
    r.raise_for_status()
    info = r.json()
    lic = str(info.get("license", ""))
    if "creativecommons.org/publicdomain/zero/1.0" not in lic:
        raise ValueError(f"Sound {sound_id} is not CC0: {lic}")

    previews = info.get("previews", {})
    dl_url = previews.get("preview-hq-ogg") or previews.get("preview-hq-mp3") or previews.get("preview-lq-ogg")
    if not dl_url:
        raise ValueError(f"No preview URL for sound {sound_id}")
    ext = ".ogg" if "ogg" in dl_url else ".mp3"
    out = CACHE_DIR / f"fs_{sound_id}{ext}"
    dl = requests.get(dl_url, timeout=30)
    dl.raise_for_status()
    out.write_bytes(dl.content)

    meta = {
        "id": int(sound_id),
        "name": info.get("name", ""),
        "author": info.get("username", ""),
        "url": info.get("url", f"https://freesound.org/people/{info.get('username','')}/sounds/{sound_id}/"),
        "license": "CC0 1.0",
        "license_url": lic,
        "duration": float(info.get("duration", 0.0)),
        "local_path": str(out),
    }
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8")) if INDEX_PATH.exists() else {}
    index[sid] = meta
    INDEX_PATH.write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return out, meta


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: freesound_cc0.py <query> | --id <sound_id>")
        sys.exit(1)
    if sys.argv[1] == "--id":
        p, m = download_cc0(int(sys.argv[2]))
        print("Downloaded:", p, m["author"], m["name"])
    else:
        q = " ".join(sys.argv[1:])
        for row in search_cc0(q):
            print(row["id"], f"{row['duration']:.1f}s", row["username"], "-", row["name"])
