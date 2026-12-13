import gossip_model as m
print("difference memory",m.MEMO,[tuple(round(x,1) for x in m.odd(s)) for s in (1,2,3)])
