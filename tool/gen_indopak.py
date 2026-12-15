#!/usr/bin/env python3
"""Builds assets/quran/quran_indopak.json: the 6236 ayahs in IndoPak script.

Source: DigitalKhatt's IndoPak 15-line mushaf text (MIT,
github.com/DigitalKhatt/digitalkhatt-js, file
apps/site-angular/src/app/services/quran_text_indopak_15.ts), drawn with
the DigitalKhatt IndoPak font (SIL OFL 1.1, github.com/DigitalKhatt/indopakfont
release pre-universal-2026-11-28) in assets/fonts/.

The text is page/line based; this splits it at the ayah-end markers and
checks each surah's ayah count against assets/quran/quran.json. Al-Fatiha is
renumbered as Hafs (bismillah = ayah 1; the IndoPak ayahs 6 and 7 are ayah 7)
so every ayah lines up with the app's Uthmani text, translations and audio.

Usage: python3 tool/gen_indopak.py path/to/quran_text_indopak_15.ts
"""
import json
import re
import sys

DIGITS = '٠١٢٣٤٥٦٧٨٩'
# Ayah end: ۝ + number, or the "disputed end" form RLO + number + U+08E2,
# followed by any pause marks, which stay on the ayah's last word.
MARKER = re.compile(
    r'\s*(?:۝([٠-٩]+)|‮([٠-٩]+)࣢)([ؐ-ؚۖ-ۭ࣓-ࣿ]*)')


def main(src_path, out='assets/quran/quran_indopak.json'):
    src = open(src_path, encoding='utf-8').read()
    body = src[src.index('['):src.rindex(']') + 1]
    pages = [re.findall(r"'((?:[^'\\]|\\.)*)'", p)
             for p in re.findall(r"\[\s*('(?:[^\]])*?)\]", body, re.S)]
    surahs = []
    for page in pages:
        for line in page:
            if line.startswith('سُورَةُ'):
                surahs.append([])
            else:
                surahs[-1].append(line)
    meta = json.load(open('assets/quran/quran.json'))['surahs']
    assert len(surahs) == 114, len(surahs)
    flat = []
    for i, lines in enumerate(surahs):
        basmala = None
        if lines and lines[0].endswith('۝') and '۝' not in lines[0][:-1]:
            basmala = lines[0][:-1].strip()
            lines = lines[1:]
        text = ' '.join(lines)
        ayahs, nums, pos = [], [], 0
        for m in MARKER.finditer(text):
            ayahs.append(text[pos:m.start()].strip() + (m.group(3) or ''))
            nums.append(int(''.join(str(DIGITS.index(c))
                                    for c in (m.group(1) or m.group(2)))))
            pos = m.end()
        assert not text[pos:].strip(), (i + 1, text[pos:][:40])
        assert nums == list(range(1, len(nums) + 1)), (i + 1, nums[:5])
        if i == 0:
            ayahs = [basmala] + ayahs[:5] + [ayahs[5] + ' ' + ayahs[6]]
        assert len(ayahs) == meta[i]['numberOfAyahs'], (i + 1, len(ayahs))
        flat.extend(ayahs)
    assert len(flat) == 6236
    with open(out, 'w', encoding='utf-8') as f:
        json.dump(flat, f, ensure_ascii=False, separators=(',', ':'))
    print('wrote', out)


if __name__ == '__main__':
    main(sys.argv[1])
