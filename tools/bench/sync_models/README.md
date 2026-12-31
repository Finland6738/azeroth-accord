# Models of the new sync engine

Small Python models behind the figures marked MODEL in [SPEC-29](../../../docs/specs/SPEC-29-sync-engine.md). They are **not** addon code, prove nothing about it and never ship. The histories become a test of the real code in M27.3, the traffic is measured with the real code in M29.6.

| File | What it answers | Command |
|---|---|---|
| `validity_model.py` | do the rules of §8.3 lose data or bring deleted data back? | `python -X utf8 validity_model.py 4500`; with a rule switched off: `python -X utf8 validity_model.py 100 0 dropmark` (or `cut8`, `omit`, `memory`, `stale`) |
| `gossip_model.py` | how much traffic does the discovery of §9 make with 50 clients? | `python -X utf8 gossip_model.py 5 310 10 25 1 0.01 1.3333333 1` |
| `repair_time.py` | how long does a change take to reach everybody? | the same arguments as `gossip_model.py` |
| `copies_model.py` | how much of what absent members wrote does somebody online have, when only the opened pages are taken (ADR 0062)? | `python -I -X utf8 copies_model.py 60 20` (members, days; about a minute) |
| `unresolved_difference.py` | what does one client that never accepts one writer cost? | the same arguments |

The arguments of `gossip_model.py`: number of seeds, bytes of a changed line, longest wait before `WANT` and before `UNIT` (seconds), 1 = faster beacons after a change, share of deliveries lost, characters sent for each byte (4/3 = Base64), 1 = unsolved differences are remembered.
