extends RefCounted

# Only the host advances combat. Every position is in the 960 x 540 arena.
const ROLES = ["전사", "궁수", "마법사", "서포터"]
const SKILLS = [
    ["쌍검 베기", "교차 반격", "회전 베기", "연속 참격", "별빛 난무", "주변을 베고 무력화 9", "세 번째 평타 피해 +60%", "쌍단검으로 연속 참격"],
    ["연속 사격", "관통 화살", "일제 사격", "매의 눈", "별비", "부채꼴로 화살 7발 발사", "네 번째 화살 피해 2배", "적을 추적하는 별화살 18발"],
    ["마력탄", "서리 창", "유성 낙하", "마력 순환", "초신성", "조준 지점에 운석을 떨어뜨려요", "일반 공격 적중 시 특수기 0.5초 단축", "대폭발로 적을 강타하고 무력화"],
    ["섬광탄", "빛의 종", "진격의 노래", "별빛 낙인", "새벽의 합창", "8초간 파티 피해 +22%", "평타 적중 시 4초간 받는 피해 +8%", "10초간 파티 피해 +35% · 빛의 일격"]
]
const NAMES = ["고목의 파수꾼 · 브론","달빛 나방 · 루네","빙화 여우 · 설아","시간의 눈 · 오르"]
const GUIDE=["기둥 뒤 초록 영역으로","빛나는 등불로 이동","내 번호의 얼음꽃으로","금빛 시곗바늘 따라 이동"]
const BOSS_HIT_RADIUS=40.0
const DODGE_COOLDOWN=7.0
const COUNTER_COOLDOWN=5.0
const COUNTER_REACH=160.0
const COUNTER_AIM_DOT=.88
const BOT_REACTION=[.24,.09,.035]
const PROJECTILE_LIFT=Vector2(0,-29)
const RESCUE_RANGE=54
const RESCUE_TIME=2.4
const GEARS = [
    ["태양의 송곳니","공격력 +24%"],["수정 열매","평타 피해 +30%"],["바람 깃털","이동 속도 +18%"],
    ["달의 나침반","궁극기 충전 +40%"],["폭풍 반지","일반 공격 속도 +25%"],["별빛 향유","정면 피해 +25%"],
    ["거인의 망치","무력화 기여 +55%"],["여우 장화","회피 이동 거리 +20%"],["모래시계","특수기 재사용 25% 단축"],
    ["그림자 비늘","후방 피해 +45%"],["푸른 별","카운터 피해 +40%"],["사슴 뿔","궁극기 피해 +40%"]
]
const SPAWN = [Vector2(321,280),Vector2(662,299),Vector2(395,392),Vector2(566,395)]
const CENTER = Vector2(480,290)
const CLEAR_TIME = 2.9
const VOTE_LOCK = 0.8
const MINT = Color("88d8c4")
const GOLD = Color("efc689")
const BLUE = Color("85c7ef")
const RED = Color("ee8190")
var stage = 0
var phase = "lobby"
var party = {}
var boss = {}
var bullets = []
var zones = []
var effects = []
var offers = []
var timer = 0.0
var clock = 0.0
var events = []
const Attacks=preload("res://attacks.gd")
var pattern_index = 0
var deck=[]
var last_attack=""
var core_index = 0
var rng = RandomNumberGenerator.new()

func add_player(id, role, display_name=""):
    var name=display_name.strip_edges().replace("\r"," ").replace("\n"," ").replace("\t"," ").left(24)
    party[id] = {"name":name, "role":role, "peer":id, "slot":party.size(), "gear":[], "vote":-1, "won":-1, "energy":0.0}

func count_item(p, item):
    return p.gear.count(item)

func start(n):
    stage = clampi(n,0,3)
    phase = "battle"
    clock = 0
    pattern_index = 0
    deck.clear()
    last_attack=""
    core_index = 0
    zones.clear()
    bullets.clear()
    effects.clear()
    events.clear()
    var hp = roundf(13900 * (1.0 + (party.size()-1)*1.45))
    boss = {"pos":CENTER,"dir":Vector2.LEFT,"hp":hp,"max":hp,"stun":0.0,
        "mode":"rest","time":1.05,"length":1.05,"flash":0.0,"flash_owner":0,"target":Vector2.ZERO,
        "beat":0,"angle":0.0,"turn":1,"strikes":[],"core":[],"mark":0.0,"song":0.0,"chorus":0.0,"edge":0,"elapsed":0.0,"seq":0}
    var i = 0
    for id in party:
        var p = party[id]
        var life = [146,112,105,120][p.role]
        p.merge({"damage":0,"energy":0.0,"pos":SPAWN[i],"slot":i,"hp":life,"max":life,"aim":Vector2.RIGHT,
            "cd":[0.0,0.0,0.0,0.0],"roll":0.0,"roll_dir":Vector2.ZERO,
            "inv":0.0,"flash":0.0,"swing":0.0,
            "bot_wait":0.0,"bot_cmd":[],"bot_core_seq":-1,"bot_core_goal":Vector2.ZERO,"cast":0.0,"strike_aim":Vector2.RIGHT,"cutin":0.0,"moving":false,"hits":0,"down":0.0,"barrage":0,"volley":0.0,
            "vote":-1,"won":-1},true)
        i += 1

