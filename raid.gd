extends RefCounted

const Grid=preload("res://attacks.gd")
const Mechanics=preload("res://boss_mechanics.gd")
const DIFFICULTY=["산책","일반","도전"]
const SHORT=["브론","루네"]
const ROLES=["전사","궁수","마법사","서포터"]
const SKILLS=[
    ["파성 참격","강타와 추가 무력화"],
    ["유성 연사","고속 화살 18발 발사"],
    ["별의 폭발","저장한 눈금으로 폭발 · 빈칸 복원"],
    ["새벽의 합창","9초간 팀 피해 +30%"]]
const NAMES = ["용광로의 수호자 · 브론","달빛 나방 · 루네"]
const SPAWN=[Vector2i(2,2),Vector2i(8,2),Vector2i(3,3),Vector2i(7,3)]
const CENTER=Vector2(480,273)
const STEP=.20
const GLIDE=.145
const INTRO=1.9
const CLEAR_TIME=2.9
const RESCUE_TIME=2.4
const COUNTER_COOLDOWN=5.
var stage=0
var phase="lobby"
var party={}
var boss={}
var bullets=[]
var zones={}
var effects=[]
var run={"round":0,"difficulty":1,"first":0,"leg":0,"time":0.,"retries":0}
var timer=0.
var clock=0.
var events=[]
var pattern_index=0
var core_index=0
var deck=[]
var claimed={}
var rng=RandomNumberGenerator.new()

static func point(cell):
    return CENTER+Vector2(cell-Grid.CENTER)*Vector2(78,75)

func add_player(id,role,display_name=""):
    var label=display_name.strip_edges().replace("\n"," ").replace("\r"," ").left(20)
    party[id]={"name":label,"role":role,"peer":id,"slot":party.size(),"bot_level":1,"ready":id<=1,"total":0,"counters":0,"rescues":0}

func add_bots(count: int, roles: Array=[], levels: Array=[]):
    var used_roles=[]
    for player in party.values():
        used_roles.append(player.role)
    for slot in mini(count,4-party.size()):
        var role=int(roles[slot]) if slot<roles.size() else -1
        if role<0 or role>=ROLES.size():
            role=0
            for candidate in ROLES.size():
                if not used_roles.has(candidate):
                    role=candidate
                    break
        var id=-role-1
        while party.has(id):
            id-=1
        add_player(id,role)
        used_roles.append(role)
        party[id].bot_level=clampi(int(levels[slot]),0,2) if slot<levels.size() else 1

func configure(id,role,ready):
    if phase!="lobby" or not party.has(id) or role<0 or role>=ROLES.size():
        return
    party[id].role=role
    party[id].ready=ready or id==1

func prepared():
    return not party.is_empty() and party.values().all(func(p):return p.ready)

func regroup():
    if phase not in ["victory","defeat"]:
        return
    phase="lobby"
    stage=run.first
    bullets.clear()
    effects.clear()
    for id in party.keys():
        if id<0:
            party.erase(id)
    var slot=0
    for p in party.values():
        p.slot=slot
        p.ready=p.peer==1
        slot+=1

func start(n,difficulty=1):
    run={"round":run.round,"difficulty":clampi(difficulty,0,2),"first":clampi(n,0,1),"leg":0,"time":0.,"retries":0}
    for p in party.values():
        p.total=0
        p.counters=0
        p.rescues=0
    enter_fight()

func retry():
    if phase!="defeat":
        return
    run.retries+=1
    enter_fight()

func enter_fight():
    stage=run.first if run.leg==0 else 1-run.first
    run.round+=1
    run.holes=[]
    run.rolling={}
    run.refresh=6.
    phase="intro"
    timer=INTRO
    clock=0.
    pattern_index=0
    core_index=0
    deck.clear()
    zones.clear()
    bullets.clear()
    effects.clear()
    events.clear()
    for c in Grid.tiles():
        zones[c]=rng.randi_range(1,6)
        run.rolling[c]=.52+.014*(c.x+c.y)
    var life=roundi((8900+stage*1600)*(1.+1.08*(party.size()-1))*[.8,1.,1.17][run.difficulty])
    boss={"cell":Grid.CENTER,"cracks":[],"pos":CENTER,"hp":life,"max":life,"stun":0.,"beat":0,"kind":0,"side":0,
        "elapsed":0.,"flash":0.,"song":0.,"rhythm":0.,"slam":0.,"impact":[]}
    Mechanics.rest(boss,1.3)
    for p in party.values():
        var cell=SPAWN[p.slot]
        var hp=[146,112,105,120][p.role]
        p.merge({"energy":0.,"damage":0,"shots":0,"blocks":0,"saves":0,"delay":0.,"cell":cell,"pos":point(cell),"from":point(cell),"walk":0.,
            "hp":hp,"max":hp,"cd":[0.,0.,0.,0.],"roll":0.,"cast":0.,"flash":0.,"swing":0.,"cutin":0.,
            "moving":false,"aim":point(cell).direction_to(CENTER),"face":1 if cell.x<Grid.CENTER.x else -1,
            "line":0,"stored":0,"beats":0,"close_in":false,
            "down":0.,"pips":0,"queued":Vector2i.ZERO,"previous":cell},true)

