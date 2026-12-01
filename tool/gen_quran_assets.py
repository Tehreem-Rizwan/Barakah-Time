"""Builds the bundled (offline) Quran text in assets/quran/.

Input: a folder with the alquran.cloud responses
  surahs.json        <- https://api.alquran.cloud/v1/surah
  uthmani.json       <- https://api.alquran.cloud/v1/quran/quran-uthmani
  <edition>.json     <- https://api.alquran.cloud/v1/quran/<edition>
                        for en.sahih ur.jalandhry tr.vakfi fa.fooladvand ar.muyassar

Usage: python3 -I tool/gen_quran_assets.py <input folder>

Output (compact JSON, read by QuranBundle):
  assets/quran/quran.json  {"surahs": [...114 surah headers...],
                            "ayahs": [[text, juz, manzil, page, ruku, hizbQuarter], ...6236]}
  assets/quran/<edition>.json  [translation text, ...6236]
"""

import json
import os
import sys

EDITIONS = ["en.sahih", "ur.jalandhry", "tr.vakfi", "fa.fooladvand", "ar.muyassar"]
TOTAL = 6236


def load(folder, name):
    with open(os.path.join(folder, name), encoding="utf-8") as f:
        data = json.load(f)
    assert data["code"] == 200, name
    return data["data"]


def ayahs_of(data):
    out = []
    for s in data["surahs"]:
        out.extend(s["ayahs"])
    assert len(out) == TOTAL, len(out)
    for i, a in enumerate(out):
        assert a["number"] == i + 1, (i, a["number"])
    return out


def clean(text):
    # The API puts a byte-order mark before Al-Fatiha 1:1; it's invisible
    # but breaks text comparison and search.
    return text.replace("\ufeff", "").strip()


def dump(path, value):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(value, f, ensure_ascii=False, separators=(",", ":"))
    print(path, os.path.getsize(path))


def main(folder):
    out_dir = os.path.join(os.path.dirname(__file__), "..", "assets", "quran")
    os.makedirs(out_dir, exist_ok=True)

    keys = ["number", "name", "englishName", "englishNameTranslation",
            "numberOfAyahs", "revelationType"]
    surahs = [{k: s[k] for k in keys} for s in load(folder, "surahs.json")]
    assert len(surahs) == 114
    assert sum(s["numberOfAyahs"] for s in surahs) == TOTAL

    arabic = ayahs_of(load(folder, "uthmani.json"))
    dump(os.path.join(out_dir, "quran.json"), {
        "surahs": surahs,
        "ayahs": [[clean(a["text"]), a["juz"], a["manzil"], a["page"], a["ruku"],
                   a["hizbQuarter"]] for a in arabic],
    })
    for edition in EDITIONS:
        texts = [clean(a["text"]) for a in ayahs_of(load(folder, edition + ".json"))]
        assert all(t.strip() for t in texts), edition
        dump(os.path.join(out_dir, edition + ".json"), texts)


if __name__ == "__main__":
    main(sys.argv[1])