func state():
    return [stage, phase, party, boss, bullets, zones, effects, offers, timer, clock]

func read_state(s):
    stage = s[0]
    phase = s[1]
    party = s[2]
    boss = s[3]
    bullets = s[4]
    zones = s[5]
    effects = s[6]
    offers = s[7]
    timer = s[8]
    clock = s[9]

func fx(pos, kind, tint, value="", life=0.43, end=Vector2.ZERO, owner=0, spread=0.0):
    effects.append([pos,kind,tint,value,life,life,end,spread,owner])
    if effects.size()>48:
        effects.pop_front()

func event(kind):
    if not events.has(kind):
        events.append(kind)

func skill_mode(mode, seconds):
    if not Attacks.NAMES.has(mode):
        boss.strikes.clear()
    boss.mode = mode
    boss.time = seconds
    boss.length = seconds
    boss.seq += 1

func field():
    var margin=Vector2(36+boss.edge,150+boss.edge*.24)
    return Rect2(margin,Vector2(960,580)-2*margin)

func clamp_field(v):
    var area=field()
    return v.clamp(area.position,area.end)

func boss_limit(v):
    var area=field().grow(-20)
    return v.clamp(area.position,area.end)

func direction(p):
    return (p.pos-boss.pos).normalized().dot(boss.dir)

func energy(p, amount):
    p.energy = minf(100,p.energy+amount*(1+.4*count_item(p,3)))

func stagger(p, amount):
    if boss.mode != "groggy":
        boss.stun = minf(100,boss.stun + amount*(1+.55*count_item(p,6))/(1+.32*(party.size()-1)))

func damage(p, amount, basic=false):
    var back = direction(p) < -0.52
    var hit = amount * (1+.24*count_item(p,0))
    if direction(p)>.52:
        hit*=1+.25*count_item(p,5)
    if boss.mark>0:
        hit*=1.08
    if boss.song>0:
        hit*=1.22
    if boss.chorus>0:
        hit*=1.35
    if back:
        hit *= 1.3+.45*count_item(p,9)
    if boss.mode=="groggy":
        hit *= 1.8
    if boss.mode=="core":
        return
    if basic:
        p.hits += 1
        hit*=1+.3*count_item(p,1)
        if p.role==0 and p.hits%3==0:
            hit*=1.6
        if p.role==1 and p.hits%4==0:
            hit *= 2
        if p.role==2:
            p.cd[3]=maxf(0,p.cd[3]-.5)
        if p.role==3:
            boss.mark=4.0
        stagger(p,.38)
    hit = max(1,round(hit))
    p.damage+=mini(int(hit),int(boss.hp))
    boss.hp = maxf(0,boss.hp-hit)
    boss.flash=.083
    boss.flash_owner=p.peer
    energy(p,minf(6,amount*.145))
    var color = GOLD if back or boss.mode=="groggy" else Color.WHITE
    var at = boss.pos+Vector2(rng.randf_range(-20,20),-21)
    fx(at,"hit",color,str(int(hit)),.45,Vector2.ZERO,p.peer)
    event("hit")

func hurt(p, amount):
    if p.hp<=0:
        return
    if p.roll>0 or p.inv>0:
        return
    var loss=roundi(amount*1.32)

    p.hp=maxi(0,p.hp-loss)
    p.inv=.54
    p.flash=.22
    fx(p.pos,"hit",RED,"-"+str(loss))
    event("hurt")
    if p.hp<=0:
        p.down=0.0
        p.barrage=0
        p.moving=false
        p.swing=0
        p.cast=0
        p.roll=0

func launch(pos, velocity, owner, power, kind, life=1.55):
    bullets.append([pos,velocity,owner,power,kind,life,pos])

func weapon_origin(p, aim: Vector2) -> Vector2:
    var facing=-1 if aim.x<0 else 1
    var hand=Vector2([13,14,14,14][p.role]*1.25*facing,[0,1,1,-2][p.role])
    return Vector2(p.pos.x,maxf(p.pos.y,162))+hand