func state():
    return [stage, phase, party, boss, bullets, zones, effects, run, timer, clock]

func read_state(s):
    stage = s[0]
    phase = s[1]
    party = s[2]
    boss = s[3]
    bullets = s[4]
    zones = s[5]
    effects = s[6]
    run = s[7]
    timer = s[8]
    clock = s[9]

func fx(pos, kind, tint, value="", life=0.43, end=Vector2.ZERO, owner=0, spread=0.0):
    effects.append([pos,kind,tint,value,life,life,end,spread,owner])
    if effects.size()>48:
        effects.pop_front()

func event(kind):
    if not events.has(kind):
        events.append(kind)


const TRAITS=[
    ["인접 공격 +40% · 진입 시 +60%","거리 벌린 뒤 다시 붙어 강타"],
    ["세 번째 탄마다 피해 2배","같은 방향 3칸째부터 피해 +20%"],
    ["빈칸 적중 시 충전량 3배","스킬 사용 전까지 최고 눈금 저장"],
    ["4걸음마다 1초간 팀 피해 +10%","카운터 성공 시 3초간 합창"]]
const CAST_SOUND=["ult","volley","nova","chorus"]

func chase(cell,goal):
    var best=cell
    for d in Grid.DIR:
        var c=cell+d
        if can_enter(c) and not party.values().any(func(p):return p.cell==c) and c.distance_squared_to(goal)<best.distance_squared_to(goal) and not party.values().any(func(p):return not Grid.DIR.any(func(step_dir):return p.cell+step_dir!=c and can_enter(p.cell+step_dir))):
            best=c
    return best

func can_enter(c):
    return zones.has(c) and boss.cell!=c

func fracture():
    for c in boss.cracks:
        if c==boss.cell or run.holes.size()>=7:
            continue
        if party.values().any(func(p):return p.cell==c):
            continue
        var old=zones[c]
        zones.erase(c)
        var queue=[zones.keys()[0]]
        for pt in queue:
            for d in Grid.DIR:
                if zones.has(pt+d) and pt+d not in queue:
                    queue.append(pt+d)
        if queue.size()!=zones.size() or party.values().any(func(p):return not Grid.DIR.any(func(d):return can_enter(p.cell+d))):
            zones[c]=old
        else:
            run.holes.append(c)
    boss.cracks=[]

func restore():
    event("roll")
    for c in run.holes:
        zones[c]=0
    run.holes=[]
    for c in zones:
        if zones[c]==0:
            zones[c]=rng.randi_range(1,6)
            run.rolling[c]=.52+.014*(c.x+c.y)
    run.refresh=6.

func shoot(p,count,power,skill=false):
    var origin=point(p.cell)-Vector2(0,11)
    var enemy=boss
    for i in count:
        var delay=.035*i
        var length=.22+origin.distance_to(enemy.pos)*.00047
        var amount=power
        if not skill:
            p.shots+=1
            if p.role==0 and beside(p.cell,enemy.cell):
                amount*=1.6 if p.close_in else 1.4
            if p.role==1 and p.line>=3:
                amount*=1.2
            if p.role==1 and p.shots%3==0:
                amount*=2
        bullets.append([origin,p.peer,amount,-delay,length,(i-(count-1)*.5)*14,skill,p.role,enemy.pos,p.pips,origin,origin])
    if skill:
        p.cutin=1.35
        event(CAST_SOUND[p.role])
    else:
        p.swing=.17
        event(["blade","arrow","orb","bell"][p.role])

