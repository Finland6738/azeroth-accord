"""Who can show an old content of somebody who is offline, with ONE officer online (SPEC-29 §9.3.1, Q459). A model, not addon code.

A guild of 60 for 30 days, in steps of ten minutes. Who writes a content is online; everybody online takes it at once. Who opens a page takes
what is missing of its sets, if somebody online has it. The officers besides:
  all     every officer's client takes everything, when somebody online has it
  shared  each writer's contents are kept by 3 officers, the highest values of a hash of writer and officer (rendezvous hashing); the
          officers counted are all those of the roster, so that the choice does not change at every login
  none    the officers do nothing more than the others
Counted at every step with exactly one officer online, from the 15th day on: of the newest contents of the writers who are offline, how many
are on some computer that is online; and how many on that officer's alone.

python -I -X utf8 tools/bench/sync_models/copies_model.py [members] [days]"""
import hashlib, random, sys

MEMBERS = int(sys.argv[1]) if len(sys.argv) > 1 else 60
DAYS = int(sys.argv[2]) if len(sys.argv) > 2 else 30
STEP, DAY, COPIES, PAGES = 10, 144, 3, 10   # minutes; steps in a day; officers for each writer; the pages, one set each


def keepers(writer, officers):
    return set(sorted(officers, key=lambda o: hashlib.sha256(f"{writer}:{o}".encode()).digest(), reverse=True)[:COPIES])


def run(rule, officers, seed, opens):
    R = random.Random(seed)
    people = range(MEMBERS)
    comes = [R.uniform(.25, .95) if i >= officers else R.uniform(.5, .95) for i in people]   # how likely each day
    hour = [R.gauss(20.5, 2.5) % 24 for _ in people]
    keep = {w: keepers(w, range(officers)) for w in people}
    until, version, has = [0] * MEMBERS, {}, [dict() for _ in people]   # has[i][(writer, page)] = version
    opened = [set() for _ in people]
    seen = alone = total = moments = 0
    for t in range(DAYS * DAY):
        if t % DAY == 0:
            start = {}
            for i in people:
                if R.random() < comes[i]:
                    start.setdefault(t + int((hour[i] + R.gauss(0, 1)) % 24 * 6), []).append(i)
        for i in start.get(t, []):
            if until[i] <= t:
                until[i], opened[i] = t + R.randint(3, 24), set(R.sample(range(PAGES), min(PAGES, opens)))
        on = [i for i in people if until[i] > t]
        for i in on:                                   # about three changes in a session of two hours
            for page in range(PAGES):
                if R.random() < (.25 if (i, page) not in version else .025):
                    version[i, page] = version.get((i, page), 0) + 1
                    for j in on: has[j][i, page] = version[i, page]
        for i in on:
            for key, v in version.items():
                if has[i].get(key) == v: continue
                wants = key[1] in opened[i] or i < officers and (rule == "all" or rule == "shared" and i in keep[key[0]])
                if wants and any(has[j].get(key) == v for j in on): has[i][key] = v
        here = [i for i in on if i < officers]
        if t >= DAYS * DAY // 2 and len(here) == 1:
            moments += 1
            for key, v in version.items():
                if key[0] not in on:
                    total += 1
                    alone += has[here[0]].get(key) == v
                    seen += any(has[j].get(key) == v for j in on)
    return 100 * seen / max(1, total), 100 * alone / max(1, total), moments


print(f"{MEMBERS} members, {DAYS} days, {COPIES} officers for each writer")
print("officers  pages opened  rule    seed 1        seed 2        seed 3        (% on somebody online / % on the officer alone; moments)")
for officers in (5, 10):
    for opens in (1, 3):
        for rule in ("none", "shared", "all"):
            cells = [run(rule, officers, seed, opens) for seed in (1, 2, 3)]
            print(f"{officers:8}  {opens:12}  {rule:6}  " + "  ".join(f"{a:5.1f} / {b:5.1f}" for a, b, _ in cells) + "   " + "/".join(str(m) for _, _, m in cells))