func launch_player(p, aim: Vector2, speed: float, power: float, kind: String, target=null):
    var origin=weapon_origin(p,aim)
    var direction=aim if target==null else origin.direction_to(target)
    if direction==Vector2.ZERO:
        direction=aim
    launch(origin,direction*speed,p.peer,power,kind)

func in_aim(p, reach, dot):
    var delta=boss.pos-p.pos
    return delta.length()<=reach+BOSS_HIT_RADIUS-27.0 and (delta.length()<BOSS_HIT_RADIUS or p.aim.dot(delta.normalized())>=dot)

func counter(p):
    p.cd[1]=COUNTER_COOLDOWN
    var boost=1+.4*count_item(p,10)
    var origin=p.pos+PROJECTILE_LIFT
    var reach=COUNTER_REACH+BOSS_HIT_RADIUS-27.0
    fx(origin+p.aim*13,"bolt",BLUE,"",.17,origin+p.aim*reach,p.peer)
    event("cast")
    if not in_aim(p,COUNTER_REACH,COUNTER_AIM_DOT):
        return
    if boss.mode=="blue" and direction(p)>.53:
        skill_mode("break",1.55)
        energy(p,30)
        stagger(p,48)
        damage(p,58*boost)
        var name: String=p.name
        if name.is_empty():
            name="P"+str(p.slot+1) if p.peer>0 else "P"+str(p.slot+1)+" · 봇"
        fx(boss.pos,"counter_success",BLUE,name,1.10)
        event("counter")
    else:
        damage(p,12*boost)

func special(id,p):
    p.cd[3]=[4.0,4.4,5.2,16.0][p.role]*pow(.75,count_item(p,8))
    event("cast")
    match p.role:
        0:


            fx(p.pos,"ring",GOLD,"",.32,Vector2(102,0),id)
            if boss.pos.distance_to(p.pos)<110+BOSS_HIT_RADIUS-27.0:
                damage(p,107)
                stagger(p,9)
        1:
            var origin=weapon_origin(p,p.aim)
            for k in range(-3,4):
                launch(origin,p.aim.rotated(k*.089)*399,id,24,"arrow")
        2:
            var dist=clampf(boss.pos.distance_to(p.pos),36,246)
            zones.append([p.pos+p.aim*dist,72,.52,.52,0,id])
        3:
            boss.song=8.0
            for ally in party.values():
                fx(ally.pos,"ring",MINT,"",.7,Vector2(42,0),id)

func ultimate(p):
    p.energy=0
    p.cutin=1.35
    p.strike_aim=p.aim
    for i in 3:
        fx(p.pos,"ring",[BLUE,MINT,Color("cd92eb"),GOLD][p.role],"",.4+i*.18,Vector2(70+i*35,0),p.peer)
    var amp=1+.4*count_item(p,11)
    event("ult")
    fx(p.pos,"text",GOLD,SKILLS[p.role][4],.95,Vector2.ZERO,p.peer)
    fx(p.pos,"ring",GOLD,"",.63,Vector2(215,0),p.peer)
    match p.role:
        0:


            fx(weapon_origin(p,p.aim)+PROJECTILE_LIFT,"bolt",GOLD,"",.5,boss.pos+PROJECTILE_LIFT,p.peer)
            damage(p,355*amp)
        1:
            p.barrage=18
        2:
            damage(p,322*amp)
            stagger(p,33)
            fx(boss.pos,"ring",Color("ffabfb"),"",.62,Vector2(127,0),p.peer)
        3:
            boss.chorus=10.0
            damage(p,218*amp)

