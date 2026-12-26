extends RefCounted

const Grid=preload("res://attacks.gd")
const Mechanics=preload("res://boss_mechanics.gd")
const DIFFICULTY=["이지","노말","하드"]
const SHORT=["브론","루네","모라","베일","녹스"]
const BOSS_COUNT=5
const BOSS_HP=[8900,10500,11300,12000,12600]
const ROLES=["전사","궁수","마법사","서포터"]
const SKILLS=[
    ["파성 참격","근접 강화 · Z로 무력화"],
    ["유성 연사","장거리 강화 · Z로 연사"],
    ["별의 폭발","높은 눈금 강화 · Z로 복원"],
    ["새벽의 합창","동료와 함께 충전 · Z로 강화"]]
const NAMES = ["용광로의 수호자 · 브론","달빛 나방 · 루네","가시 정원의 모라","거울 기사 베일","주사위 사서 녹스"]
const SPAWN=[Vector2i(2,2),Vector2i(8,2),Vector2i(3,3),Vector2i(7,3)]
const CENTER=Vector2(480,273)
const MAX_HP=120
const SHOT_POWER=12
const STEP=.20
const GLIDE=STEP
const TRAVEL_TIME=1.12
const INPUT_BUFFER=2
const MAX_INPUT_BUFFER=6
var step_interval=STEP
var glide_duration=GLIDE
var buffer_slots=INPUT_BUFFER
var motion_curve=0
const CLEAR_TIME=1.15
const REPORT_TIME=1.0
const ROOM=Rect2i(0,0,12,3)
const LOOT_CELLS=[Vector2i(1,1),Vector2i(4,1),Vector2i(7,1),Vector2i(10,1)]
const LOOT_NAMES=["별빛 배지","영창의 구슬","반격의 고리","수호의 잎"]
const LOOT_DESCRIPTIONS=["시작 게이지 +10","적중 게이지 +0.15","카운터 재사용 -0.25초","최대 체력 +5"]
const LOOT_ICONS=[10,6,8,12]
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
var personal={}
var announcements=[]
var pattern_index=0
var core_index=0
var deck=[]
var rng=RandomNumberGenerator.new()

static func point(cell):
    return CENTER+Vector2(cell-Grid.CENTER)*Vector2(78,75)

func add_player(id,role,display_name=""):
    var label=display_name.strip_edges().replace("\n"," ").replace("\r"," ").left(20)
    party[id]={"name":label,"role":role,"peer":id,"slot":party.size(),"bot_level":1,"ready":id<0,"total":0,"counters":0,"rescues":0}
    reset_garden(party[id])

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

static func room_point(cell):
    return Vector2(56+48*cell.x,169+48*cell.y)*1.5

static func garden_spawn(slot):
    return Vector2i(1+3*slot,1)

static func shrine(cell):
    return floori(cell.x/3.) if cell.y==0 else -1

func reset_garden(p):
    p.cell=garden_spawn(p.slot)
    p.queued=[]
    p.pos=room_point(p.cell)
    p.walk=0.
    p.moving=false
    p.delay=0.
    p.face=1
    p.aim=Vector2.RIGHT

func garden_step(dt,commands):
    for p in party.values():
        var cmd=commands.get(p.peer,[Vector2i.ZERO,0,[]])
        if p.ready:
            p.queued.clear()
            cmd=[Vector2i.ZERO,0,[]]
        move_actor(p,dt,cmd)

func configure(id,role,ready):
    if phase!="lobby" or not party.has(id) or role<0 or role>=ROLES.size():
        return
    party[id].role=role
    party[id].ready=ready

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
        reset_garden(p)
        p.ready=false
        slot+=1

func start(n,difficulty=1):
    run={"round":run.round,"difficulty":clampi(difficulty,0,2),"first":clampi(n,0,BOSS_COUNT-1),"leg":0,"time":0.,"retries":0}
    for p in party.values():
        p.total=0
        p.counters=0
        p.rescues=0
        p.items=[0,0,0,0]
    enter_fight()

func retry():
    if phase!="defeat":
        return
    run.retries+=1
    enter_fight()

func vote(id,round_id,consent):
    if phase=="report" and timer<=.55 and round_id==run.round and party.has(id) and id>0:
        party[id].depart=consent

func unanimous():
    return not party.is_empty() and party.values().all(func(p):return p.depart)

