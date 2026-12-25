extends RefCounted

const Grid=preload("res://attacks.gd")
const HEALTH_GATES=[.74,.38]
const PARTY_NAMES=["압력 배출","달빛 표식","가시 연결","거울 공명","주사위 봉인"]

static func rest(b,seconds):
    b.mode="rest"
    b.time=seconds
    b.length=seconds
    b.hazard=[]
    b.hint=""
    b.ward=false
    b.roots=[]
    b.pads=[]
    b.goals={}
    b.pairs=[]
    b.faces={}
    b.marked=[]

static func living_players(r):
    var actors=r.party.values().filter(func(p):return p.hp>0)
    actors.sort_custom(func(a,b):return a.slot<b.slot)
    return actors

static func nearest(cells, point):
    var result=cells[0]
    for c in cells:
        if Grid.distance(c,point)<Grid.distance(result,point):
            result=c
    return result

static func assign_pads(r,actors,pads):
    var available=actors.duplicate()
    for pad in pads:
        if available.is_empty():
            break
        var best=available[0]
        for p in available:
            if Grid.distance(p.cell,pad)<Grid.distance(best.cell,pad):
                best=p
        r.boss.goals[best.peer]=pad
        available.erase(best)

static func prepare_party(r,actors):
    var b=r.boss
    var choices=r.zones.keys().filter(func(c):return r.can_enter(c))
    b.goals={}
    b.pads=[]
    b.faces={}
    b.pairs=[]
    b.marked=[]
    b.hint=PARTY_NAMES[r.stage]
    if choices.is_empty():
        return
    var left=nearest(choices,Vector2i(2,1+b.beat%3))
    var right=nearest(choices,Vector2i(8,3-b.beat%3))
    match r.stage:
        0:
            b.pads=[left]
            if actors.size()>=2 and right!=left:
                b.pads.append(right)
            assign_pads(r,actors,b.pads)
            b.hint+=" · 배출구마다 한 명"
        1:
            # These destinations guide bots. Players may choose any spread positions.
            var stations=[]
            for point in [Vector2i(2,0),Vector2i(8,0),Vector2i(2,4),Vector2i(8,4)]:
                var c=nearest(choices,point)
                if c not in stations:
                    stations.append(c)
            assign_pads(r,actors,stations.slice(0,actors.size()))
            for p in actors:
                b.marked.append(p.peer)
            if actors.size()==1:
                b.hint+=" · 달빛에서 벗어나기"
            else:
                b.hint+=" · 서로 3칸 이상"
        2:
            var group_index=b.beat%2
            for i in range(0,actors.size()-1,2):
                var a=actors[i]
                var ally=actors[i+1]
                var goal=left if group_index%2==0 else right
                b.pairs.append([a.peer,ally.peer])
                b.goals[a.peer]=goal
                b.goals[ally.peer]=goal
                group_index+=1
            if actors.size()%2==1:
                b.goals[actors.back().peer]=right if group_index%2==1 else left
            b.hint+=(" · 덩굴 사이 안전 칸" if actors.size()==1 else " · 연결된 짝과 2칸 이내")
        3:
            var midpoint=Vector2i.ZERO
            for p in actors:
                midpoint+=p.cell
            midpoint=Vector2i(Vector2(midpoint)/float(actors.size()))
            var pad=nearest(choices,midpoint+Vector2i(1 if b.beat%2==0 else -1,0))
            b.pads=[pad]
            for p in actors:
                b.goals[p.peer]=pad
            b.hint+=" · 금빛 칸으로 모이기"
        4:
            var destinations=[Vector2i(2,1),Vector2i(8,3),Vector2i(8,1),Vector2i(2,3)]
            var count=actors.size()
            for i in count:
                var pad=nearest(choices,destinations[(i+b.beat)%destinations.size()])
                choices.erase(pad)
                b.pads.append(pad)
                b.faces[pad]=1+(i+b.beat)%6
                r.set_die(pad,b.faces[pad])
                if choices.is_empty():
                    break
            assign_pads(r,actors,b.pads)
            b.hint+=" · 내 번호가 붙은 눈금 칸"

static func party_hazard(r,c):
    var b=r.boss
    var t:int=b.beat
    for goal in b.goals.values():
        if Grid.distance(c,goal)<=1:
            return false
    match r.stage:
        0: return posmod(c.x+2*t,5)<3
        1: return posmod(c.x-c.y+t+b.seed,5)<3
        2: return (c.x+2*c.y+t)%5<3
        3: return posmod(c.x+c.y+t+b.seed,6)<4
        4: return posmod(c.x+t*2,4)<3
    return false

static func set_facing(b):
    var delta=b.target-b.cell
    if absi(delta.x)>=absi(delta.y):
        b.side=0 if delta.x<0 else 2
    else:
        b.side=1 if delta.y<0 else 3

static func choose_attack(r,actors):
    var b=r.boss
    b.seed=r.rng.randi_range(0,35)
    b.target=actors[b.seed%actors.size()].cell
    # The moth repositions twice. The other bosses pivot once before their sequence.
    b.cell=r.chase(b.cell,b.target)
    if r.stage==1:
        b.cell=r.chase(b.cell,b.target)
    set_facing(b)
    if r.core_index<HEALTH_GATES.size() and b.hp<=ceili(b.max*HEALTH_GATES[r.core_index]):
        r.core_index+=1
        b.kind=7
        b.count=2+r.core_index-1+int(r.run.difficulty==2)
        b.missed=false
    elif r.pattern_index%5==3:
        r.pattern_index+=1
        b.kind=6
        b.count=1
    else:
        if r.deck.is_empty():
            # Each boss opens with a characteristic attack and then cycles its own repertoire.
            r.deck=[5,4,3,2,1,0]
        b.kind=r.deck.pop_back()
        b.count=Grid.BEATS[r.stage][b.kind]
        r.pattern_index+=1

