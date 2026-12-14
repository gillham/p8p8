#!/usr/bin/env python3
"""Which zero page locations does a changed ROM's own code use?

romzpdiff.py BASE CHANGED CELLS STOCK [STOCK ...]

BASE is the address of the ROM's first byte (hex), CHANGED the ROM that replaces a
stock one (JiffyDOS, say), CELLS the locations in question as in a target file
($02-$06,$b0), and STOCK one or more stock ROMs: the one with the fewest different
bytes is compared with.  The code of CHANGED is followed from its vectors, its jump
table and every address that a jsr or jmp in a changed byte names, and for each of
CELLS the instructions that are not the stock ROM's are listed.  Code that is only
reached through a table of addresses is not followed: read such parts by hand.
(lib/docs/jiffydos.md is what came of it.)
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import zptrace
M=zptrace.M; LEN=zptrace.LEN
base=int(sys.argv[1],16); jd=open(sys.argv[2],'rb').read()
cells=set()
for part in sys.argv[3].replace('$','').replace(' ','').split(','):
    a,_,b=part.partition('-'); cells.update(range(int(a,16),int(b or a,16)+1))
best=None
for f in sys.argv[4:]:
    s=open(f,'rb').read()
    if len(s)!=len(jd): continue
    n=sum(1 for i in range(len(jd)) if s[i]!=jd[i])
    if best is None or n<best[0]: best=(n,f,s)
n,f,st=best
print("stock:",f.split('/')[-1],"bytes that differ:",n)
N=len(jd); top=base+N
changed=[i for i in range(N) if st[i]!=jd[i]]
ch=set(changed)
entries=[]
for v in (0xfffa,0xfffc,0xfffe):
    entries.append(jd[v-base]|jd[v-base+1]<<8)
for a in range(0xff00,0xfffa):
    if jd[a-base]==0x4c and (a-0xff00)%3==(0xff81-0xff00)%3: entries.append(a)
# targets of jsr/jmp found in changed bytes
for i in changed:
    for k in (i,i-1,i-2):
        if 0<=k<N-2 and jd[k] in (0x20,0x4c):
            t=jd[k+1]|jd[k+2]<<8
            if base<=t<top: entries.append(t)
seen=set(); sites={}
todo=list(entries)
while todo:
    pc=todo.pop()
    while base<=pc<top and pc not in seen:
        op=jd[pc-base]
        if op not in M: break
        seen.add(pc); mn,mode=M[op]; n=LEN[mode]
        arg=(jd[pc-base+1] if n>1 and pc-base+1<N else 0)|((jd[pc-base+2]<<8) if n==3 and pc-base+2<N else 0)
        zs=[]
        if mode in('zp','zpx','zpy'): zs=[arg]
        elif mode in('izx','izy'): zs=[arg,(arg+1)&255]
        elif mode in('abs','abx','aby') and mn not in('jmp','jsr') and arg<0x100: zs=[arg]
        new = st[pc-base:pc-base+n]!=jd[pc-base:pc-base+n]
        for z in zs:
            if z in cells: sites.setdefault(z,[]).append((pc,mn,mode,new))
        if mn=='jmp' and mode=='abs': pc=arg; continue
        if mn=='jmp' or mn in('rts','rti','brk'): break
        if mn=='jsr': todo.append(arg)
        if mode=='rel':
            off=jd[pc-base+1]; todo.append(pc+2+(off-256 if off>127 else off))
        pc+=n
print("code bytes reached:",len(seen))
for z in sorted(cells):
    s=sorted(set(sites.get(z,[])))
    nw=[x for x in s if x[3]]
    if nw: print("$%02x: changed: %s   (stock sites: %d)"%(z,"  ".join("%04x %s/%s"%x[:3] for x in nw),len(s)-len(nw)))
print("cells with no use in changed code:", " ".join("$%02x"%z for z in sorted(cells) if not any(x[3] for x in sites.get(z,[]))))