func continue_raid():
    if phase!="report" or timer>0 or not unanimous():
        return
    if run.leg+1>=BOSS_COUNT:
        phase="victory"
        return
    run.time+=clock
    run.leg+=1
    for p in party.values():
        p.total+=p.damage
        p.counters+=p.blocks
        p.rescues+=p.saves
    var start_positions={}
    for p in party.values():
        start_positions[p.peer]=p.pos
    var previous=stage
    enter_fight(true)
    run.departure=start_positions
    run.previous=previous

func enter_fight(travelling=false):
    stage=(run.first+run.leg)%BOSS_COUNT
    run.round+=1
    run.holes=[]
    run.rolling={}
    run.loot=[]
    run.awards={}
    run.refresh=6.
    phase="travel" if travelling else "battle"
    timer=TRAVEL_TIME if travelling else 0.
    clock=0.
    pattern_index=0
    core_index=0
    deck.clear()
    zones.clear()
    bullets.clear()
    effects.clear()
    clear_audio()
    if not travelling:
        event("roll")
    for c in Grid.tiles(stage):
        zones[c]=rng.randi_range(1,6)
        run.rolling[c]=.52+.014*(c.x+c.y)
    var life=roundi((BOSS_HP[stage])*(1.+1.08*(party.size()-1))*[.8,1.,1.17][run.difficulty])
    boss={"cell":Grid.CENTER,"cracks":[],"pos":CENTER,"hp":life,"max":life,"stun":0.,"beat":0,"kind":0,"side":0,
        "elapsed":0.,"flash":0.,"song":0.,"slam":0.,"impact":[],"roots":[],"ward":false,"pads":[],"goals":{},"pairs":[],"faces":{},"marked":[]}
    Mechanics.rest(boss,1.3)
    for p in party.values():
        var cell=SPAWN[p.slot]
        if not zones.has(cell):
            cell=Mechanics.nearest(zones.keys(),cell)
        var items=p.get("items",[0,0,0,0])
        var max_hp=MAX_HP+5*items[3]
        p.erase("pick")
        p.erase("depart")
        p.merge({"energy":10.*items[0],"damage":0,"blocks":0,"saves":0,"delay":0.,"cell":cell,"pos":point(cell),"from":point(cell),"walk":0.,
            "hp":max_hp,"max":max_hp,"cd":[0.,0.,0.,0.],"roll":0.,"cast":0.,"flash":0.,"cutin":0.,
            "moving":false,"aim":point(cell).direction_to(CENTER),"face":1 if cell.x<Grid.CENTER.x else -1,
            "down":0.,"pips":0,"queued":[],"previous":cell,"spent_dice":0},true)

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

func clear_audio():
    events.clear()
    personal.clear()
    announcements.clear()

func private_sound(peer,kind):
    if peer<=0:
        return
    if not personal.has(peer):
        personal[peer]=[]
    if kind not in personal[peer]:
        personal[peer].append(kind)

func event(kind):
    if not events.has(kind):
        events.append(kind)


const SKILL_INFO=[
    ["2칸 이내 기본 탄 피해 15","짧은 탄도와 무력화 강타"],
    ["5칸 이상 기본 탄 피해 15","빠른 탄속과 18발 연사"],
    ["4 이상 눈금은 기본 탄 강화","Z를 쓰면 주변 소모 칸 복원"],
    ["동료 곁에서 적중 충전량 증가","Z로 6초간 파티 피해 +8%"]]
const CAST_SOUND=["ult","volley","nova","chorus"]

func chase(cell,goal):
    var best=cell
    for d in Grid.DIR:
        var c=cell+d
        if can_enter(c) and not party.values().any(func(p):return p.cell==c) and c.distance_squared_to(goal)<best.distance_squared_to(goal):
            best=c
    return best

func can_enter(c):
    if phase=="lobby":
        return ROOM.has_point(c)
    return zones.has(c) and boss.cell!=c

func fracture():
    for c in boss.cracks:
        if not zones.erase(c):
            continue
        run.rolling.erase(c)
        run.holes.append(c)
        for p in party.values():
            if p.cell==c and p.hp>0:
                p.hp=0
                p.down=0.
                p.moving=false
                p.pos=point(c)
                private_sound(p.peer,"hurt")
    boss.cracks=[]

# The roll is shared. A per-player mask tracks which faces they have used.
static func die_bit(c:Vector2i) -> int:
    return 1 << (c.y*Grid.AREA.size.x+c.x)

func die_available(p,cell) -> int:
    if (p.spent_dice & die_bit(cell))!=0:
        return 0
    return zones.get(cell,0)

func pattern_face(cell) -> int:
    for p in party.values():
        if p.hp>0 and die_available(p,cell)>0:
            return zones[cell]
    return 0

