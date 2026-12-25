# Licence of the timetable data

The files in this folder and in `assets/packs` are made by `tools/build_packs.py` from the open
timetables below, as collected at https://github.com/reclaimchennai/India_GTFS.

**Packs made from ODbL sources** are made available under the Open Database License 1.0:
https://opendatacommons.org/licenses/odbl/1-0/ . You may copy, share and change them, also for business, if you
credit the sources, keep the same licence for changed versions of the data, and keep them open.

**Packs made from MIT-0 sources** may be used for anything, with no conditions.

The timings are planned, may be out of date, and come without any warranty.

| Packs | Credit | Licence |
| --- | --- | --- |
| hubballi-bus | croyla/hdbrts-gtfs (BLRTransit) | [MIT-0](https://opensource.org/license/mit-0) |
| mumbai-bus | croyla/mumbai-gtfs (BLRTransit): BEST, TMT, KDMT and VVMT | [MIT-0](https://opensource.org/license/mit-0) |
| pune-bus | croyla/pmpml-gtfs (BLRTransit) | [MIT-0](https://opensource.org/license/mit-0) |
| rajkot-bus | croyla/rrl-gtfs (BLRTransit) | [MIT-0](https://opensource.org/license/mit-0) |
| bengaluru-bus | BMTC timings collected by Vonter (bmtc-gtfs) | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |
| agra-metro, ahmedabad-metro, bengaluru-metro, bhopal-metro, chennai-metro, delhi-metro, hyderabad-metro, indore-metro, jaipur-metro, kanpur-metro, kochi-metro, kolkata-metro, lucknow-metro, meerut-metro, mumbai-metro, nagpur-metro, patna-metro, pune-metro | India Metro (metro.reclaim.city), from the operators' timetables; stations © OpenStreetMap contributors | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |
| mumbai-local | TracksideTransport, Mumbai Suburban Rail GTFS, from the railways' public time tables; stations © OpenStreetMap contributors | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |
| chennai-local | reclaimchennai/ChennaiGTFS, Chennai One suburban feed; stations from CUMTA (GODL-India) | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |

What was changed: the GTFS files were turned into one compact file per service, times were rounded to
minutes, and shapes and unused details were left out. Hindi and Urdu stop names are the sources' own.
