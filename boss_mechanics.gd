extends RefCounted
const Grid=preload("res://attacks.gd")

static func rest(b,seconds):
    b.mode="rest"
    b.time=seconds
    b.length=seconds
    b.hazard=[]
    b.hint=""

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
        b.beat=0
        if r.core_index<2 and b.hp<=b.max*[.72,.36][r.core_index]:
            r.core_index+=1
            b.kind=7
            b.count=4
            b.missed=false
        elif r.pattern_index%4==2:
            b.kind=6
            var delta=b.target-Grid.CENTER
            b.side=(0 if delta.x<0 else 2) if abs(delta.x)>=2 else (1 if delta.y<0 else 3)
            b.count=1
            r.pattern_index+=1
        else:
            if r.deck.is_empty():
                r.deck=[0,1,2,3,4,5]
                r.deck.shuffle()
            b.kind=r.deck.pop_back()
            b.count=Grid.REPEATS[r.stage][b.kind]
            r.pattern_index+=1
    b.mode="wind"
    b.time=(1.45 if b.beat==0 else .94) - (.12 if b.hp<b.max*.36 else 0.)
    b.hint=""
    if b.kind==7:
        b.mode="core"
        b.time=1.9 if b.beat==0 else 1.26
        b.hint=Grid.CORE[r.stage]
        if r.stage==3:
            b.hint+=[" 짝수"," 홀수"][(b.seed+b.beat)%2]
        b.hint+="   %d / 4"%(b.beat+1)
    elif b.kind==6:
        b.mode="counter"
        b.time=1.95
        b.hint="파란 칸에서 우클릭"
    if r.stage==3 and b.kind==7 and b.beat==0:
        # Supply both parities within a step of each tile for the alternating clock.
        for cell in r.zones:
            var opposite=false
            for d in Grid.DIR:
                var near=cell+d
                if r.zones.has(near):
                    if r.zones[near]%2!=r.zones[cell]%2:
                        opposite=true
            if not opposite:
                r.zones[cell]=r.zones[cell]%6+1
    b.hazard=[]
    for c in r.zones:
        if Grid.dangerous(r.stage,b.kind,c,b,r.zones[c]):
            b.hazard.append(c)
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
            if p.hp>0 and p.cell in b.hazard:
                p.hp=maxi(0,p.hp-(41 if b.kind==7 else 34))
                p.flash=.24
                b.missed=true
                r.event("hurt")
        b.beat+=1
        if b.beat>=b.count:
            if b.kind==7 and not b.missed:
                b.stun=minf(100,b.stun+32)
                r.event("counter")
            b.beat=0
            rest(b,.57)
        else:
            telegraph(r)
