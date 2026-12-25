"""Turns openly licensed GTFS timetables into the small packs GaadiTime reads.

    git clone --depth 1 https://github.com/reclaimchennai/India_GTFS
    python tools/build_packs.py path/to/India_GTFS

Writes data/packs/<id>.json.gz and data/manifest.json, and copies them to
assets/packs, so every timetable works without internet.

Only feeds with a stated open licence are listed in FEEDS. Do not add a feed whose
licence is "none stated": those timings may not be reused.

Pack format (version 1), all times in minutes after midnight:
  stops     [name, Hindi or "", Urdu or "", lat*100000, lon*100000]
  routes    [short name, long name, colour, agency number, 1 if the fares below apply to it]
  services  [weekday mask Monday=1..Sunday=64, first date, last date, [extra dates], [dates off]]
  patterns  [route number, headsign, [stop numbers], [[minutes from start], ...],
             [[service, profile, [start minutes, each as the gap from the one before]], ...],
             [[service, profile, first minute, last minute, seconds between], ...]]
  fares     {"prices": [...], "matrix": "..."}  one letter per pair of stops, "." = unknown
"""
import collections
import csv
import datetime
import gzip
import io
import json
import os
import shutil
import sys
import zipfile

ODBL = ('ODbL 1.0', 'https://opendatacommons.org/licenses/odbl/1-0/')
MIT0 = ('MIT-0', 'https://opensource.org/license/mit-0')
METRO = 'India Metro (metro.reclaim.city), from the operators\' timetables; stations © OpenStreetMap contributors'

# city id: (English, Hindi, Urdu, state, lat, lon)
CITIES = {
    'agra': ('Agra', 'आगरा', 'آگرہ', 'Uttar Pradesh', 27.18, 78.01),
    'ahmedabad': ('Ahmedabad', 'अहमदाबाद', 'احمد آباد', 'Gujarat', 23.03, 72.58),
    'bengaluru': ('Bengaluru', 'बेंगलुरु', 'بنگلورو', 'Karnataka', 12.97, 77.59),
    'bhopal': ('Bhopal', 'भोपाल', 'بھوپال', 'Madhya Pradesh', 23.26, 77.41),
    'chennai': ('Chennai', 'चेन्नई', 'چنئی', 'Tamil Nadu', 13.08, 80.27),
    'delhi': ('Delhi NCR', 'दिल्ली एनसीआर', 'دہلی این سی آر', 'Delhi', 28.63, 77.22),
    'hubballi': ('Hubballi-Dharwad', 'हुबली-धारवाड़', 'ہبلی دھارواڑ', 'Karnataka', 15.41, 75.07),
    'hyderabad': ('Hyderabad', 'हैदराबाद', 'حیدرآباد', 'Telangana', 17.41, 78.47),
    'indore': ('Indore', 'इंदौर', 'اندور', 'Madhya Pradesh', 22.72, 75.86),
    'jaipur': ('Jaipur', 'जयपुर', 'جے پور', 'Rajasthan', 26.92, 75.79),
    'kanpur': ('Kanpur', 'कानपुर', 'کانپور', 'Uttar Pradesh', 26.45, 80.33),
    'kochi': ('Kochi', 'कोच्चि', 'کوچی', 'Kerala', 9.98, 76.29),
    'kolkata': ('Kolkata', 'कोलकाता', 'کولکاتا', 'West Bengal', 22.57, 88.36),
    'lucknow': ('Lucknow', 'लखनऊ', 'لکھنؤ', 'Uttar Pradesh', 26.85, 80.95),
    'meerut': ('Meerut', 'मेरठ', 'میرٹھ', 'Uttar Pradesh', 28.98, 77.71),
    'mumbai': ('Mumbai', 'मुंबई', 'ممبئی', 'Maharashtra', 19.08, 72.88),
    'nagpur': ('Nagpur', 'नागपुर', 'ناگپور', 'Maharashtra', 21.15, 79.09),
    'patna': ('Patna', 'पटना', 'پٹنہ', 'Bihar', 25.61, 85.14),
    'pune': ('Pune', 'पुणे', 'پونے', 'Maharashtra', 18.52, 73.86),
    'rajkot': ('Rajkot', 'राजकोट', 'راجکوٹ', 'Gujarat', 22.30, 70.80),
}

