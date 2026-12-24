extends RefCounted
const Grid=preload("res://attacks.gd")
const TITLES=[["잿불 선봉대","용광로 포대","철갑 돌격대"],["달빛 정찰대","거울 정원","만월의 무리"]]
const KINDS=[[[0,1],[2,0,2],[1,2,4,0]],[[3,5],[3,5,3],[5,4,3,5]]]
const LAYOUT=[
    [[Vector2i(1,1),Vector2i(9,3)],[Vector2i(0,0),Vector2i(5,2),Vector2i(10,4)],[Vector2i(0,2),Vector2i(5,0),Vector2i(5,4),Vector2i(10,2)]],
    [[Vector2i(5,0),Vector2i(5,4)],[Vector2i(2,0),Vector2i(5,2),Vector2i(8,4)],[Vector2i(1,0),Vector2i(1,4),Vector2i(9,0),Vector2i(9,4)]]]
const HINTS=["근접 충격","직선 돌진","십자 포격","대각선 사격","고리 폭발","추적 폭발"]

static func spawn(r):
    var w=r.pack.wave-1
    var kinds=KINDS[r.stage][w]
    var mirror=r.rng.randi_range(0,3)
    r.boss.max=0
    r.boss.beat=0
    r.boss.impact=[]
    r.boss.stun=0.
    r.boss.hint="    ·    ".join(kinds.map(func(k):return HINTS[k]).slice(0,3))
    for i in kinds.size():
        var kind=kinds[i]
        var cell=LAYOUT[r.stage][w][i]
        if mirror&1:
            cell.x=10-cell.x
        if mirror&2:
            cell.y=4-cell.y
        var options=r.zones.keys().filter(func(c):return r.can_enter(c) and not r.party.values().any(func(p):return p.cell==c))
        if cell not in options:
            cell=options[r.rng.randi_range(0,options.size()-1)]
        var life=roundi([450,415,345,365,575,390][kind]*r.party.size())
        r.boss.max+=life
        r.pack.mobs.append({"cell":cell,"pos":r.point(cell),"hp":life,"max":life,"index":i,"kind":kind,"marks":[],"finish":cell})
    r.boss.hp=r.boss.max

static func warn(r,living):
    var b=r.boss
    b.mode="wind"
    b.time=1.32-.10*r.pack.wave
    b.length=b.time
    b.kind=-1
    b.count=1
    b.hazard=[]
    b.hint=""
    r.pattern_index+=1
    var hints=[]
    for m in r.pack.mobs:
        m.marks=[]
        if m.hp<=0:
            continue
        var goal=living[(m.index+r.pattern_index)%living.size()]
        if m.kind in [0,4,5] or (m.kind==3 and r.pattern_index%2==1):
            m.cell=r.chase(m.cell,goal)
        m.finish=m.cell
        var diff=goal-m.cell
        var dir=Vector2i(signi(diff.x),0) if abs(diff.x)>=abs(diff.y) else Vector2i(0,signi(diff.y))
        if m.kind==1:
            for i in range(1,7):
                var next=m.cell+dir*i
                if not r.zones.has(next):
                    break
                m.marks.append(next)
                m.finish=next
        for c in r.zones:
            var d=(c-m.cell).abs()
            var v=(c-goal).abs()
            var hit=false
            match m.kind:
                0: hit=maxi(d.x,d.y)<=1
                2: hit=v.x*v.y==0 and v.x+v.y<=3
                3: hit=d.x==d.y
                4: hit=maxi(d.x,d.y)==2
                5: hit=v.x+v.y<=1 if m.index!=3 else abs(c.x-(10-goal.x))+abs(c.y-(4-goal.y))<=2
            if hit:
                m.marks.append(c)
        for c in m.marks:
            if c not in b.hazard:
                b.hazard.append(c)
        var hint="거울 폭발" if m.kind==5 and m.index==3 else HINTS[m.kind]
        if hint not in hints:
            hints.append(hint)
    b.hint=" · ".join(hints)
    r.event("alarm")

static func resolve(r):
    for m in r.pack.mobs:
        if m.hp<=0:
            continue
        if m.kind==1:
            for c in m.marks:
                if not r.can_enter(c) or r.party.values().any(func(p):return p.cell==c):
                    break
                if r.party.values().any(func(p):return not Grid.DIR.any(func(d):return p.cell+d!=c and r.can_enter(p.cell+d))):
                    break
                m.cell=c
    r.boss.hint=""
