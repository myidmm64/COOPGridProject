extends RefCounted

const Grid=preload("res://attacks.gd")
const Mechanics=preload("res://boss_mechanics.gd")
const Bag=preload("res://team_bag.gd")
const GEARS=Bag.ITEMS
const ROLES=["전사","궁수","마법사","서포터"]
const SKILLS=[
    ["파성 참격","강타와 추가 무력화"],
    ["유성 연사","고속 화살 12발 발사"],
    ["별의 폭발","밟았던 마지막 눈금만큼 증폭"],
    ["새벽의 합창","강타 후 6초간 팀 피해 +30%"]]
const NAMES = ["용광로의 수호자 · 브론","달빛 나방 · 루네"]
const SPAWN=[Vector2i(2,2),Vector2i(8,2),Vector2i(3,3),Vector2i(7,3)]
const CENTER=Vector2(480,273)
const STEP=.20
const GLIDE=.145
const Encounters=preload("res://encounters.gd")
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
var pack={"round":0}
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
    party[id]={"name":label,"role":role,"peer":id,"slot":party.size(),"bot_level":1,"gold":0,"xp":0,"level":1,"bag":[],"stats":[0,0,0,0,0,0],"version":0}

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

func start(n,raid_only=false):
    stage=clampi(n,0,1)
    pack={"round":pack.round+1,"wave":0,"mobs":[],"farm":not raid_only,"holes":[],"rolling":{},"refresh":6.}
    phase="battle"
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
        pack.rolling[c]=.52+.014*(c.x+c.y)
    var life=roundi((11200+stage*2600)*(1.+1.08*(party.size()-1)))
    boss={"cell":Grid.CENTER,"cracks":[],"pos":CENTER,"hp":life,"max":life,"stun":0.,"beat":0,"kind":0,"side":0,
        "elapsed":0.,"flash":0.,"song":0.,"slam":0.,"impact":[]}
    Mechanics.rest(boss,1.3)
    for p in party.values():
        var cell=SPAWN[p.slot]
        var hp=[146,112,105,120][p.role]
        p.merge({"energy":0.,"damage":0,"shots":0,"notice":0.,"delay":0.,"cell":cell,"pos":point(cell),"from":point(cell),"walk":0.,
            "hp":hp,"max":hp,"cd":[0.,0.,0.,0.],"roll":0.,"cast":0.,"flash":0.,"swing":0.,"cutin":0.,
            "moving":false,"aim":point(cell).direction_to(CENTER),"strike_aim":Vector2.RIGHT,
            "down":0.,"won":-1,"pips":0,"queued":Vector2i.ZERO,"previous":cell,"choices":[]},true)

    if pack.farm:
        wave()
    else:
        for p in party.values():
            p.ready=false

func state():
    return [stage, phase, party, boss, bullets, zones, effects, pack, timer, clock]

func read_state(s):
    stage = s[0]
    phase = s[1]
    party = s[2]
    boss = s[3]
    bullets = s[4]
    zones = s[5]
    effects = s[6]
    pack = s[7]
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
    ["근접 탄 피해 +40%","참격 시 무력화 2배"],
    ["세 번째 탄 피해 2배","연사 화살 6발 추가"],
    ["빈칸 탄 충전량 3배","폭발 시 주변 빈칸 복원"],
    ["카운터 시 합창 3초","합창 지속 시간 +3초"]]
const PRICES=[35,40,45]
func chase(cell,goal):
    var best=cell
    for d in Grid.DIR:
        var c=cell+d
        if can_enter(c) and not party.values().any(func(p):return p.cell==c) and c.distance_squared_to(goal)<best.distance_squared_to(goal) and not party.values().any(func(p):return not Grid.DIR.any(func(step_dir):return p.cell+step_dir!=c and can_enter(p.cell+step_dir))):
            best=c
    return best

func can_enter(c):
    if not zones.has(c) or (not pack.farm and boss.cell==c):
        return false
    for mob in pack.mobs:
        if mob.hp>0 and mob.cell==c:
            return false
    return true