# id, city, kind, path in India_GTFS, licence, credit, minutes of difference allowed when trips share a profile
FEEDS = [
    ('agra-metro', 'agra', 'metro', 'uttar-pradesh/agra/metro', ODBL, METRO, 0),
    ('ahmedabad-metro', 'ahmedabad', 'metro', 'gujarat/ahmedabad/metro', ODBL, METRO, 0),
    ('bengaluru-metro', 'bengaluru', 'metro', 'karnataka/bengaluru/metro', ODBL, METRO, 0),
    ('bhopal-metro', 'bhopal', 'metro', 'madhya-pradesh/bhopal/metro', ODBL, METRO, 0),
    ('chennai-metro', 'chennai', 'metro', 'tamil-nadu/chennai/metro-india-metro', ODBL, METRO, 0),
    ('chennai-local', 'chennai', 'train', 'tamil-nadu/chennai/suburban-rail-mrts', ODBL,
     'reclaimchennai/ChennaiGTFS, Chennai One suburban feed; stations from CUMTA (GODL-India)', 0),
    ('delhi-metro', 'delhi', 'metro', 'delhi/metro-india-metro', ODBL, METRO, 0),
    ('hyderabad-metro', 'hyderabad', 'metro', 'telangana/hyderabad/metro', ODBL, METRO, 0),
    ('indore-metro', 'indore', 'metro', 'madhya-pradesh/indore/metro', ODBL, METRO, 0),
    ('jaipur-metro', 'jaipur', 'metro', 'rajasthan/jaipur/metro', ODBL, METRO, 0),
    ('kanpur-metro', 'kanpur', 'metro', 'uttar-pradesh/kanpur/metro', ODBL, METRO, 0),
    ('kochi-metro', 'kochi', 'metro', 'kerala/kochi/metro', ODBL, METRO, 0),
    ('kolkata-metro', 'kolkata', 'metro', 'west-bengal/kolkata/metro-india-metro', ODBL, METRO, 0),
    ('lucknow-metro', 'lucknow', 'metro', 'uttar-pradesh/lucknow/metro', ODBL, METRO, 0),
    ('meerut-metro', 'meerut', 'metro', 'uttar-pradesh/meerut/metro', ODBL, METRO, 0),
    ('mumbai-local', 'mumbai', 'train', 'maharashtra/mumbai/suburban-rail', ODBL,
     'TracksideTransport, Mumbai Suburban Rail GTFS, from the railways\' public time tables; stations © OpenStreetMap contributors', 0),
    ('mumbai-metro', 'mumbai', 'metro', 'maharashtra/mumbai/metro', ODBL, METRO, 0),
    ('nagpur-metro', 'nagpur', 'metro', 'maharashtra/nagpur/metro', ODBL, METRO, 0),
    ('patna-metro', 'patna', 'metro', 'bihar/patna/metro', ODBL, METRO, 0),
    ('pune-metro', 'pune', 'metro', 'maharashtra/pune/metro', ODBL, METRO, 0),
    ('bengaluru-bus', 'bengaluru', 'bus', 'karnataka/bengaluru/bus', ODBL, 'BMTC timings collected by Vonter (bmtc-gtfs)', 3),
    ('hubballi-bus', 'hubballi', 'bus', 'karnataka/hubballi-dharwad/bus', MIT0, 'croyla/hdbrts-gtfs (BLRTransit)', 2),
    ('mumbai-bus', 'mumbai', 'bus', 'maharashtra/mumbai/bus', MIT0, 'croyla/mumbai-gtfs (BLRTransit): BEST, TMT, KDMT and VVMT', 3),
    ('pune-bus', 'pune', 'bus', 'maharashtra/pune/bus', MIT0, 'croyla/pmpml-gtfs (BLRTransit)', 3),
    ('rajkot-bus', 'rajkot', 'bus', 'gujarat/rajkot/bus', MIT0, 'croyla/rrl-gtfs (BLRTransit)', 2),
]
KIND = {
    'metro': ('Metro', 'मेट्रो', 'میٹرو'),
    'train': ('Local trains', 'लोकल ट्रेन', 'لوکل ٹرینیں'),
    'bus': ('City buses', 'सिटी बस', 'سٹی بسیں'),
}
FARE_LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def minutes(text):
    h, m, s = text.split(':')
    return (int(h) * 3600 + int(m) * 60 + int(s)) / 60


def table(z, name):
    if name not in z.namelist():
        return iter(())
    return csv.DictReader(io.TextIOWrapper(z.open(name), 'utf-8-sig'))


def clean(text):
    return ' '.join((text or '').split())