func set_die(c,value):
    zones[c]=value
    var bit=die_bit(c)
    for p in party.values():
        p.spent_dice&=~bit
    run.rolling[c]=.52+.014*(c.x+c.y)
    event("roll")

func restore():
    for c in run.holes:
        zones[c]=0
    run.holes=[]
    var used_mask=0
    for p in party.values():
        used_mask|=p.spent_dice
    for c in zones:
        if zones[c]==0 or (used_mask & die_bit(c))!=0:
            set_die(c,rng.randi_range(1,6))
    run.refresh=6.

func shoot(p,count,power,skill=false):
    var origin=point(p.cell)-Vector2(0,11)
    var enemy=boss
    for i in count:
        var delay=(.022 if p.role==1 else .035)*i
        var length=.22+origin.distance_to(enemy.pos)*.00047
        if not skill and p.role in [0,1]:
            length*=.62 if p.role==0 else .77
        bullets.append([origin,p.peer,power,-delay,length,(i-(count-1)*.5)*14,skill,p.role,enemy.pos,p.pips,origin,origin])
    if skill:
        p.cutin=1.35
        private_sound(p.peer,CAST_SOUND[p.role])
    else:
        private_sound(p.peer,"orb")

func arrive(p):
    p.pips=die_available(p,p.cell)
    p.spent_dice|=die_bit(p.cell)
    var power=SHOT_POWER
    var distance=Grid.distance(p.cell,boss.cell)
    match p.role:
        0: power=15 if distance<=2 else 11
        1: power=15 if distance>=5 else 11
        2: power=13 if p.pips>=4 else 10
    shoot(p,maxi(1,p.pips),power)

func skill(p):
    if p.energy<100:
        return
    p.energy=0.
    match p.role:
        0:
            shoot(p,1,350,true)
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+20./party.size())
        1: shoot(p,18,19,true)
        2:
            shoot(p,1,300,true)
            for c in zones:
                if beside(p.cell,c) and die_available(p,c)==0:
                    set_die(c,rng.randi_range(1,6))
        3:
            shoot(p,1,275,true)
            boss.song=maxf(boss.song,6.)

func counter(p):
    if p.cd[1]>0:
        return
    p.cd[1]=maxf(2.,COUNTER_COOLDOWN-.25*p.get("items",[0,0,0,0])[2])
    p.cast=.34
    if boss.mode=="counter" and p.cell in boss.hazard:
        Mechanics.rest(boss,1.05)
        restore()
        p.blocks+=1
        p.energy=minf(100,p.energy+8.)
        var label=p.name if p.name!="" else "P%d %s"%[p.slot+1,ROLES[p.role]]
        fx(p.pos,"counter_success",Color.WHITE,label,1.1)
        fx(p.pos,"guard",Color.WHITE,"",.36,Vector2.ZERO,p.peer)
        fx(boss.pos,"shatter",Color.WHITE,"",.44,p.pos,p.peer)
        announcements.append(["counter",p.peer])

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
            scale*=1.08
        if enemy.ward:
            var from_boss=shot[0]-point(enemy.cell)
            if from_boss.dot(Vector2(Grid.DIR[enemy.side]))>0.:
                scale*=.35
        var floor_hp=0
        if boss.mode=="core":
            floor_hp=1
        elif core_index<Mechanics.HEALTH_GATES.size():
            floor_hp=ceili(boss.max*Mechanics.HEALTH_GATES[core_index])
        var hit=clampi(roundi(shot[2]*scale),0,maxi(0,enemy.hp-floor_hp))
        boss.hp-=hit
        p.damage+=hit
        if hit>0:
            private_sound(p.peer,"hit")
        boss.flash=.07
        if not shot[6]:
            var charge=1.25+.15*p.get("items",[0,0,0,0])[1]
            if p.role==3 and (party.size()==1 or party.values().any(func(ally):return ally!=p and ally.hp>0 and Grid.distance(p.cell,ally.cell)<=2)):
                charge+=.19
            p.energy=minf(100,p.energy+charge)
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+.066/party.size())
        var contact=enemy.pos+(shot[0]-enemy.pos).normalized()*24
        fx(contact,"hit",Color.WHITE,"",.24,Vector2.ZERO,p.peer,shot[6])
        if hit>0 and p.peer>0:
            damage_popup(contact,hit,p.peer,shot[6])