func fracture():
    for c in boss.cracks:
        if c==boss.cell or pack.holes.size()>=7:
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
            pack.holes.append(c)
    boss.cracks=[]

func restore():
    for c in pack.holes:
        zones[c]=0
    pack.holes=[]
    for c in zones:
        if zones[c]==0:
            zones[c]=rng.randi_range(1,6)
            pack.rolling[c]=.52+.014*(c.x+c.y)
    pack.refresh=6.

func wave():
    pack.wave+=1
    pack.mobs=[]
    bullets.clear()
    restore()
    Mechanics.rest(boss,1.)
    Encounters.spawn(self)

func target(at):
    var best=boss
    var dist=INF
    for mob in pack.mobs:
        if mob.hp>0 and at.distance_squared_to(mob.pos)<dist:
            dist=at.distance_squared_to(mob.pos)
            best=mob
    return best

func loot():
    for p in party.values():
        p.gold+=12
        p.xp+=10
        if p.xp>=30:
            p.xp-=30
            p.level+=1
            p.notice=2.
            event("bell")

func reward_phase():
    phase="bag"
    timer=0.
    for p in party.values():
        p.ready=false
        p.version+=1
        p.choices=[]
        p.sold=[]
        for family in 3:
            p.choices.append(family+3*rng.randi_range(0,3))

func place(id,version,option,rotation,anchor,automatic=false):
    if phase!="bag" or not party.has(id):
        return false
    var p=party[id]
    if p.version!=version or p.ready:
        return false
    if option==-1:
        p.ready=true
        p.version+=1
        return true
    var bag=p.bag
    if option<0 or option>=bag.size()+3 or rotation<0 or rotation>3:
        return false
    var moving=option>=3
    if not moving and (p.gold<PRICES[option] or option in p.sold):
        return false
    var item=bag[option-3].item if moving else p.choices[option]
    var cells=[]
    if automatic:
        if moving:
            return false
        var plan=Bag.plan(bag,item)
        cells=plan.cells
        for index in plan.retire:
            bag.remove_at(index)
    else:
        if not Rect2i(Vector2i.ZERO,Bag.SIZE).has_point(anchor):
            return false
        cells=Bag.footprint(item,rotation,anchor)
        if Bag.links(bag,Bag.pieces(bag,option-3),item,cells)==null:
            return false
    if moving:
        bag[option-3].cells=cells
    else:
        bag.append({"cells":cells,"item":item,"slot":p.slot})
        p.gold-=PRICES[option]
        p.sold.append(option)
        p.won=item
    p.stats=Bag.stats(bag)
    p.version+=1
    return true

func reward_step(dt):
    timer+=dt
    for p in party.values():
        if not p.ready and p.peer<0 and timer>.4:
            for i in 3:
                place(p.peer,p.version,(i+p.slot)%3,0,Vector2i.ZERO,true)
            p.ready=true
    if party.values().all(func(p):return p.ready):
        start(stage,true)

func shoot(p,count,power,skill=false):
    var origin=point(p.cell)-Vector2(0,11)
    var enemy=target(origin)
    for i in count:
        var delay=.035*i
        var length=.22+origin.distance_to(enemy.pos)*.00047
        var amount=power
        if not skill:
            p.shots+=1
            if p.level>=2 and p.role==0 and beside(p.cell,enemy.cell):
                amount*=1.4
            if p.level>=2 and p.role==1 and p.shots%3==0:
                amount*=2
        bullets.append([origin,p.peer,amount,-delay,length,(i-(count-1)*.5)*14,skill,p.role,enemy.pos,p.pips,origin,origin,enemy.get("index",-1)])
    p.strike_aim=p.pos.direction_to(target(p.pos).pos)
    if skill:
        p.cutin=1.35
        event("ult")
    else:
        p.swing=.17
        event(["blade","arrow","orb","bell"][p.role])

func arrive(p):
    p.pips=claimed.get(p.cell,zones[p.cell])
    claimed[p.cell]=p.pips
    shoot(p,maxi(1,p.pips),10)
    zones[p.cell]=0
    pack.rolling.erase(p.cell)