func arrive(p):
    p.pips=claimed.get(p.cell,zones[p.cell])
    claimed[p.cell]=p.pips
    match p.role:
        0:
            p.close_in=beside(p.cell,boss.cell) and not beside(p.previous,boss.cell)
        1:
            p.line=mini(3,p.line+1) if p.aim==Vector2(p.cell-p.previous) else 1
        2:
            p.stored=maxi(p.stored,p.pips)
        3:
            p.beats=(p.beats+1)%4
            if p.beats==0:
                boss.rhythm=1.
    shoot(p,maxi(1,p.pips),10)
    zones[p.cell]=0
    run.rolling.erase(p.cell)

func skill(p):
    if p.energy<100:
        return
    p.energy=0.
    match p.role:
        0:
            shoot(p,1,240,true)
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+20./party.size())
        1: shoot(p,18,24,true)
        2:
            shoot(p,1,150+32*maxi(1,p.stored),true)
            p.stored=0
            for c in zones:
                if beside(p.cell,c) and not zones[c]:
                    zones[c]=rng.randi_range(1,6)
                    run.rolling[c]=.52+.014*(c.x+c.y)
        3:
            shoot(p,1,125,true)
            boss.song=maxf(boss.song,9.)

func counter(p):
    if p.cd[1]>0:
        return
    p.cd[1]=COUNTER_COOLDOWN
    p.cast=.34
    if boss.mode=="counter" and p.cell in boss.hazard:
        Mechanics.rest(boss,1.05)
        restore()
        p.blocks+=1
        if p.role==3:
            boss.song=maxf(boss.song,3.)
        p.energy=minf(100,p.energy+8.)
        var label=p.name if p.name!="" else "P%d %s"%[p.slot+1,ROLES[p.role]]
        fx(p.pos,"counter_success",Color.WHITE,label,1.1)
        fx(p.pos,"guard",Color.WHITE,"",.36,Vector2.ZERO,p.peer)
        event("counter")

func advance_bullets(dt):
    for i in range(bullets.size()-1,-1,-1):
        var shot=bullets[i]
        var enemy=boss
        shot[8]=enemy.pos
        shot[3]+=dt
        if shot[3]>0:
            var duration=maxf(.001,shot[4])
            var remaining=maxf(dt,duration-shot[3]+dt)
            var heading=shot[10].direction_to(enemy.pos)
            shot[11]=shot[10]
            shot[10]=shot[10].lerp(enemy.pos,dt/remaining)
            shot[10]+=heading.orthogonal()*shot[5]*maxf(0.,1.-2.*shot[3]/duration)*dt*5./duration
        if shot[3]<shot[4]:
            continue
        bullets.remove_at(i)
        if not party.has(shot[1]) or boss.hp<=0:
            continue
        var p=party[shot[1]]
        var scale=1.
        if boss.mode=="groggy":
            scale*=1.8
        if boss.song>0:
            scale*=1.3
        elif boss.rhythm>0:
            scale*=1.1
        var floor_hp=1 if boss.mode=="core" else 0
        var hit=mini(enemy.hp-floor_hp,roundi(shot[2]*scale))
        boss.hp-=hit
        p.damage+=hit
        event("hit")
        boss.flash=.07
        if not shot[6]:
            p.energy=minf(100,p.energy+1.25*(3 if p.role==2 and shot[9]==0 else 1))
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+.066/party.size())
        fx(enemy.pos+(shot[0]-enemy.pos).normalized()*24,"hit",Color.WHITE,hit,.30,Vector2.ZERO,p.peer,shot[6])

func beside(a,b):
    return abs(a.x-b.x)+abs(a.y-b.y)<=1

func bot_direction(p):
    var rescue=null
    var taken=[]
    for other in party.values():
        if other.hp<=0:
            if rescue==null or p.cell.distance_squared_to(other.cell)<p.cell.distance_squared_to(rescue):
                rescue=other.cell
        elif p!=other:
            taken.append(other.cell)
    var urgent=boss.mode in ["wind","core"] and boss.time<.84
    var parry=boss.mode=="counter" and p.cd[1]<=0 and (p.cell in boss.hazard or boss.time>1.15)
    var avoid=(urgent or (boss.mode=="counter" and not parry)) and p.cell in boss.hazard
    var goal=Vector2i.ZERO
    if rescue!=null and beside(p.cell,rescue) and not avoid:
        return goal
    if avoid or rescue!=null or parry:
        var queue=[p.cell]
        var first={}
        first[p.cell]=Vector2i.ZERO
        for c in queue:
            if (avoid and c not in boss.hazard) or (not avoid and (c not in boss.hazard or parry) and ((parry and c in boss.hazard) or (rescue!=null and beside(c,rescue)))):
                return first[c]
            for d in Grid.DIR:
                var n=c+d
                if can_enter(n) and not first.has(n):
                    first[n]=d if c==p.cell else first[c]
                    queue.append(n)
    var best=-1.
    for d in Grid.DIR:
        var c=p.cell+d
        if not can_enter(c) or (urgent or boss.mode=="counter") and c in boss.hazard:
            continue
        var score=zones[c]+rng.randf_range(0.,[5.,2.,.35][p.bot_level])
        if c in taken:
            score-=3.
        if c==p.previous:
            score-=.8
        if score>best:
            goal=d
            best=score
    return goal