func damage_popup(contact,amount,peer_id,strong):
    # A salvo's rapid hits share one counter instead of drawing six overlapping labels.
    for i in range(effects.size()-1,-1,-1):
        var popup=effects[i]
        if popup[1]=="damage" and popup[8]==peer_id and popup[7]==strong and popup[5]-popup[4]<.14:
            popup[3]+=amount
            return
    fx(contact,"damage",Color.WHITE,amount,.57,Vector2.ZERO,peer_id,strong)

func beside(a,b):
    return abs(a.x-b.x)+abs(a.y-b.y)<=1

func route_to(cell,target):
    if cell==target:
        return Vector2i.ZERO
    var queue=[cell]
    var visited={cell:Vector2i.ZERO}
    for src in queue:
        for dir in Grid.DIR:
            var next=src+dir
            if visited.has(next) or not can_enter(next):
                continue
            visited[next]=dir if src==cell else visited[src]
            if next==target:
                return visited[next]
            queue.append(next)
    return Vector2i.ZERO

func bot_direction(p):
    var rescue=null
    var taken=[]
    for other in party.values():
        if other.hp<=0:
            if rescue==null or p.cell.distance_squared_to(other.cell)<p.cell.distance_squared_to(rescue):
                rescue=other.cell
        elif p!=other:
            taken.append(other.cell)
    var urgent=boss.mode in ["wind","core"] and boss.time<[.89,1.25,2.0][p.bot_level]
    var parry=boss.mode=="counter" and p.cd[1]<=0 and (p.cell in boss.hazard or boss.time>1.15)
    var avoid=(urgent or (boss.mode=="counter" and not parry)) and p.cell in boss.hazard
    var goal=Vector2i.ZERO
    if boss.mode=="core" and boss.goals.has(p.peer):
        var objective=boss.goals[p.peer]
        if Grid.distance(p.cell,objective)<=int(stage in [2,3]) and not avoid:
            return goal
        var route=route_to(p.cell,objective)
        if route!=Vector2i.ZERO and (boss.time>p.delay+.24 or p.cell+route not in boss.hazard):
            return route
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
        var score=die_available(p,c)+rng.randf_range(0.,[5.,2.,.35][p.bot_level])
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
    for key in ["flash","cast","cutin"]:
        p[key]=maxf(0,p[key]-dt)
    if p.hp<=0:
        p.moving=false
        p.walk=0.
        p.pos=point(p.cell)
        p.queued.clear()
        return
    var bot=p.peer<0
    var buttons=cmd[1]
    if bot:
        buttons=0
        if phase=="battle" and boss.mode=="counter" and p.cell in boss.hazard and boss.time<[.39,.68,1.0][p.bot_level]:
            buttons|=2
        if phase=="battle" and p.energy>=100:
            buttons|=8
    move_actor(p,dt,cmd)
    if phase=="battle" and buttons&2:
        counter(p)
    if phase=="battle" and buttons&8:
        skill(p)
    if phase=="loot":
        var option=selectable_loot(p.cell)
        if bot and option==run.loot[p.slot].id:
            p.pick=option
        elif not bot and buttons&4 and option>=0:
            p.pick=-1 if p.pick==option else option
            private_sound(p.peer,"select")

func move_actor(p,dt,cmd):
    var bot=p.peer<0 and phase!="lobby"
    p.delay=maxf(0,p.delay-dt)
    if not bot:
        var presses=cmd[2] if cmd[2] is Array else [cmd[2]]
        for dir in presses:
            if dir in Grid.DIR:
                if buffer_slots==0 and p.delay>0.0001:
                    continue
                if p.queued.size()>=maxi(1,buffer_slots):
                    p.queued.pop_back()
                p.queued.append(dir)
    if p.delay<=.0001:
        var dir=bot_move(p) if bot else cmd[0]
        while not bot and not p.queued.is_empty():
            var next=p.queued.pop_front()
            if can_enter(p.cell+next):
                dir=next
                break
        if dir in Grid.DIR and can_enter(p.cell+dir):
            p.previous=p.cell
            p.cell+=dir
            p.delay=step_interval if not bot else [.30,.22,.18][p.bot_level]
            p.moving=true
            p.walk=0.
            p.from=p.pos
            if phase=="battle":
                arrive(p)
            p.aim=Vector2(dir)
    if p.moving:
        p.walk+=dt
        var duration=GLIDE if bot else glide_duration
        var t=clampf(p.walk/duration,0.,1.)
        if not bot:
            match motion_curve:
                1: t=smoothstep(0.,1.,t)
                2: t=1.-pow(1.-t,2.)
        var target=point(p.cell) if phase=="battle" else room_point(p.cell)
        p.pos=p.from.lerp(target,t)
        p.moving=p.walk<duration
    # Follow the visible boss, including when only the boss moves.
    # Keep the last side on vertical alignment, ignoring subpixel lerp noise.
    var dx=(boss.pos.x-p.pos.x) if phase=="battle" else p.aim.x
    if absf(dx)>.5:
        p.face=signi(roundi(dx))

