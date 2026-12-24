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
const NAMES = ["용광로의 수호자 · 브론","달빛 나방 · 루네","빙화 여우 · 설아","별시계의 파수꾼 · 오르"]
const SPAWN=[Vector2i(2,2),Vector2i(8,2),Vector2i(3,3),Vector2i(7,3)]
const CENTER=Vector2(480,273)
const STEP=.265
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
var pack={"bag":[],"stats":[0,0,0,0,0,0],"turn":0,"round":0,"version":0}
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
    party[id]={"name":label,"role":role,"peer":id,"slot":party.size(),"bot_level":1}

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

func start(n):
    stage=clampi(n,0,3)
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
    pack.stats=Bag.stats(pack.bag)
    var life=roundi((7600+stage*550)*(1.+1.08*(party.size()-1)))
    boss={"pos":CENTER,"hp":life,"max":life,"stun":0.,"beat":0,"kind":0,"side":0,
        "elapsed":0.,"flash":0.,"song":0.,"slam":0.,"impact":[]}
    Mechanics.rest(boss,1.3)
    for p in party.values():
        var cell=SPAWN[p.slot]
        var hp=[146,112,105,120][p.role]
        p.merge({"energy":0.,"damage":0,"cell":cell,"pos":point(cell),"from":point(cell),"walk":0.,
            "hp":hp,"max":hp,"cd":[0.,0.,0.,0.],"roll":0.,"cast":0.,"flash":0.,"swing":0.,"cutin":0.,
            "moving":false,"aim":point(cell).direction_to(CENTER),"strike_aim":Vector2.RIGHT,
            "down":0.,"won":-1,"pips":0,"queued":Vector2i.ZERO,"previous":cell,"choices":[]},true)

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


func reward_phase():
    phase="bag"
    pack.round+=1
    pack.version+=1
    for p in party.values():
        p.choices=[]
        for family in 3:
            p.choices.append(family+3*rng.randi_range(0,3))
    next_turn()

func next_turn():
    for p in party.values():
        if p.won<0:
            pack.turn=p.peer
            timer=0.
            return
    pack.turn=0
    phase="victory"

# option 0..2 selects an offer. Higher indices reposition an existing piece.
func place(id,version,option,rotation,anchor,automatic=false):
    if phase!="bag" or id!=pack.turn or not party.has(id) or pack.version!=version:
        return false
    var p=party[id]
    var bag=pack.bag
    if option<0 or option>=bag.size()+3 or rotation<0 or rotation>3:
        return false
    var moving=option>=3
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
        p.won=item
        next_turn()
    pack.stats=Bag.stats(bag)
    pack.version+=1
    return true

func reward_step(dt):
    timer+=dt
    if not party.has(pack.turn):
        next_turn()
        return
    if pack.turn>=0 or timer<.82:
        return
    var p=party[pack.turn]
    var best=-INF
    var index=0
    for i in 3:
        var item=p.choices[i]
        var cells=Bag.best(pack.bag,item)
        if cells.is_empty():
            continue
        var score=Bag.links(pack.bag,Bag.pieces(pack.bag),item,cells).size()*10+GEARS[item][2]*.25-pack.stats[i]*.25
        if score>best:
            best=score
            index=i
    place(p.peer,pack.version,index,0,Vector2i.ZERO,true)

func shoot(p,count,power,skill=false):
    var origin=p.pos-Vector2(0,11)
    for i in count:
        var delay=.035*i
        var length=.22+origin.distance_to(CENTER)*.00047
        bullets.append([origin,p.peer,power,-delay,length,(i-(count-1)*.5)*14,skill,p.role])
    p.strike_aim=p.pos.direction_to(CENTER)
    if skill:
        p.cutin=1.35
        event("ult")
    else:
        p.swing=.17
        event(["blade","arrow","orb","bell"][p.role])

func arrive(p):
    p.pips=claimed.get(p.cell,zones[p.cell])
    claimed[p.cell]=p.pips
    shoot(p,p.pips,10)
    if boss.mode in ["rest","groggy"] or (boss.kind!=7 and not (stage==3 and boss.kind==2 or stage==1 and boss.kind==5)):
        zones[p.cell]=posmod(p.pips-1+rng.randi_range(1,5),6)+1