func player_step(id,p,cmd,dt):
    if p.hp<=0:
        return
    for i in 4:
        p.cd[i]=maxf(0,p.cd[i]-dt)
    for key in ["inv","flash","roll","swing","volley","cast"]:
        p[key]=maxf(0,p[key]-dt)
    var move=cmd[0]
    var keys=cmd[2]
    p.aim=cmd[1]
    p.moving=move.length_squared()>.01
    if keys&4 and p.cd[2]<=0:
        p.cd[2]=DODGE_COOLDOWN
        p.roll=.245
        p.roll_dir=move if p.moving else p.aim
        event("roll")
    if p.roll>0:
        p.pos+=p.roll_dir*dt*357*(1+.2*count_item(p,7))
    else:
        p.pos+=move*dt*119*(1+.18*count_item(p,2))
    p.pos=clamp_field(p.pos)
    if p.barrage>0 and p.volley==0:
        p.barrage-=1
        p.volley=.075
        launch_player(p,p.pos.direction_to(boss.pos),460,21*(1+.4*count_item(p,11)),"star",boss.pos)
    if keys&2 and p.cd[1]<=0:
        p.strike_aim=p.aim
        p.cast=.34
        counter(p)
    if keys&8 and p.cd[3]<=0:
        p.strike_aim=p.aim
        p.cast=.5
        special(id,p)
    if keys&16 and p.energy>=100:
        ultimate(p)
    if keys&1 and p.cd[0]<=0:
        p.cd[0]=[.38,.235,.52,.37][p.role]/(1+.25*count_item(p,4))
        p.strike_aim=p.aim
        p.swing=.17
        if p.role==0:
            fx(weapon_origin(p,p.aim)+PROJECTILE_LIFT,"slash",MINT,"",.17,p.aim*42,id)
            if in_aim(p,83,.18):
                damage(p,34,true)
        else:
            var target=cmd[3] if cmd.size()>3 else boss.pos
            launch_player(p,p.aim,[0,450,288,326][p.role],[0,14,43,26][p.role],["","arrow","magic","seed"][p.role],target)
        event("swing")

func update_objects(dt):
    for i in range(bullets.size()-1,-1,-1):
        var shot=bullets[i]
        shot[5]-=dt
        var previous=shot[0]
        shot[0]+=shot[1]*dt
        var spent=shot[5]<=0 or not Rect2(8,60,944,410).has_point(shot[0])
        if shot[2]==0:
            for p in party.values():
                if p.hp>0 and shot[0].distance_to(p.pos)<11:
                    hurt(p,shot[3])
                    spent=true
        elif party.has(shot[2]) and boss.pos.distance_to(Geometry2D.get_closest_point_to_segment(boss.pos,previous,shot[0]))<=BOSS_HIT_RADIUS:
            damage(party[shot[2]],shot[3],shot[4] in ["arrow","magic","seed"] and shot[3]!=24)
            spent=true
        if spent:
            bullets.remove_at(i)
    for i in range(zones.size()-1,-1,-1):
        var z=zones[i]
        z[2]-=dt
        if z[2]>0:
            continue
        if z[5]==0:
            for p in party.values():
                var dist=p.pos.distance_to(z[0])
                if dist<=z[1]+5 and dist>=z[4]:
                    hurt(p,21+stage)
        elif party.has(z[5]) and z[0].distance_to(boss.pos)<z[1]+BOSS_HIT_RADIUS-9.0:
            damage(party[z[5]],136)
        fx(z[0],"burst",GOLD,"",.46,Vector2.ZERO,z[5])
        fx(z[0],"ring",RED if z[5]==0 else BLUE,"",.24,Vector2(z[1],0),z[5])
        zones.remove_at(i)

func ring_zone(at,radius,delay,inner=0):
    zones.append([at,radius,delay,delay,inner,0])

func next_attack():
    var nearest=10000.0
    var target=boss.pos
    for p in party.values():
        var dist=boss.pos.distance_to(p.pos)
        if p.hp>0 and dist<nearest:
            target=p.pos
            nearest=dist
    boss.dir=boss.pos.direction_to(target) if nearest>1 else Vector2.RIGHT
    var action=draw_attack()
    pattern_index+=1
    start_attack(action,target)

func draw_attack():
    if pattern_index%5==3:
        return "blue"
    if deck.is_empty():
        deck=Attacks.POOLS[stage].duplicate()
    var index=rng.randi_range(0,deck.size()-1)
    if deck[index]==last_attack and deck.size()>1:
        index=(index+1)%deck.size()
    last_attack=deck.pop_at(index)
    return last_attack