func player_step(p,dt,cmd):
    p.cd[1]=maxf(0,p.cd[1]-dt)
    for key in ["flash","swing","cast","cutin"]:
        p[key]=maxf(0,p[key]-dt)
    if p.hp<=0:
        p.moving=false
        p.walk=0.
        p.pos=point(p.cell)
        p.queued=Vector2i.ZERO
        return
    var bot=p.peer<0
    var buttons=cmd[1]
    if bot:
        buttons=0
        if boss.mode=="counter" and p.cell in boss.hazard and boss.time<[.39,.68,1.0][p.bot_level]:
            buttons|=2
        if p.energy>=100:
            buttons|=8
    p.delay=maxf(0,p.delay-dt)
    var tap=cmd[2] in Grid.DIR
    if tap:
        p.queued=cmd[2]
    if p.delay<=.0001:
        var dir=bot_direction(p) if bot else (p.queued if p.queued!=Vector2i.ZERO else cmd[0])
        p.queued=Vector2i.ZERO
        if dir in Grid.DIR and can_enter(p.cell+dir):
            p.previous=p.cell
            p.cell+=dir
            p.delay=STEP if not bot else [.33,.25,.20][p.bot_level]
            p.moving=true
            p.walk=0.
            p.from=p.pos
            if dir.x!=0:
                p.face=dir.x
            arrive(p)
            p.aim=Vector2(dir)
    if buttons&2:
        counter(p)
    if buttons&8:
        skill(p)
    if p.moving:
        p.walk+=dt
        p.pos=p.from.lerp(point(p.cell),smoothstep(0.,GLIDE,p.walk))
        p.moving=p.walk<GLIDE

func step(dt,commands):
    if phase=="intro":
        timer-=dt
        if timer<=0:
            phase="battle"
            event("roll")
        return
    if phase=="clear":
        timer-=dt
        if timer<=0:
            if run.leg==0:
                run.time+=clock
                run.leg=1
                for p in party.values():
                    p.total+=p.damage
                    p.counters+=p.blocks
                    p.rescues+=p.saves
                enter_fight()
            else:
                phase="victory"
        return
    if phase!="battle":
        return
    run.refresh-=dt
    if run.refresh<=0:
        restore()
    for c in run.rolling.keys():
        run.rolling[c]-=dt
        if run.rolling[c]<=0:
            run.rolling.erase(c)
    boss.pos=boss.pos.lerp(point(boss.cell),minf(1.,dt*14))
    clock+=dt
    boss.elapsed=clock
    for key in ["song","rhythm","flash","slam"]:
        boss[key]=maxf(0,boss[key]-dt)
    for i in range(effects.size()-1,-1,-1):
        effects[i][4]-=dt
        if effects[i][4]<=0:
            effects.remove_at(i)
    claimed.clear()
    for p in party.values():
        player_step(p,dt,commands.get(p.peer,[Vector2i.ZERO,0,Vector2i.ZERO]))
    advance_bullets(dt)
    if boss.hp<=0:
        phase="clear"
        timer=CLEAR_TIME
        event("clear")
        return
    Mechanics.advance(self,dt)
    var alive=false
    for p in party.values():
        if p.hp>0:
            alive=true
            continue
        var helper=null
        for other in party.values():
            if other.hp>0 and beside(p.cell,other.cell):
                helper=other
                break
        p.down=p.down+dt if helper!=null else 0.
        if p.down>=RESCUE_TIME:
            fx(p.pos,"rescue",Color.WHITE,"",.52,Vector2.ZERO,p.peer)
            helper.saves+=1
            p.hp=ceili(p.max*.3)
            p.down=0.
            event("bell")
    if not alive:
        phase="defeat"