def build(z, feed):
    pid, city, kind, path, licence, credit, slack = feed
    names = collections.defaultdict(dict)
    for r in table(z, 'translations.txt'):
        if r['table_name'] == 'stops' and r['field_name'] == 'stop_name' and r['language'] in ('hi', 'ur'):
            names[r['record_id']][r['language']] = clean(r['translation'])

    # Platforms are folded into their station.
    raw = {r['stop_id']: r for r in table(z, 'stops.txt')}

    def station(sid):
        parent = raw[sid].get('parent_station') or ''
        return parent if parent in raw else sid

    agencies = {}
    for r in table(z, 'agency.txt'):
        agencies[r.get('agency_id') or ''] = (len(agencies), clean(r['agency_name']))
    routes, route_no = [], {}
    # AC locals cost more than the ordinary fares kept in the pack.
    dearer = {r['route_id'] for r in table(z, 'route_networks.txt') if r['network_id'].endswith('_ac')}
    for r in table(z, 'routes.txt'):
        route_no[r['route_id']] = len(routes)
        routes.append([clean(r.get('route_short_name')), clean(r.get('route_long_name')), (r.get('route_color') or '').upper(),
                       agencies.get(r.get('agency_id') or '', (0, ''))[0], 0 if r['route_id'] in dearer else 1])
    services, service_no = [], {}
    dates = collections.defaultdict(lambda: ([], []))
    for r in table(z, 'calendar_dates.txt'):
        dates[r['service_id']][0 if r['exception_type'] == '1' else 1].append(int(r['date']))
    days = ('monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday')
    for r in table(z, 'calendar.txt'):
        mask = sum(1 << i for i, d in enumerate(days) if r[d] == '1')
        on, off = dates.pop(r['service_id'], ([], []))
        service_no[r['service_id']] = len(services)
        services.append([mask, int(r['start_date']), int(r['end_date']), sorted(on), sorted(off)])
    for sid, (on, off) in dates.items():
        service_no[sid] = len(services)
        services.append([0, min(on or off), max(on or off), sorted(on), sorted(off)])

    trips = {r['trip_id']: (r['route_id'], r['service_id'], clean(r.get('trip_headsign'))) for r in table(z, 'trips.txt')}
    freq = collections.defaultdict(list)
    for r in table(z, 'frequencies.txt'):
        freq[r['trip_id']].append((minutes(r['start_time']), minutes(r['end_time']), int(r['headway_secs'])))

    used, stops, stop_no = collections.OrderedDict(), [], {}

    def stop(sid):
        sid = station(sid)
        if sid not in stop_no:
            r = raw[sid]
            stop_no[sid] = len(stops)
            t = names.get(sid, {})
            stops.append([clean(r['stop_name']), t.get('hi', ''), t.get('ur', ''),
                          round(float(r['stop_lat']) * 1e5), round(float(r['stop_lon']) * 1e5)])
        return stop_no[sid]

    patterns = collections.OrderedDict()

    def add(trip_id, rows):
        rows.sort()
        route, service, head = trips[trip_id]
        seq, times = [], []
        for _, sid, arrive, leave in rows:
            n = stop(sid)
            if seq and seq[-1] == n:
                continue
            seq.append(n)
            times.append(leave if len(seq) < len(rows) else arrive)
        if len(seq) < 2 or service not in service_no:
            return
        start = round(times[0])
        profile = tuple(max(0, round(t - times[0])) for t in times)
        p = patterns.setdefault((route_no[route], head, tuple(seq)), ([], collections.defaultdict(set), []))
        for i, known in enumerate(p[0]):
            if known == profile or (slack and all(abs(a - b) <= slack for a, b in zip(known, profile))):
                break
        else:
            i = len(p[0])
            p[0].append(profile)
        if trip_id in freq:
            for a, b, gap in freq[trip_id]:
                p[2].append([service_no[service], i, round(a), round(b), gap])
        else:
            p[1][(service_no[service], i)].add(start)

    def rows_by_trip():
        """Most files list each trip in one block; smaller ones may not, so those are gathered first."""
        gather = z.getinfo('stop_times.txt').file_size < 60e6
        kept, current, rows = collections.OrderedDict(), None, []
        for r in table(z, 'stop_times.txt'):
            tid, t = r['trip_id'], r['departure_time'] or r['arrival_time']
            if gather:
                rows = kept.setdefault(tid, [])
            elif tid != current:
                if rows:
                    yield current, rows
                current, rows = tid, []
            if t:
                rows.append((int(r['stop_sequence']), r['stop_id'], minutes(r['arrival_time'] or t), minutes(t)))
        if gather:
            yield from kept.items()
        elif rows:
            yield current, rows

    done = set()
    for tid, rows in rows_by_trip():
        assert tid not in done, 'stop_times must be grouped by trip'
        done.add(tid)
        if tid in trips and rows:
            add(tid, rows)

    out = []
    count = 0
    for (route, head, seq), (profiles, runs, every) in patterns.items():
        packed = []
        for (service, i), starts in sorted(runs.items()):
            s = sorted(starts)
            count += len(s)
            packed.append([service, i, [s[0]] + [b - a for a, b in zip(s, s[1:])]])
        out.append([route, head, list(seq), [list(p) for p in profiles], packed, sorted(every)])
        count += sum(max(1, int((b - a) * 60 // g)) for _, _, a, b, g in every)

    pack = {
        'v': 1, 'id': pid, 'city': city, 'kind': kind, 'credit': credit, 'licence': licence[0], 'licenceUrl': licence[1],
        'from': min(s[1] for s in services), 'to': max(s[2] for s in services),
        'agencies': [n for _, n in sorted(agencies.values())], 'services': services, 'routes': routes,
        'stops': stops, 'patterns': out,
    }
    fares = fare_table(z, stop_no, len(stops))
    if fares:
        pack['fares'] = fares
    return pack, count


def fare_table(z, stop_no, n):
    """One adult single fare for every pair of stops, when the feed has them."""
    if n > 400:
        return None
    found = {}
    if 'fare_rules.txt' in z.namelist() and 'fare_attributes.txt' in z.namelist():
        price = {r['fare_id']: float(r['price']) for r in table(z, 'fare_attributes.txt')}
        zones = collections.defaultdict(set)
        for r in table(z, 'stops.txt'):
            sid = r['parent_station'] if r.get('parent_station') in stop_no else r['stop_id']
            if sid in stop_no:
                zones[r.get('zone_id') or r['stop_id']].add(stop_no[sid])
        for r in table(z, 'fare_rules.txt'):
            for a in zones.get(r['origin_id'], ()):
                for b in zones.get(r['destination_id'], ()):
                    p = price[r['fare_id']]
                    found[a, b] = min(p, found.get((a, b), p))
    elif 'fare_leg_rules.txt' in z.namelist():
        price = {}
        for r in table(z, 'fare_products.txt'):
            if 'second' in r['fare_product_id'] and r['fare_product_id'].startswith('sj_'):
                price[r['fare_product_id']] = float(r['amount'])
        area = collections.defaultdict(set)
        for r in table(z, 'stop_areas.txt'):
            if r['stop_id'] in stop_no:
                area[r['area_id']].add(stop_no[r['stop_id']])
        for r in table(z, 'fare_leg_rules.txt'):
            if r['fare_product_id'] in price and not r['network_id'].endswith('_ac'):
                for a in area[r['from_area_id']]:
                    for b in area[r['to_area_id']]:
                        p = price[r['fare_product_id']]
                        found[a, b] = min(p, found.get((a, b), p))
    prices = sorted(set(found.values()))
    if not prices or len(prices) > len(FARE_LETTERS):
        return None
    letter = {p: FARE_LETTERS[i] for i, p in enumerate(prices)}
    matrix = ''.join(letter[found[a, b]] if (a, b) in found else '.' for a in range(n) for b in range(n))
    return {'prices': [int(p) if p == int(p) else p for p in prices], 'matrix': matrix}


def main(source):
    packs_dir, assets = os.path.join(HERE, 'data', 'packs'), os.path.join(HERE, 'assets', 'packs')
    for d in (packs_dir, assets):
        shutil.rmtree(d, ignore_errors=True)
        os.makedirs(d)
    today = int(datetime.date.today().strftime('%Y%m%d'))
    entries = []
    for feed in FEEDS:
        with zipfile.ZipFile(os.path.join(source, feed[3] + '.zip')) as z:
            pack, trips = build(z, feed)
        if pack['to'] < today:
            print(feed[0], 'is out of date, left out')
            continue
        body = json.dumps(pack, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
        zipped = gzip.compress(body, 9, mtime=0)
        with open(os.path.join(packs_dir, feed[0] + '.json.gz'), 'wb') as f:
            f.write(zipped)
        shutil.copy(os.path.join(packs_dir, feed[0] + '.json.gz'), assets)
        entries.append({
            'id': feed[0], 'city': feed[1], 'kind': feed[2], 'bytes': len(zipped), 'version': today,
            'stops': len(pack['stops']), 'routes': len(pack['routes']), 'trips': trips, 'from': pack['from'], 'to': pack['to'],
            'licence': feed[4][0], 'licenceUrl': feed[4][1], 'credit': feed[5],
        })
        print(f"{feed[0]:18} {len(body) / 1e6:6.2f} MB -> {len(zipped) / 1e6:5.2f} MB  stops {len(pack['stops'])}  patterns {len(pack['patterns'])}  "
              f"profiles {sum(len(p[3]) for p in pack['patterns'])}  trips {trips}  fares {'fares' in pack}  to {pack['to']}", flush=True)
    manifest = {
        'v': 1, 'made': today,
        'cities': [{'id': k, 'en': c[0], 'hi': c[1], 'ur': c[2], 'state': c[3], 'lat': c[4], 'lon': c[5]} for k, c in CITIES.items()],
        'packs': entries,
    }
    text = json.dumps(manifest, ensure_ascii=False, indent=1)
    for path in (os.path.join(HERE, 'data', 'manifest.json'), os.path.join(assets, 'manifest.json')):
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text + '\n')


if __name__ == '__main__':
    main(sys.argv[1])