func start_attack(action,target):
    var delay=1.16-.12*core_index
    skill_mode(action,delay)
    boss.beat=0
    if Attacks.NAMES.has(action):
        var far=target
        for p in party.values():
            if p.hp>0 and p.pos.distance_to(boss.pos)>far.distance_to(boss.pos):
                far=p.pos
        var sequence=Attacks.new()
        boss.strikes=sequence.plan(action,self,target,far)
        skill_mode(action,sequence.length)
        return
    match action:
        "weave":
            boss.angle=rng.randi_range(0,1)
            skill_mode("weave",1.5)
        "pollen":
            boss.angle=boss.dir.angle()
        "frost":
            boss.target=Vector2(480,[184,290,396][rng.randi_range(0,2)])
            skill_mode("frost",2.25)
        "mirror":
            for p in party.values():
                if p.hp>0:
                    ring_zone(p.pos,66,delay)
                    ring_zone(CENTER*2-p.pos,90,delay+.55)
        "hands":
            boss.angle=boss.dir.angle()
            boss.turn=1 if core_index%2==0 else -1
            skill_mode("hands",1.5)
        "echo":
            for p in party.values():
                if p.hp>0:
                    ring_zone(p.pos,75,delay)
                    ring_zone(p.pos,103,delay+1.15)
        "blue":
            boss.target=boss_limit(boss.pos+boss.dir*390)
            if boss.pos==boss.target:
                boss.target=CENTER
            boss.dir=boss.pos.direction_to(boss.target)
        "rain":
            for p in party.values():
                if p.hp>0:
                    ring_zone(p.pos,64,delay)
            for k in 5+core_index*2:
                ring_zone(clamp_field(Vector2(rng.randf_range(100,860),rng.randf_range(105,420))),54,delay+.16*k)
        "slam":
            ring_zone(boss.pos,135,delay)
        "leap":
            for p in party.values():
                if p.hp>0 and p.pos.distance_to(boss.pos)>target.distance_to(boss.pos):
                    target=p.pos
            target=boss_limit(target)
            boss.target=target
            boss.dir=boss.pos.direction_to(target)
            boss.origin=boss.pos
            ring_zone(target,118,delay)

func core_start():
    core_index+=1
    bullets.clear()
    zones.clear()
    boss.pos=CENTER
    boss.core=[Vector2(330,290),Vector2(630,290)] if core_index==1 else [Vector2(360,255),Vector2(600,325)]
    skill_mode("core",5.3)
    boss.beat=0
    boss.turn=1 if core_index==1 else -1
    if stage==1:
        boss.core=[Vector2(335,180),Vector2(480,360),Vector2(625,180)]
        if core_index==2:
            boss.core.reverse()
        skill_mode("core",5.4)
    elif stage==2:
        boss.core=[Vector2(325,175),Vector2(635,175),Vector2(635,350),Vector2(325,350)]
        if core_index==2:
            boss.core.reverse()
        skill_mode("core",6.0)
    elif stage==3:
        boss.core=[]
        for i in 4:
            boss.core.append(CENTER+Vector2.from_angle(i*PI*.5*boss.turn)*118)
        skill_mode("core",5.2)
    event("alarm")

func objective(p):
    if stage==0:
        var a=boss.core[0]
        var b=boss.core[1]
        var rock=a if p.pos.distance_to(a)<p.pos.distance_to(b) else b
        return rock+CENTER.direction_to(rock)*88
    return boss.core[p.slot if stage==2 else boss.beat]

func core_safe(p):
    return sheltered(p.pos) if stage==0 else p.pos.distance_to(objective(p))<=55

# The shockwave is blocked by the actual circular pillar, viewed from the boss.
func sheltered(at):
    for rock in boss.core:
        var near=Geometry2D.get_closest_point_to_segment(rock,CENTER,at)
        if near.distance_to(rock)<=26 and at.distance_to(CENTER)>rock.distance_to(CENTER)+20:
            return true
    return false

func core_step(dt):
    boss.time-=dt
    if boss.time>0:
        return
    var safe=0
    for p in party.values():
        if p.hp<=0:
            continue
        if core_safe(p):
            safe+=1
            energy(p,28.0/(boss.core.size() if stage in [1,3] else 1))
            fx(p.pos,"text",MINT,"기믹 성공",.8)
        else:
            p.inv=0
            p.roll=0
            hurt(p,[65,34,60,28][stage])
    var beats=boss.core.size() if stage in [1,3] else 1
    boss.stun=minf(100,boss.stun+65.0*safe/(party.size()*beats))
    boss.beat+=1
    if boss.beat<beats:
        skill_mode("core",2.4 if stage==1 else 1.85)
        event("cast")
        return
    if stage==0:
        boss.edge=core_index*66
    for p in party.values():
        p.pos=clamp_field(p.pos)
    boss.core.clear()
    fx(CENTER,"ring",GOLD,"",.55,Vector2(500,0))
    skill_mode("break",1.65)
    event("counter" if safe else "alarm")

func sweep_hit(pos):
    var delta=pos-boss.pos
    return delta.length()<=191 and (delta.length()<10 or delta.normalized().dot(boss.dir)>=cos(1.38))

func danger(at):
    match boss.mode:
        "weave":
            var coord=at.x if boss.beat%2==0 else at.y
            return absf(fposmod(coord-boss.angle*70+70,140)-70)<35
        "frost":
            return absf(at.y-boss.target.y)>49
        "hands":
            var delta=at-boss.pos
            return delta.length()<22 or absf(wrapf(delta.angle()-boss.angle,-PI/4,PI/4))<=.34
    return false

