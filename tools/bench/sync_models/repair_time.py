import sys
import gossip_model as m
T=[];b=[]
for s in range(1,6):
    t,r=m.repair(s); T+=t; b.append(r)
T.sort(); n=len(T)
print("reset",m.RESET,"loss",m.LOSS,"| a write reaches all 50: median %d s, 90%% %d s, 99%% %d s, worst %d s | %.0f B/min per client"%(T[n//2],T[int(n*.9)],T[int(n*.99)],T[-1],sum(b)/len(b)))
