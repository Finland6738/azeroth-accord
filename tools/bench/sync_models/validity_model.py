"""Property test of the validity rules of SPEC-29 §8.3. A model, not addon code.  validity_model.py HISTORIES [FIRST_SEED] [BUG]
A seal = signed list of its writer's revisions + the sessions it knows (complete, or up to a moment).
Faults: logout, crash, copied computer (same key), old backup put back, lost file (new key), long absence, lost transfers,
promotions and demotions. The judge uses what each computer really knew (never cut, never read by the rules).
BUG switches a rule off, to show that the judge sees it: cut8, dropmark, omit, memory, stale"""
import random, sys
ENDS=True
class Rev:
    def __init__(s,n,w,tag,t,i,kind,names,true,ends): s.n,s.w,s.tag,s.t,s.id,s.kind,s.names,s.true,s.ends=n,w,tag,t,i,kind,frozenset(names),frozenset(true),ends
    def __repr__(s): return f"r{s.n}[{s.id} by {s.w} s{s.tag} t{s.t}{' DEL' if s.kind=='D' else ''}]"
class Seal:
    def __init__(s,w,tag,t,full,part,ent): s.w,s.tag,s.t,s.full,s.part,s.ent=w,tag,t,frozenset(full),dict(part),frozenset(ent)
    def knows(s,tag,t): return tag in s.full or s.part.get(tag,-1)>=t or (tag==s.tag and t<=s.t)
W=None
class World:
    def __init__(s): s.rev=[]; s.off=set(); s.tag=0; s.key=0; s.hit={}
    def newtag(s): s.tag+=1; return s.tag
    def count(s,k): s.hit[k]=s.hit.get(k,0)+1