func skill(p):
    if p.energy<100:
        return
    p.energy=0.
    match p.role:
        0:
            shoot(p,1,240,true)
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+10./party.size())
        1: shoot(p,12,24,true)
        2: shoot(p,1,150+32*p.pips,true)
        3:
            shoot(p,1,125,true)
            boss.song=maxf(boss.song,6.)

func counter(p):
    if p.cd[1]>0:
        return
    p.cd[1]=COUNTER_COOLDOWN
    p.strike_aim=p.pos.direction_to(CENTER)
    p.cast=.34
    if boss.mode=="counter" and p.cell in boss.hazard:
        Mechanics.rest(boss,1.05)
        p.energy=minf(100,p.energy+8.)
        var label=p.name if p.name!="" else "P%d %s"%[p.slot+1,ROLES[p.role]]
        fx(p.pos,"counter_success",Color.WHITE,label,1.1)
        event("counter")

func advance_bullets(dt):
    for i in range(bullets.size()-1,-1,-1):
        var shot=bullets[i]
        shot[3]+=dt
        if shot[3]<shot[4]:
            continue
        bullets.remove_at(i)
        if not party.has(shot[1]) or boss.hp<=0:
            continue
        var p=party[shot[1]]
        var scale=1.+pack.stats[2 if shot[6] else 0]*.01
        if boss.mode=="groggy":
            scale*=1.8
        if boss.song>0:
            scale*=1.3
        var floor_hp=1 if boss.mode=="core" else 0
        var hit=mini(boss.hp-floor_hp,roundi(shot[2]*scale))
        boss.hp-=hit
        p.damage+=hit
        boss.flash=.07
        if not shot[6]:
            p.energy=minf(100,p.energy+1.25*(1.+pack.stats[1]*.01))
            if boss.mode!="groggy":
                boss.stun=minf(100,boss.stun+.066/party.size())
        fx(CENTER+(shot[0]-CENTER).normalized()*34,"hit",Color.WHITE,hit,.30,Vector2.ZERO,p.peer,shot[6])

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
    var parry=boss.mode=="counter" and p.cd[1]<=0 and (Grid.front(p.cell,boss.side) or boss.time>1.15)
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
                if zones.has(n) and not first.has(n):
                    first[n]=d if c==p.cell else first[c]
                    queue.append(n)
    var best=-1.
    for d in Grid.DIR:
        var c=p.cell+d
        if not zones.has(c) or (urgent or boss.mode=="counter") and c in boss.hazard:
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
        if p.energy>=100 and (p.role!=2 or p.pips>=4):
            buttons|=8
    if buttons&2 and not (p.moving and boss.mode=="counter" and p.cell not in boss.hazard and p.dest in boss.hazard and p.walk+dt>=STEP):
        counter(p)
        buttons&=~2
    if buttons&8:
        skill(p)
    if cmd[2] in Grid.DIR:
        p.queued=cmd[2]
    var duration=STEP+([.145,.055,.0][p.bot_level] if bot else 0.)
    if p.moving:
        p.walk+=dt
        var t=minf(1.,p.walk/duration)
        p.pos=p.from.lerp(point(p.dest),smoothstep(0.,1.,t))
        if t<.99999:
            return
        p.moving=false
        p.previous=p.cell
        p.cell=p.dest
        arrive(p)
        if buttons&2:
            counter(p)
    var dir=bot_direction(p) if bot else (cmd[0] if p.queued==Vector2i.ZERO else p.queued)
    p.queued=Vector2i.ZERO
    if dir in Grid.DIR and zones.has(p.cell+dir):
        p.moving=true
        p.walk=0.
        p.from=p.pos
        p.dest=p.cell+dir
        p.aim=Vector2(dir)

func step(dt,commands):
    if phase=="bag":
        reward_step(dt)
        return
    if phase=="clear":
        timer-=dt
        if timer<=0:
            reward_phase()
        return
    if phase!="battle":
        return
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
