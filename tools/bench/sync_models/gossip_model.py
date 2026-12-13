"""Traffic model of the discovery of SPEC-29 §9 (beacon, lines, want, unit). A model, not addon code.
Same scenario as Tests/test_sync_sim.lua (50 clients, 45 min of churn, mass login, 25 min at rest), without lockdowns."""
import heapq, math, random, sys, statistics as st
PK=255; HDR=12; B64=4/3
TEXT=float(sys.argv[7]) if len(sys.argv)>7 else 4/3
def packets(raw):
    txt=math.ceil((raw+6)*TEXT); per=PK-HDR
    k=max(1,math.ceil(txt/per)); return k, txt+k*HDR
BUCKETS=40; LINE=14; UNIT=int(sys.argv[2]) if len(sys.argv)>2 else 260
WJ,UJ=float(sys.argv[3]) if len(sys.argv)>3 else 6, float(sys.argv[4]) if len(sys.argv)>4 else 8
MEMO=len(sys.argv)>8 and sys.argv[8]=='1'; RESET=len(sys.argv)>5 and sys.argv[5]=='1'; LOSS=float(sys.argv[6]) if len(sys.argv)>6 else .01
IMIN,IMAX,K=60,1200,2
class C:
    def __init__(s,i):
        s.i=i; s.on=False; s.v={}; s.tok=10; s.tt=0; s.free=0; s.I=IMIN; s.heard=0; s.gen=0; s.pend={}; s.bytes=0; s.msgs=0; s.up=0; s.upt=0; s.epoch=0; s.lastb=-99; s.need={}; s.memo={}; s.wait={}; s.never=set()
class Sim:
    def __init__(s,n,seed,loss=.01,lat=(.05,.5)):
        s.R=random.Random(seed); s.n=n; s.t=0; s.q=[]; s.c=[C(i) for i in range(n)]; s.k=0; s.loss,s.lat=loss,lat; s.types={}; s.dup=0; s.units=0
    def at(s,d,f,*a): s.k+=1; heapq.heappush(s.q,(s.t+d,s.k,f,a))
    def run(s,until):
        while s.q and s.q[0][0]<=until: s.t,_,f,a=heapq.heappop(s.q); f(*a)
        s.t=until
    def online(s): return sum(c.on for c in s.c)
    def send(s,c,typ,raw,body):
        k,b=packets(raw)
        c.tok=min(10,c.tok+(s.t-c.tt)); c.tt=s.t
        d=0
        if c.tok>=k: c.tok-=k
        else: d=k-c.tok; c.tok=0; c.tt=s.t+d
        c.free=max(c.free,s.t+d); d=c.free-s.t
        c.bytes+=b; c.msgs+=k; x=s.types.setdefault(typ,[0,0]); x[0]+=1; x[1]+=b
        for o in s.c:
            if o is not c and o.on and s.R.random()<(1-s.loss)**k: s.at(d+s.R.uniform(*s.lat),s.recv,o,o.epoch,c.i,typ,body)
    def jit(s,c,W):                      # exponential timers: few answer early, the others hear them and stay silent
        n=max(2,s.online()); lam=math.log(n)+1; u=s.R.random(); return .2+W/lam*math.log(1+u*(math.exp(lam)-1))
    def dig(s,c):
        d={}
        for w,v in c.v.items(): d.setdefault(w%BUCKETS,[]).append((w,v))
        return {b:tuple(sorted(x)) for b,x in d.items()}
    def beacon(s,c,now=False):
        c.lastb=s.t; s.send(c,"BEACON",BUCKETS*4+6,s.dig(c))
    def trickle(s,c,e,g):
        if not c.on or c.epoch!=e or c.gen!=g: return
        c.heard=0; s.at(s.R.uniform(c.I/2,c.I),s.fire,c,e,g); s.at(c.I,s.nexti,c,e,g)
    def nexti(s,c,e,g):
        if not c.on or c.epoch!=e or c.gen!=g: return
        c.I=min(IMAX,c.I*2); s.trickle(c,e,g)
    def fire(s,c,e,g):
        if c.on and c.epoch==e and c.gen==g and c.heard<K: s.beacon(c)
    def reset(s,c):
        if c.I>IMIN*2: c.I=IMIN; c.gen+=1; s.trickle(c,c.epoch,c.gen)
    def login(s,c):
        c.on=True; c.epoch+=1; c.pend={}; c.need={}; c.up=s.t; c.I=IMIN; c.gen+=1; e,g=c.epoch,c.gen
        s.at(s.R.uniform(10,30),s.first,c,e,g)
    def first(s,c,e,g):
        if c.on and c.epoch==e: s.beacon(c); s.trickle(c,e,g)
    def logout(s,c): c.on=False; c.upt+=s.t-c.up
    def write(s,c):
        c.v[c.i]=c.v.get(c.i,0)+1; e=c.epoch; s.at(5,s.flush,c,e)
    def flush(s,c,e):
        if c.on and c.epoch==e: s.unit(c,c.i)
    def unit(s,c,w): s.units+=1; s.send(c,"UNIT",UNIT,(w,c.v[w]))
    def plan(s,c,key,W,f,*a):
        if key in c.pend: return
        c.pend[key]=tok=object(); s.at(s.jit(c,W),s.due,c,c.epoch,key,tok,f,a)
    def due(s,c,e,key,tok,f,a):
        if c.on and c.epoch==e and c.pend.get(key) is tok: del c.pend[key]; f(c,*a)
    def recv(s,c,e,frm,typ,body):
        if not c.on or c.epoch!=e: return
        if typ=="BEACON":
            mine=s.dig(c); D=[b for b in set(mine)|set(body) if mine.get(b)!=body.get(b)]
            if not D: c.heard+=1; return
            if MEMO:                                           # a difference already talked about, and not solved: no hurry
                new=[]
                for b in D:
                    k=(b,mine.get(b),body.get(b)); at,w=c.memo.get(k,(0,300))
                    if s.t>=at: c.memo[k]=(s.t+w,min(w*2,21600)); new.append(b)
                if not new: return
            s.reset(c); s.plan(c,("L",frm),12,s.lines,body,frm)
        elif typ=="LINES":
            bs,ls=body
            for k in [k for k in c.pend if k[0]=="L"]:          # somebody said it: silent if I have nothing to add
                c.pend.pop(k) if all((w%BUCKETS) not in bs or v<=ls.get(w,0) for w,v in c.v.items()) else None
            for w,v in ls.items():
                if v>c.v.get(w,0): c.need[w]=max(v,c.need.get(w,0))
            if c.need: s.plan(c,("W",),WJ,s.want)
            for w,v in c.v.items():
                if w%BUCKETS in bs and v>ls.get(w,0): s.plan(c,("U",w),UJ,s.maybe,w,v)
        elif typ=="WANT":
            for w,v in body.items():
                if v>c.v.get(w,0):
                    c.need[w]=max(v,c.need.get(w,0)); c.pend.pop(("W",),None); s.plan(c,("W",),25,s.want)
                if c.v.get(w,0)>=v: s.plan(c,("U",w),UJ,s.maybe,w,v)
        elif typ=="UNIT":
            w,v=body; old=c.v.get(w,0)
            if w in c.never: c.pend.pop(("U",w),None); return
            if v>=old: c.pend.pop(("U",w),None); c.need.pop(w,None)
            if v==old: s.dup+=1
            if v>old:
                c.v[w]=v
                if RESET: s.reset(c)
    def lines(s,c,body,frm):
        mine=s.dig(c); D={b for b in set(mine)|set(body) if mine.get(b)!=body.get(b)}
        if D:
            ls={w:v for w,v in c.v.items() if w%BUCKETS in D}; s.send(c,"LINES",5+len(ls)*LINE,(D,ls))
    def want(s,c):
        ws={w:v for w,v in c.need.items() if v>c.v.get(w,0)}; c.need=ws
        if MEMO:
            for w in list(ws):
                at,d=c.wait.get((w,ws[w]),(0,40))
                if s.t<at: ws.pop(w)
                else: c.wait[(w,c.need[w])]=(s.t+d*.9,min(d*2,21600))
        if ws: s.send(c,"WANT",2+9*len(ws),dict(ws))
        if c.need: s.plan(c,("W",),40,s.want)
    def maybe(s,c,w,v): s.unit(c,w)
    def clear(s):
        for c in s.c: c.bytes=c.msgs=0; c.upt=0; c.up=s.t
        s.types={}; s.dup=s.units=0; s.t0=s.t
    def rate(s):
        return [c.bytes/((s.t-s.t0)/60) for c in s.c]