class PC:
    def __init__(s,person):
        s.person=person; W.key+=1; s.w=f"{person}#{W.key}"; s.seals={}; s.revs=set(); s.end={}; s.okseen=set(); s.ghost=set()
        s.tag=W.newtag(); s.full=set(); s.part={}; s.sealed=False; s.file=s.snap()
    def snap(s): return (s.w,{w:dict(x) for w,x in s.seals.items()},set(s.revs),dict(s.end),set(s.okseen),set(s.ghost),set(s.full)|({s.tag} if s.sealed else set()),dict(s.part))
    def boot(s,f):
        s.w=f[0]; s.seals={w:dict(x) for w,x in f[1].items()}; s.revs,s.okseen,s.ghost,s.full=map(set,(f[2],f[4],f[5],f[6])); s.end=dict(f[3]); s.part=dict(f[7]); s.tag=W.newtag(); s.sealed=False
    def logout(s): s.file=s.snap(); s.boot(s.file)
    def officer(s,w): return w.split('#')[0] in W.off
    def open(s,w):
        A=list(s.seals.get(w,{}).values()); return [x for x in A if not any(y is not x and y.t>x.t and y.knows(x.tag,x.t) for y in A)]
    def endorsed(s,n): return not s.officer(W.rev[n].w) and any(n in e and s.officer(o) for o,(t,e) in s.end.items())
    def listed(s,now,sealsonly=False):
        out=set()
        for w in s.seals:
            L=s.open(w)
            for x in L:
                for n in x.ent:
                    r=W.rev[n]
                    if not any(y.knows(r.tag,r.t) and n not in y.ent for y in L): out.add(n)
        if not sealsonly: out|={n for o,(t,e) in s.end.items() if s.officer(o) for n in e if not s.officer(W.rev[n].w)}
        return {n for n in out if W.rev[n].ends is None or W.rev[n].ends>now}
    def ok(s,n):
        r=W.rev[n]
        if r.id>=4: return True
        return s.officer(r.w) or s.endorsed(n) or (BUG=="memory" and n in s.okseen)
    def current(s,now):
        H=[W.rev[n] for n in s.listed(now) if n in s.revs and s.ok(n)]; by={}
        for r in H: by.setdefault(r.id,[]).append(r)
        return {i:[r for r in rs if not any(r.n in q.names for q in rs)] for i,rs in by.items()}
    def keep(s,now,extra=()):
        """the list this computer signs: its own revisions, but not those it replaced itself"""
        L=s.listed(now); own={n for n in s.listed(now,True) if W.rev[n].w==s.w}|set(extra); out=set()   # never from an endorsement
        held=[W.rev[n] for n in own if n in s.revs]
        others=set()
        for w in s.seals:
            if w!=s.w:
                for x in s.open(w): others|=x.ent
        others|={n for t,e in s.end.values() for n in e}
        for n in own:
            r=W.rev[n]
            if n in s.revs:
                if any(n in q.names for q in held): continue
                if BUG=="omit" and any(n in W.rev[m].names for m in L if m in s.revs): continue
                if r.kind=="D" and (r.id>=4 or BUG=="stale") and (BUG=="dropmark" or not (r.names&others)) and n not in extra: W.count("marks dropped"); continue
            out.add(n)
        return out
    def sign(s,now,ent):
        s.sealed=True
        s.seals.setdefault(s.w,{})[(now,s.tag)]=Seal(s.w,s.tag,now,s.full,s.part,ent); s.trim(s.w)
    def trim(s,w): s.seals[w]={(x.t,x.tag):x for x in s.open(w)}
    def write(s,now,i,kind,ends):
        heads=s.current(now).get(i,[]); names=set(); true=set()
        for r in heads: names|=r.names|{r.n}; true|=r.true|{r.n}
        L=s.listed(now); names={n for n in names if n in L or (i<4 and BUG!='stale')}                         # a name nobody lists is not needed; in officers' sets it stays (90 days)
        if len(names)>3: W.count("names over 3")
        if len(names)>8: W.count("names over 8")
        if BUG=="cut8": names=set(sorted(names)[-2:])
        if heads:
            e=[r.ends for r in heads]+([W.rev[n].ends for n in names])
            ends=None if None in e or (ends is None and kind!="D") else max(e+([ends] if ends and kind!="D" else []))
        r=Rev(len(W.rev),s.w,s.tag,now,i,kind,names,true,ends); W.rev.append(r); s.revs.add(r.n); s.ghost.add(r.n); s.judge()
        s.sign(now,s.keep(now,{r.n}))
    def judge(s):
        for n in s.revs:
            if s.officer(W.rev[n].w) or s.endorsed(n): s.okseen.add(n)
    def endorse(s,now):
        """an officer's list of good changes of people who are officers no more"""
        if not s.officer(s.w): return
        L=s.listed(now); cur={r.n for h in s.current(now).values() for r in h}
        want={n for n in L if n in s.revs and W.rev[n].id<4 and not s.officer(W.rev[n].w) and (n in s.okseen or s.endorsed(n)) and (n in cur or not s.ok(n))}
        want={n for n in want if not any(n in W.rev[q].names for q in want)}
        old=s.end.get(s.w,(-1,frozenset()))
        if want!=old[1]: s.end[s.w]=(max(now,old[0]+.001),frozenset(want)); W.count("endorsements")
    def join(s,now):
        """the writer meets a seal of its own key that its sessions do not know: crash, copy, backup"""
        L=s.open(s.w); new=[x for x in L if not(x.tag in s.full or x.tag==s.tag or s.part.get(x.tag,-1)>=x.t)]
        if not new: return
        if len(L)>1: W.count("joined")
        ent=s.keep(now)
        for x in new:
            s.full|=x.full
            for k,v in x.part.items(): s.part[k]=max(v,s.part.get(k,-1))
            s.part[x.tag]=max(x.t,s.part.get(x.tag,-1))
        for k in list(s.part):
            if k in s.full: del s.part[k]
        s.full.discard(s.tag); s.part.pop(s.tag,None)
        if len(L)>1: s.sign(now,ent)
    def takeend(s,o):
        for k,v in o.end.items():
            if v[0]>s.end.get(k,(-2,))[0]: s.end[k]=v
    def pull(s,o,now,lost):
        for w,x in o.seals.items():
            for k,y in x.items(): s.seals.setdefault(w,{}).setdefault(k,y)
            s.trim(w)
        s.takeend(o)
        L=s.listed(now)
        for n in list(o.revs):
            if n in L and n not in s.revs and random.random()>=lost: s.revs.add(n); s.ghost.add(n)
        s.ghost|={g for g in o.ghost if any(W.rev[g].n==n for n in s.revs)}
        s.judge()