func strikes_step(dt):
    for h in boss.strikes.duplicate():
        if h.track and h.time>h.lead:
            var best=INF
            for p in party.values():
                if p.hp<=0:
                    continue
                var dist=p.pos.distance_to(h.at if h.kind=="disc" else boss.pos)
                if dist<best:
                    best=dist
                    if h.kind=="disc":
                        h.at=p.pos
                    elif dist>1:
                        h.dir=boss.pos.direction_to(p.pos)
        h.time-=dt
        if h.time>0:
            continue
        boss.strikes.erase(h)
        fx(h.at,"burst",GOLD,"",.39)
        event("cast")
        if h.kind=="shot":
            for i in h.count:
                launch(h.at,Attacks.ray(h,i)*h.size,0,h.power,"orb",4.2)
            continue
        for p in party.values():
            if Attacks.contains(h,p.pos):
                hurt(p,h.power)
        match h.kind:
            "line","dash":
                var end=h.at+h.dir*h.size
                fx(h.at,"laser",GOLD if stage==3 else RED,"",.32,end)
                if h.kind=="dash":
                    boss.pos=end
                    boss.dir=h.dir
            "disc":
                fx(h.at,"ring",RED,"",.29,Vector2(h.size,0))
            "arc":
                fx(h.at,"cut",GOLD,"",.31,h.dir*h.size,0,h.width)

func boss_step(dt):
    for key in ["flash","mark","song","chorus"]:
        boss[key]=maxf(0,boss[key]-dt)
    if boss.mode=="core":
        core_step(dt)
        return
    if boss.mode!="groggy" and core_index<2 and boss.hp/boss.max<=.72-.36*core_index:
        core_start()
        return
    if boss.stun>=100 and boss.mode!="groggy":
        boss.stun=0
        skill_mode("groggy",4.3)
        bullets.clear()
        zones.clear()
        event("ult")
        return
    boss.time-=dt
    if not boss.strikes.is_empty():
        strikes_step(dt)
    if boss.mode=="leap":
        boss.pos=boss.origin.lerp(boss.target,clampf(1-boss.time/boss.length,0,1))
    if boss.mode=="rush":
        var old=boss.pos
        boss.pos=boss.pos.move_toward(boss.target,dt*680)
        for p in party.values():
            if p.pos.distance_to(Geometry2D.get_closest_point_to_segment(p.pos,old,boss.pos))<31:
                hurt(p,27)
        if boss.pos==boss.target or boss.time<=0:
            skill_mode("rest",.81)
        return
    if boss.time>0:
        return
    match boss.mode:
        "weave","hands","frost":
            for p in party.values():
                if danger(p.pos):
                    hurt(p,24)
            event("cast")
            fx(boss.pos,"ring",BLUE if stage==2 else GOLD,"",.32,Vector2(167,0))
            if boss.mode=="weave":
                for i in 7:
                    var coord=i*140+boss.angle*70
                    if boss.beat%2==0:
                        fx(Vector2(coord,66),"laser",RED,"",.22,Vector2(coord,460))
                    elif coord>65 and coord<460:
                        fx(Vector2(0,coord),"laser",RED,"",.22,Vector2(960,coord))
            elif boss.mode=="hands":
                for i in 4:
                    fx(boss.pos,"laser",GOLD,"",.26,boss.pos+Vector2.from_angle(boss.angle+i*PI/2)*1000)
            else:
                for y in [-49,49]:
                    fx(Vector2(0,boss.target.y+y),"laser",BLUE,"",.28,Vector2(960,boss.target.y+y))
            boss.beat+=1
            if boss.mode=="weave" and boss.beat<3:
                boss.angle=1-boss.angle
                skill_mode("weave",1.1)
                return
            if boss.mode=="hands" and boss.beat<4:
                boss.angle+=boss.turn*PI/4
                skill_mode("hands",.96)
                return
            if boss.mode=="frost" and boss.beat==1:
                boss.target.y+=-110 if boss.target.y>270 else 110
                skill_mode("frost",1.36)
                return
        "pollen":
            for i in 16:
                launch(boss.pos,Vector2.from_angle(boss.angle+i*TAU/16)*155,0,13,"orb",3.5)
            boss.beat+=1
            if boss.beat<3:
                boss.angle+=PI/16
                skill_mode("pollen",.61)
                return
        "break","rest":
            next_attack()
            return
        "blue":
            skill_mode("rush",.65)
            event("alarm")
            return
        "cleave","return":
            for p in party.values():
                if sweep_hit(p.pos):
                    hurt(p,30)
                    if p.roll<=0:
                        p.pos=clamp_field(p.pos+boss.dir*58)
            fx(boss.pos,"sweep",GOLD,"",.32,boss.dir)
            event("cast")
            if boss.mode=="cleave":
                boss.dir=-boss.dir
                skill_mode("return",.82)
                return
        "slam":
            ring_zone(boss.pos,1000,.96,128)
            skill_mode("quake",.96)
            return
        "leap":
            boss.pos=boss.target
            if core_index>0:
                ring_zone(boss.pos,156,.87)
    skill_mode("rest",.61-.09*core_index)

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