func skill(p):
    if p.energy<100:
        return
    p.energy=0.
    match p.role:
        0:
            shoot(p,1,240,true)
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+(20. if p.level>=4 else 10.)/party.size())
        1: shoot(p,18 if p.level>=4 else 12,24,true)
        2:
            shoot(p,1,150+32*maxi(1,p.pips),true)
            if p.level>=4:
                for c in zones:
                    if beside(p.cell,c) and not zones[c]:
                        zones[c]=rng.randi_range(1,6)
                        pack.rolling[c]=.52+.014*(c.x+c.y)
        3:
            shoot(p,1,125,true)
            boss.song=maxf(boss.song,9. if p.level>=4 else 6.)

func counter(p):
    if p.cd[1]>0:
        return
    p.cd[1]=COUNTER_COOLDOWN
    p.strike_aim=p.pos.direction_to(target(p.pos).pos)
    p.cast=.34
    if boss.mode=="counter" and p.cell in boss.hazard:
        Mechanics.rest(boss,1.05)
        restore()
        if p.role==3 and p.level>=2:
            boss.song=maxf(boss.song,3.)
        p.energy=minf(100,p.energy+8.)
        var label=p.name if p.name!="" else "P%d %s"%[p.slot+1,ROLES[p.role]]
        fx(p.pos,"counter_success",Color.WHITE,label,1.1)
        event("counter")

func advance_bullets(dt):
    for i in range(bullets.size()-1,-1,-1):
        var shot=bullets[i]
        var enemy=boss if shot[12]<0 else pack.mobs[shot[12]]
        if enemy.hp<=0 and boss.hp>0:
            enemy=target(shot[10])
            shot[12]=enemy.get("index",-1)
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
        var scale=1.+.06*(p.level-1)+p.stats[2 if shot[6] else 0]*.01
        if boss.mode=="groggy":
            scale*=1.8
        if boss.song>0:
            scale*=1.3
        var floor_hp=1 if boss.mode=="core" else 0
        var hit=mini(enemy.hp-floor_hp,roundi(shot[2]*scale))
        boss.hp-=hit
        if pack.farm:
            enemy.hp-=hit
            if enemy.hp==0:
                loot()
                if boss.mode=="wind":
                    boss.hazard=boss.hazard.filter(func(c):return pack.mobs.any(func(m):return m.hp>0 and c in m.marks))
        p.damage+=hit
        boss.flash=.07
        if not shot[6]:
            p.energy=minf(100,p.energy+1.25*(1.+p.stats[1]*.01+.03*(p.level-1))*(3 if p.role==2 and p.level>=2 and shot[9]==0 else 1))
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
    p.notice=maxf(0,p.notice-dt)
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
            p.aim=Vector2(dir)
            arrive(p)
    if buttons&2:
        counter(p)
    if buttons&8:
        skill(p)
    if p.moving:
        p.walk+=dt
        p.pos=p.from.lerp(point(p.cell),smoothstep(0.,GLIDE,p.walk))
        p.moving=p.walk<GLIDE

func step(dt,commands):
    if phase=="bag":
        reward_step(dt)
        return
    if phase=="clear":
        timer-=dt
        if timer<=0:
            phase="victory"
        return
    if phase!="battle":
        return
    pack.refresh-=dt
    if pack.refresh<=0:
        restore()
    for c in pack.rolling.keys():
        pack.rolling[c]-=dt
        if pack.rolling[c]<=0:
            pack.rolling.erase(c)
    for actor in pack.mobs+[boss]:
        actor.pos=actor.pos.lerp(point(actor.cell),minf(1.,dt*14))
    clock+=dt
    boss.elapsed=clock
    for key in ["song","flash","slam"]:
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
        if pack.farm:
            if pack.wave<3:
                wave()
            else:
                reward_phase()
            return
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
        var helped=false
        for other in party.values():
            if other.hp>0 and beside(p.cell,other.cell):
                helped=true
                break
        p.down=p.down+dt if helped else 0.
        if p.down>=RESCUE_TIME:
            p.hp=ceili(p.max*.3)
            p.down=0.
            event("bell")
    if not alive:
        phase="defeat"