def run(seed,steps=220):
    global W
    random.seed(seed); W=World(); P=[PC(f"p{k}") for k in range(5)]; W.off={"p0","p1","p2"}; now=0; away=set(); old={}; copies=0
    for _ in range(steps):
        now+=random.randint(1,4); a=random.choice(P); e=random.random()
        if e<.33:
            i=random.randrange(8)
            if i<4 and not a.officer(a.w): continue
            h=a.current(now).get(i,[]); kind="D" if h and all(r.kind!="D" for r in h) and random.random()<.3 else "V"
            a.write(now,i,kind,now+random.randint(30,150) if i%2 else None)
        elif e<.66:
            b=random.choice(P)
            if a is not b and a not in away and b not in away:
                a.pull(b,now,.2); b.pull(a,now,.2); a.join(now); now+=1; b.join(now); a.endorse(now); b.endorse(now)
        elif e<.80: a.logout()
        elif e<.85: a.boot(a.file); W.count("crash")
        elif e<.87: old.setdefault(id(a),a.file)
        elif e<.89 and id(a) in old: a.boot(old[id(a)]); W.count("backup put back")
        elif e<.905 and copies<2: c=PC(a.person); c.boot(a.file); c.file=a.file; P.append(c); copies+=1; W.count("copy")
        elif e<.915:
            c=PC(a.person); a.w,a.seals,a.revs,a.end,a.okseen,a.ghost,a.full,a.part,a.file=c.w,{},set(),{},set(),set(),set(),{},c.file; a.tag=c.tag; a.sealed=False; W.count("file lost")
        elif e<.95: away.symmetric_difference_update({a})
        elif e<.97:
            p=a.person
            if p in W.off and len(W.off)>1: W.off.discard(p); W.count("demoted")
            else: W.off.add(p)
    known=set().union(*(p.ghost for p in P)); held=set().union(*({n for n in p.listed(now) if n in p.revs} for p in P)); allrev=set().union(*(p.revs for p in P))
    for _ in range(10):
        for a in P:
            for b in P:
                if a is not b: a.pull(b,now,0)
            now+=0; a.endorse(now); a.join(now+_+1)
    for _ in range(6):
        now+=3
        for a in P: a.endorse(now)
        for a in P:
            for b in P: a.pull(b,now,0)
    V=[{i:sorted(r.n for r in rs) for i,rs in p.current(now).items()} for p in P]; bad=[]
    if any(v!=V[0] for v in V): bad.append("P1 clients disagree")
    shown={n for v in V[0].values() for n in v}; p=P[0]
    good=lambda q:(q.ends is None or q.ends>now) and p.ok(q.n)
    gone=[W.rev[n] for n in p.listed(now) if n not in allrev]     # listed, and nobody has the content: the known gap X1
    if gone: W.count("histories with a known gap")
    for n in shown:
        r=W.rev[n]
        if any(n in q.true for q in gone): W.count("older version shown beside a known gap"); continue
        for g in known:
            q=W.rev[g]
            if n in q.true and good(q) and g in allrev: bad.append(f"P2 {r} is back although {q} replaced it"); break
    for n in held:
        r=W.rev[n]
        if n in shown or r.kind=="D" or not good(r): continue   # a mark may go when nothing it names is left
        if any(n in q.true and good(q) for q in W.rev): continue
        bad.append(f"P3 {r} is lost")
    for k in {"concurrent shown"}: W.hit[k]=sum(len(v)>1 for v in V[0].values())
    W.hit["most names"]=max((len(r.names) for r in W.rev),default=0); W.hit["most sessions"]=max((len(x.full)+len(x.part) for p in P for d in p.seals.values() for x in d.values()),default=0)
    return bad,W.hit
if __name__=="__main__":
    N=int(sys.argv[1]); first=int(sys.argv[2]) if len(sys.argv)>2 else 0; BUG=sys.argv[3] if len(sys.argv)>3 else ""
    B={}; H={}
    for s in range(first,first+N):
        b,h=run(s)
        for k,v in h.items(): H[k]=max(H.get(k,0),v) if k.startswith("most") else H.get(k,0)+v
        for x in b: B.setdefault(x[:2],[]).append((s,x))
    print(f"{N} histories from {first}, rule off: {BUG or 'none'}\n  reached:",H)
    for k,v in sorted(B.items()): print("  ",k,"in",len({s for s,_ in v}),"histories, e.g.",v[:2])
    if not B: print("   no violation")