func bot_steer(p, target: Vector2, dt: float) -> Vector2:
    var delta=target-p.pos
    if delta.length_squared()<=36.0:
        return Vector2.ZERO
    var distance_per_tick=119.0*(1.0+.18*count_item(p,2))*dt
    return (delta/maxf(distance_per_tick,1.0)).limit_length()

func bot_core_command(p, dt: float):
    # A pillar or numbered target stays selected for the entire mechanic beat.
    if p.bot_core_seq!=boss.seq:
        p.bot_core_goal=clamp_field(objective(p))
        p.bot_core_seq=boss.seq
    return [bot_steer(p,p.bot_core_goal,dt),p.pos.direction_to(boss.pos),0]

func bot_input(p,dt):
    if boss.mode=="core":
        p.bot_wait=0.0
        return bot_core_command(p,dt)
    p.bot_wait-=dt
    if p.bot_wait<=0 or p.bot_cmd.is_empty():
        p.bot_cmd=bot_command(p)
        p.bot_wait=BOT_REACTION[p.bot_level]
    return p.bot_cmd

func bot_command(p):
    var aim=p.pos.direction_to(boss.pos)
    var dist=p.pos.distance_to(boss.pos)
    var side=Vector2.from_angle(p.slot*TAU/4+.42)
    var goal=clamp_field(boss.pos+side*[54,204,166,143][p.role])
    var keys=1
    if boss.mode=="core":
        return bot_core_command(p,1.0/60.0)
    if dist<[95,260,245,550][p.role] and boss.mode!="leap" and (p.role!=3 or boss.song<=0):
        keys|=8
    if boss.mode in ["groggy","break"] or boss.hp<boss.max*.1:
        keys|=16
    if boss.mode=="blue" and direction(p)>.53:
        goal=boss.pos+boss.dir*52
        if boss.time<.55 and dist<=COUNTER_REACH+BOSS_HIT_RADIUS-27.0:
            keys|=2
    if boss.mode in ["cleave","return"] and sweep_hit(p.pos) and boss.time<.14:
        keys|=4
        goal=p.pos+boss.dir.orthogonal()*85
    for z in zones:
        if z[5]!=0:
            continue
        var d=p.pos.distance_to(z[0])
        if z[4]>0:
            goal=boss.pos+side*55
        elif d<z[1]+15:
            goal=z[0]+(side if d<2 else z[0].direction_to(p.pos))*(z[1]+25)
        if d>=z[4] and d<=z[1]+6 and z[2]<.14:
            keys|=4
    for ally in party.values():
        if ally.hp<=0:
            goal=ally.pos
            break
    if boss.mode=="frost":
        goal.y=boss.target.y
    elif boss.mode=="weave":
        if boss.beat%2==0:
            goal.x=p.pos.x+70-fposmod(p.pos.x-boss.angle*70,140)
        else:
            goal.y=p.pos.y+70-fposmod(p.pos.y-boss.angle*70,140)
    elif boss.mode=="hands":
        var a=boss.angle+PI/4+roundf(((-aim).angle()-boss.angle-PI/4)/(PI/2))*PI/2
        goal=clamp_field(boss.pos+Vector2.from_angle(a)*minf(116,maxf(55,dist)))
    # Move away from the landing point before the dash finishes.
    if boss.mode=="ram" and not boss.strikes.is_empty():
        var landing=boss.strikes.back().at
        var away=landing.direction_to(p.pos)
        if away==Vector2.ZERO or clamp_field(landing+away*168).distance_to(landing)<140:
            away=landing.direction_to(CENTER)
        goal=clamp_field(landing+away*168)
    var threat=false
    for h in boss.strikes:
        if h.time>h.lead or h.kind=="shot":
            continue
        if Attacks.contains(h,p.pos) or Attacks.contains(h,p.pos.move_toward(goal,65)):
            threat=true
            if h.time<.13 and Attacks.contains(h,p.pos):
                keys|=4
    if threat:
        var best=INF
        var preferred=goal
        for k in 12:
            var test=clamp_field(p.pos+Vector2.from_angle(k*TAU/12)*91)
            var score=test.distance_to(preferred)
            for h in boss.strikes:
                if h.time<=h.lead and Attacks.contains(h,test):
                    score+=1200/(.2+h.time)
            if score<best:
                best=score
                goal=test
    if danger(p.pos) and boss.time<.14:
        keys|=4
    var soon=[.24,.47,.68][p.get("bot_level",1)]
    for shot in bullets:
        if shot[2]!=0:
            continue
        var velocity=shot[1]
        var delta=p.pos-shot[0]
        var impact=delta.dot(velocity)/maxf(1,velocity.length_squared())
        if impact<0 or impact>soon or (delta-velocity*impact).length()>19:
            continue
        if threat and impact>.12:
            continue
        soon=impact
        if impact<.12 and (delta-velocity*impact).length()<12:
            keys|=4
        var escape=velocity.normalized().orthogonal()*65
        if delta.dot(escape)<0:
            escape=-escape
        var evade=clamp_field(p.pos+escape)
        goal=evade if evade.distance_to(p.pos)>28 else clamp_field(p.pos-escape)
    return [p.pos.direction_to(goal) if p.pos.distance_to(goal)>4 else Vector2.ZERO,aim,keys]