def scenario(seed,N=50):
    S=Sim(N,seed,LOSS); R=S.R
    for i in range(0,N,2): S.login(S.c[i]); S.write(S.c[i])
    S.clear()
    for _ in range(90):
        for c in S.c:
            r=R.random()
            if c.on:
                if r<.04: S.logout(c)
                elif r<.08: S.write(c)
            elif r<.06:
                S.login(c)
                if c.i not in c.v: S.write(c)
        S.run(S.t+30)
    ch=S.rate(); ty=dict(S.types); S.clear(); off=[c for c in S.c if not c.on]
    for c in off:
        S.login(c)
        if c.i not in c.v: S.write(c)
        S.run(S.t+2.5)
    done=lambda: all(o.v==S.c[0].v and len(o.v)==N for o in S.c)
    a=S.t
    while not done() and S.t-a<2400: S.run(S.t+1)
    took=S.t-a; per=sum(c.bytes for c in S.c)/max(1,len(off)); S.clear(); S.run(S.t+1500); rest=S.rate()
    return st.mean(ch),max(ch),took,per/1024,st.mean(rest),max(rest),done(),ty
def repair(seed,N=50,writes=60):
    S=Sim(N,seed,LOSS)
    for c in S.c: S.login(c); S.write(c)
    S.run(5400); S.clear(); T=[]
    for _ in range(writes):
        c=S.R.choice(S.c); S.write(c); v=c.v[c.i]; a=S.t
        while any(o.v.get(c.i,0)<v for o in S.c) and S.t-a<3600: S.run(S.t+1)
        T.append(S.t-a); S.run(S.t+S.R.uniform(60,900))
    T.sort(); return T,st.mean(S.rate())
def odd(seed,N=50):
    """one client can never accept one writer: what does the guild pay at rest"""
    S=Sim(N,seed,LOSS); S.c[0].never={7}
    for c in S.c: S.login(c); S.write(c)
    S.run(3600); S.clear(); S.run(S.t+3*3600); r=S.rate(); return st.mean(r),max(r)
if __name__=="__main__":
    out=[]
    for seed in range(1,int(sys.argv[1])+1):
        r=scenario(seed); out.append(r); print("seed %d: churn avg %.0f max %.0f B/min | mass login %.0f s, %.1f KB per login | rest avg %.1f max %.0f | in step %s"%(seed,*r[:7]), {k:v[0] for k,v in r[7].items()})