func selectable_loot(cell):
    for item in run.loot:
        var d=(cell-item.cell).abs()
        if maxi(d.x,d.y)==1:
            return item.id
    return -1

func bot_move(p):
    if phase=="battle":
        return bot_direction(p)
    if phase=="report":
        return Vector2i.ZERO
    if run.loot.is_empty():
        return Vector2i.ZERO
    var target=run.loot[p.slot%run.loot.size()].cell
    if selectable_loot(p.cell)==run.loot[p.slot].id:
        return Vector2i.ZERO
    var choices=[]
    for direction in Grid.DIR:
        var cell=target+direction
        if can_enter(cell):
            choices.append(cell)
    return route_to(p.cell,Mechanics.nearest(choices,p.cell)) if not choices.is_empty() else Vector2i.ZERO

func reveal_loot():
    phase="loot"
    timer=0.
    boss.cell=Vector2i(-1,-1)
    Mechanics.rest(boss,0.)
    boss.impact=[]
    boss.slam=0.
    run.holes=[]
    run.loot=[]
    run.awards={}
    zones.clear()
    for x in ROOM.size.x:
        for y in ROOM.size.y:
            var c=Vector2i(x,y)
            if c not in LOOT_CELLS:
                zones[c]=0
    for i in LOOT_CELLS.size():
        run.loot.append({"id":(stage+i)%LOOT_NAMES.size(),"cell":LOOT_CELLS[i]})
    for p in party.values():
        p.pick=-1
        p.cast=0.
        p.cutin=0.
        p.flash=0.
        p.cell=Mechanics.nearest(zones.keys(),Vector2i(p.cell.x,clampi(p.cell.y-1,0,2)))
        p.from=p.pos
        p.walk=0.
        p.moving=true
        p.hp=maxi(1,p.hp)
        p.queued.clear()
        p.delay=0.

func award_loot():
    var remaining=run.loot.map(func(item):return item.id)
    var waiting=party.keys()
    for item in run.loot:
        var votes=waiting.filter(func(id):return party[id].pick==item.id)
        if not votes.is_empty():
            var winner=votes[rng.randi_range(0,votes.size()-1)]
            run.awards[winner]=item.id
            remaining.erase(item.id)
            waiting.erase(winner)
    for id in waiting:
        if remaining.is_empty():
            break
        run.awards[id]=remaining.pop_at(rng.randi_range(0,remaining.size()-1))
    for id in run.awards:
        var actor=party[id]
        actor.items[run.awards[id]]+=1
        actor.depart=id<0
        actor.queued.clear()
    for c in LOOT_CELLS:
        zones[c]=0
    event("select")
    phase="report"
    timer=REPORT_TIME

func step(dt,commands):
    if phase=="lobby":
        garden_step(dt,commands)
        return
    if phase=="loot":
        for p in party.values():
            player_step(p,dt,commands.get(p.peer,[Vector2i.ZERO,0,[]]))
        timer=minf(1.,timer+dt)
        if party.values().all(func(p):return p.pick>=0):
            award_loot()
        return
    if phase=="report":
        for p in party.values():
            player_step(p,dt,commands.get(p.peer,[Vector2i.ZERO,0,[]]))
        timer=maxf(0.,timer-dt)
        if timer<=0. and unanimous():
            continue_raid()
        return
    if phase=="travel":
        timer-=dt
        if timer<=0.:
            run.erase("departure")
            run.erase("previous")
            phase="battle"
            event("roll")
        return
    if phase=="clear":
        timer-=dt
        if timer<=0:
            bullets.clear()
            effects.clear()
            run.rolling.clear()
            reveal_loot()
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
    for key in ["song","flash","slam"]:
        boss[key]=maxf(0,boss[key]-dt)
    for i in range(effects.size()-1,-1,-1):
        effects[i][4]-=dt
        if effects[i][4]<=0:
            effects.remove_at(i)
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
            if not zones.has(p.cell):
                p.cell=helper.cell
                p.pos=point(p.cell)
                p.from=p.pos
            p.hp=ceili(p.max*.3)
            p.down=0.
            event("bell")
    if not alive:
        phase="defeat"