static func telegraph(r):
    var b=r.boss
    var actors=living_players(r)
    if actors.is_empty():
        return
    if b.beat==0:
        choose_attack(r,actors)
    b.mode="wind"
    b.time=1.24 if b.beat==0 else .83
    b.ward=false
    b.cracks=[]
    if b.kind==7:
        b.mode="core"
        b.time=2.65 if b.beat==0 else 2.15
        if b.beat==0:
            r.restore()
        prepare_party(r,actors)
        b.hint+="   %d/%d"%[b.beat+1,b.count]
    elif b.kind==6:
        b.mode="counter"
        b.time=1.45
        b.hint="파란 칸에서 X · 반격"
    else:
        b.hint=Grid.MOVES[r.stage][b.kind]
        # Allow time to cross the longest lanes, especially on a new sweep.
        if (r.stage==0 and b.kind in [1,3,5]) or (r.stage==3 and b.kind in [0,2,3]) or (r.stage==4 and b.kind==5):
            b.time+=.28
        if r.stage==2 and b.kind==1:
            b.roots=b.hazard.duplicate() if b.beat==1 else []
        if r.stage==3 and b.kind in [0,2]:
            b.ward=true
            if b.kind==2 and b.beat>0:
                b.side=(b.side+1)%4
            b.hint+=" · 방패 뒤를 공격"
    b.hazard=[]
    for c in r.zones:
        if b.kind==7:
            if party_hazard(r,c):
                b.hazard.append(c)
        else:
            if Grid.dangerous(r.stage,b.kind,c,b,r.pattern_face(c)):
                b.hazard.append(c)
    if b.kind==6 and b.hazard.is_empty():
        for turn in [2,1,3]:
            var alternative=(b.side+turn)%4
            var lane=r.zones.keys().filter(func(c):return Grid.front(c,alternative,b.cell))
            if not lane.is_empty():
                b.side=alternative
                b.hazard=lane
                break
    if r.stage==0 and b.kind==2:
        b.hint="단층 파열 · 균열 칸 즉사"
        for c in b.hazard:
            if c!=b.cell and Grid.distance(c,b.target)<=2:
                b.cracks.append(c)
    var scale=[1.24,1.,.84][r.run.difficulty]
    b.time*=scale
    b.length=b.time
    r.event("alarm")

static func hurt(r,p,amount):
    if p.hp<=0:
        return
    p.hp=maxi(0,p.hp-amount)
    p.flash=.24
    r.boss.missed=true
    r.private_sound(p.peer,"hurt")

static func party_failures(r,actors):
    var b=r.boss
    var failed={}
    match r.stage:
        0:
            for pad in b.pads:
                if not actors.any(func(p):return p.cell==pad):
                    for p in actors:
                        failed[p.peer]=true
        1:
            for i in actors.size():
                for j in range(i+1,actors.size()):
                    if Grid.distance(actors[i].cell,actors[j].cell)<3:
                        failed[actors[i].peer]=true
                        failed[actors[j].peer]=true
        2:
            for pair in b.pairs:
                var a=r.party.get(pair[0],{})
                var ally=r.party.get(pair[1],{})
                if a.get("hp",0)>0 and ally.get("hp",0)>0 and Grid.distance(a.cell,ally.cell)>2:
                    failed[a.peer]=true
                    failed[ally.peer]=true
        3:
            if not b.pads.is_empty():
                var pad=b.pads[0]
                var inside=actors.filter(func(p):return Grid.distance(p.cell,pad)<=1)
                if inside.size()<ceili(actors.size()*.75):
                    for p in actors:
                        failed[p.peer]=true
        4:
            for p in actors:
                if b.goals.has(p.peer) and p.cell!=b.goals[p.peer]:
                    failed[p.peer]=true
    return failed

static func advance(r,dt):
    var b=r.boss
    b.time-=dt
    if b.time>0:
        return
    if b.mode=="groggy":
        rest(b,.55)
        return
    if b.mode=="rest":
        if b.stun>=100:
            b.stun=0.
            b.mode="groggy"
            b.time=3.8
            b.length=b.time
            b.hint="무력화   피해 ×1.8"
        else:
            telegraph(r)
        return

    b.impact=b.hazard
    b.slam=.28
    var actors=living_players(r)
    var failed=party_failures(r,actors) if b.kind==7 else {}
    for p in actors:
        if p.cell in b.cracks:
            continue
        if failed.has(p.peer):
            hurt(r,p,[22,42,62][r.run.difficulty])
        elif p.cell in b.hazard:
            hurt(r,p,[24,36,45][r.run.difficulty])
    if not b.cracks.is_empty():
        r.fracture()
    b.beat+=1
    if b.beat<b.count:
        telegraph(r)
        return
    if b.kind==7 and not b.missed:
        b.stun=minf(100,b.stun+36.)
        r.event("counter")
    b.beat=0
    rest(b,[.57,.39,.27][r.run.difficulty])