func rescue(dt):
    var helpers=party.values().filter(func(p):return p.hp>0)
    for p in party.values():
        if p.hp>0:
            continue
        var nearby=0
        for ally in helpers:
            if ally.pos.distance_to(p.pos)<=RESCUE_RANGE:
                nearby+=1
        p.down=clampf(p.down+dt*(1+.4*(nearby-1) if nearby else -.65),0,RESCUE_TIME)
        if p.down>=RESCUE_TIME:
            fx(p.pos,"ring",MINT,"",.7,Vector2(70,0))
            p.hp=ceili(p.max*.30)
            p.inv=2.0
            p.down=0
            fx(p.pos,"text",MINT,"구조 성공!",.9)
            fx(p.pos,"ring",MINT,"",.55,Vector2(65,0))
            event("dodge")

func finish_stage():
    phase="clear"
    timer=CLEAR_TIME
    bullets.clear()
    zones.clear()
    effects.clear()
    event("clear")

func open_vote():
    phase="vote"
    timer=22
    offers.clear()
    while offers.size()<4:
        var index=rng.randi_range(0,GEARS.size()-1)
        if not offers.has(index):
            offers.append(index)

func vote(id,index):
    if phase=="vote" and timer<=22-VOTE_LOCK and party.has(id) and index>=0 and index<4 and party[id].vote<0:
        party[id].vote=index

func resolve_vote():
    if phase!="vote":
        return
    var remaining=offers.duplicate()
    for i in 4:
        var candidates=[]
        for id in party:
            if party[id].vote==i:
                candidates.append(id)
        if candidates.is_empty():
            continue
        var winner=candidates[rng.randi_range(0,candidates.size()-1)]
        party[winner].won=offers[i]
        remaining.erase(offers[i])
    # All first-choice draws finish before the unclaimed items are distributed.
    for p in party.values():
        if p.won<0:
            p.won=remaining.pop_at(rng.randi_range(0,remaining.size()-1))
        p.gear.append(p.won)
    phase="result"
    timer=3.2

func step(dt,commands):
    clock+=dt
    for i in range(effects.size()-1,-1,-1):
        effects[i][4]-=dt
        if effects[i][4]<=0:
            effects.remove_at(i)
    if phase=="clear":
        timer-=dt
        if timer<=0:
            open_vote()
    elif phase=="vote":
        timer-=dt
        for id in party:
            if id<0 and party[id].vote<0 and timer<21-party[id].slot*.45:
                vote(id,rng.randi_range(0,3))
        if timer<=0 or party.values().all(func(p):return p.vote>=0):
            resolve_vote()
    elif phase=="result":
        timer-=dt
        if timer<=0:
            phase="victory"
    elif phase=="battle":
        boss.elapsed+=dt
        for actor in party.values():
            actor.cutin=maxf(0,actor.cutin-dt)
        for id in party:
            var cmd=bot_input(party[id],dt) if id<0 else commands.get(id,[Vector2.ZERO,Vector2.RIGHT,0])
            player_step(id,party[id],cmd,dt)
        update_objects(dt)
        boss_step(dt)
        boss.pos=boss_limit(boss.pos)
        rescue(dt)
        if boss.hp<=0:
            finish_stage()
        elif party.values().all(func(p):return p.hp<=0):
            phase="defeat"
            event("alarm")
