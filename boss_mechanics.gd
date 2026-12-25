extends RefCounted
const Grid=preload("res://attacks.gd")


# Reserve reaction time and a route on the actual board, including missing tiles.
static func ensure_routes(r):
    var b=r.boss
    var steps=maxi(1,int((b.time-.27)/r.STEP))
    for p in r.party.values():
        if p.hp<=0 or p.cell not in b.hazard:
            continue
        var queue=[p.cell]
        var depth={}
        depth[p.cell]=0
        var safe=false
        for c in queue:
            if c not in b.hazard:
                safe=true
                break
            if depth[c]>=steps:
                continue
            for d in Grid.DIR:
                var n=c+d
                if not depth.has(n) and r.can_enter(n):
                    depth[n]=depth[c]+1
                    queue.append(n)
        if not safe:
            b.hazard.erase(queue.back())
            b.cracks.erase(queue.back())

static func rest(b,seconds):
    b.mode="rest"
    b.time=seconds
    b.length=seconds
    b.hazard=[]
    b.hint=""
    b.ward=false
    b.roots=[]

static func telegraph(r):
    var b=r.boss
    if not b.beat:
        var living=[]
        for p in r.party.values():
            if p.hp>0:
                living.append(p.cell)
        if living.is_empty():
            return
        b.seed=r.rng.randi_range(0,35)
        b.target=living[b.seed%living.size()]
        b.cell=r.chase(b.cell,b.target)
        if r.stage==1:
            b.cell=r.chase(b.cell,b.target)
        b.beat=0
        if r.core_index<2 and b.hp<=b.max*[.72,.36][r.core_index]:
            r.core_index+=1
            b.kind=7
            b.count=5 if r.core_index==1 else 6
            b.missed=false
        elif r.pattern_index%4==2:
            b.kind=6
            var delta=b.target-b.cell
            b.side=(0 if delta.x<0 else 2) if abs(delta.x)>=abs(delta.y) else (1 if delta.y<0 else 3)
            b.count=1
            r.pattern_index+=1
        else:
            if r.deck.is_empty():
                r.deck=[0,1,2,3,4,5]
                r.deck.shuffle()
            b.kind=r.deck.pop_back()
            b.count=Grid.REPEATS[r.stage][b.kind]+int(b.hp<b.max*.5)
            r.pattern_index+=1
    b.mode="wind"
    b.time=(1.18 if b.beat==0 else .87) - (.09 if b.hp<b.max*.36 else 0.)
    b.hint=Grid.LABELS[r.stage][b.kind] if b.kind<6 else ""
    if b.kind==7:
        b.mode="core"
        b.time=1.43 if b.beat==0 else (1.04 if r.core_index==1 else .92)
        b.hint=Grid.CORE[r.stage]
        b.hint+="   %d / %d"%[b.beat+1,b.count]
    elif b.kind==6:
        b.mode="counter"
        b.time=1.48
        b.hint="파란 칸에서 X"
    if b.kind==7 and (b.beat==0 or r.stage==4):
        r.restore()
    if b.kind==7 and r.stage==2:
        # Odd bursts leave a visible band of thorns for the next burst.
        b.roots=b.hazard.filter(func(c):return (c.x+c.y)%2==(b.seed+b.beat)%2) if b.beat%2==1 else []
    if b.kind==7 and r.stage==3:
        b.ward=true
        b.side=(b.seed+b.beat)%Grid.DIR.size()
    if b.kind==7 and r.stage==4:
        b.face_threshold=4 if b.beat%2==0 else 3
        b.hint=("행운의 눈금 · 4 이상" if b.beat%2==0 else "행운의 눈금 · 1~3")+"   %d / %d"%[b.beat+1,b.count]
    b.hazard=[]
    for c in r.zones:
        if Grid.dangerous(r.stage,b.kind,c,b,r.zones[c]):
            b.hazard.append(c)
    if b.kind==6 and b.hazard.is_empty():
        b.side=(b.side+2)%4
        for c in r.zones:
            if Grid.front(c,b.side,b.cell):
                b.hazard.append(c)
    if b.kind<6:
        for c in r.zones:
            if r.beside(c,b.cell) and c not in b.hazard:
                b.hazard.append(c)
        if r.stage==0 and r.pattern_index%2==1 and not b.beat:
            b.hint="균열 · 금이 간 칸 즉사"
            for c in b.hazard:
                if c!=b.cell and c.distance_squared_to(b.target)<=5:
                    b.cracks.append(c)
            if b.cracks.is_empty():
                b.cracks=b.hazard.filter(func(c):return c!=b.cell).slice(0,3)
    if b.cracks.is_empty() and b.kind!=6 and not r.zones.keys().any(func(c):return r.can_enter(c) and c not in b.hazard):
        for c in r.zones:
            if r.can_enter(c):
                b.hazard.erase(c)
                b.cracks.erase(c)
                break
    b.time*=[1.28,1.,.9][r.run.difficulty]
    if b.cracks.is_empty():
        ensure_routes(r)
    b.length=b.time
    r.event("alarm")

static func advance(r,dt):
    var b=r.boss
    b.time-=dt
    if b.time>0:
        return
    if b.mode=="groggy":
        rest(b,.65)
    elif b.mode=="rest":
        if b.stun>=100:
            b.stun=0.
            b.mode="groggy"
            b.time=4.3
            b.length=b.time
            b.hint="무력화   피해 ×1.8"
        else:
            telegraph(r)
    else:
        b.impact=b.hazard
        b.slam=.24
        for p in r.party.values():
            if p.hp>0 and p.cell in b.hazard and p.cell not in b.cracks:
                p.hp=maxi(0,p.hp-(roundi((41 if b.kind==7 else 34)*[.69,1.,1.1][r.run.difficulty])))
                p.flash=.24
                b.missed=true
                r.private_sound(p.peer,"hurt")
        if not b.cracks.is_empty():
            r.fracture()
        elif b.kind>=0 and b.beat==0 and not r.run.holes.is_empty():
            r.restore()
        b.beat+=1
        if b.beat>=b.count:
            if b.kind==7 and not b.missed:
                b.stun=minf(100,b.stun+32)
                r.event("counter")
            b.beat=0
            rest(b,.37)
        else:
            telegraph(r)
