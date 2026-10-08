"""Builds assets/india_places.json (states, districts, towns) for Gaadi Kab?.

Source: LGD (Local Government Directory, Govt of India) exports as packaged by
https://github.com/kalyangupta12/indian-cities-data (MIT), folder
data/generated/ (states.json, districts.json, subdistricts.json).
Snapshot used: LGD archives dated 23 Sep 2026 - 36 states/UTs, 784 districts.

Usage:
    python tools/build_india_places.py <path-to>/indian-cities-data/data/generated

Output format (compact, loaded once at app start):
{
  "source": "...", "asOf": "YYYY-MM-DD",
  "states":    ["Andaman and Nicobar Islands", ...],        # sorted
  "districts": [["Araria", <stateIndex>], ...],             # sorted by state, name
  "places":    [["Pupri", <districtIndex>], ...]            # towns: sub-district
}                                                            # HQs + district names
"""
import json
import os
import re
import sys


def tidy(name: str) -> str:
    name = name.strip()
    name = re.sub(r'\s+', ' ', name)
    name = re.sub(r'\bAnd\b', 'and', name)
    if name.startswith('The '):
        name = name[4:]
    return name


def clean_place(raw: str):
    """Returns zero or more usable town names from one sub-district name."""
    if 'H/O' in raw:
        return []
    out = []
    for part in raw.split('/'):
        p = part.strip().rstrip('*').strip()
        p = re.sub(r'\s*\(\d+\)$', '', p)      # "Bheemaram (20)" -> "Bheemaram"
        p = re.sub(r'-\d+$', '', p)             # "Adoni-2" -> "Adoni"
        p = re.sub(r'\s+', ' ', p).strip()
        if not re.search(r'[A-Za-z]{3,}', p):
            continue
        out.append(p)
    return out


def key(s: str) -> str:
    return re.sub(r'[^a-z0-9]', '', s.lower())


def main(src: str, dst: str):
    states_raw = json.load(open(os.path.join(src, 'states.json'), encoding='utf-8'))
    districts_raw = json.load(open(os.path.join(src, 'districts.json'), encoding='utf-8'))
    subs_raw = json.load(open(os.path.join(src, 'subdistricts.json'), encoding='utf-8'))
    meta = json.load(open(os.path.join(src, 'metadata.json'), encoding='utf-8'))

    states = sorted({tidy(s['name']) for s in states_raw}, key=str.lower)
    state_idx = {key(s): i for i, s in enumerate(states)}

    districts = []
    for d in districts_raw:
        districts.append((tidy(d['name']), state_idx[key(tidy(d['stateName']))], d['code']))
    districts.sort(key=lambda x: (x[1], x[0].lower()))
    district_idx = {code: i for i, (_, _, code) in enumerate(districts)}

    places = {}
    for i, (dname, _, _) in enumerate(districts):
        places[(key(dname), i)] = dname
    for s in subs_raw:
        di = district_idx[s['districtCode']]
        for name in clean_place(s['name']):
            places.setdefault((key(name), di), name)

    place_list = sorted(((n, di) for (_, di), n in places.items()),
                        key=lambda x: (key(x[0]), x[1]))

    out = {
        'source': 'Local Government Directory (LGD), Govt of India, via '
                  'github.com/kalyangupta12/indian-cities-data (MIT)',
        'asOf': meta['components']['districts']['archiveDate'],
        'states': states,
        'districts': [[n, si] for (n, si, _) in districts],
        'places': [[n, di] for (n, di) in place_list],
    }
    with open(dst, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    print(f'states={len(states)} districts={len(districts)} places={len(place_list)} -> {dst}')


if __name__ == '__main__':
    src_dir = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    main(src_dir, os.path.join(here, '..', 'assets', 'india_places.json'))
