extends RefCounted

# Normal attacks only. Each boss draws without replacement between counters.
const POOLS=[
    ["forgefall","fracture","sundering","anvil","rift","cleave","slam","rain","leap","splitter","hammer","whirl","fault","ram","backhand"],
    ["crescents","lattice","cage","cocoon","petals","weave","pollen","needle","bloom","silk","wings","spiral","swarm"],
    ["whiteout","glacier","doublefox","shards","hunt","frost","mirror","leap","fang","avalanche","tails","hail","pounce","breath"],
    ["afterclock","gears","secondhand","dial","chime","hands","echo","tick","pendulum","collapse","rewind","rays","hourglass"]
]
const NAMES={
    "forgefall":"낙철 행렬","fracture":"지층 파동","sundering":"파쇄 돌진",
    "crescents":"초승달 교차","lattice":"은실 격자","cage":"달무리 포위",
    "whiteout":"백야 차단","glacier":"빙벽 붕괴","doublefox":"쌍여우 질주",
    "afterclock":"되감긴 낙인","gears":"엇물린 톱니","secondhand":"추월하는 초침",
    "anvil":"쇠모루 압착","rift":"십자 균열","cocoon":"고치 감옥","petals":"꽃잎 폭풍",
    "shards":"빙정 교차","hunt":"연속 사냥","dial":"이중 문자판","chime":"자정의 종",
    "splitter":"도끼 파열","hammer":"삼연 강타","whirl":"광풍 회전","fault":"단층 융기","ram":"어깨 밀치기","backhand":"뒤축 찍기",
    "needle":"독침 연사","bloom":"꽃망울","silk":"비단 덫","wings":"쌍날개","spiral":"별가루 나선","swarm":"나비 떼",
    "fang":"이중 송곳니","avalanche":"눈사태","tails":"꼬리 후려치기","hail":"추적 우박","pounce":"빙하 질주","breath":"서리 숨결",
    "tick":"초침 난사","pendulum":"진자 운동","collapse":"시간 수축","rewind":"역행","rays":"분광 광선","hourglass":"모래시계"
}

var hits=[]
var origin
var forward
var pace
var length=0.0

# Store the same geometry for drawing, collision and bot navigation.
func add(kind,at,dir,size,width,delay,power=18,lead=.87):
    var h={"kind":kind,"at":at,"dir":dir,"size":size,"width":width,"time":delay*pace,
        "lead":minf(delay*pace,lead),"power":power,"track":false}
    hits.append(h)
    length=maxf(length,h.time)
    return h

func line(at,dir,reach,width,t,damage=18):
    return add("line",at,dir,reach,width,t,damage)

func disc(at,r,t,damage=17):
    return add("disc",at,Vector2.ZERO,r,0,t,damage)

func annulus(at,inner,outer,t,damage=21):
    return add("annulus",at,Vector2.ZERO,outer,inner,t,damage,1.10)

func arc(dir,r,angle,t,damage=21):
    return add("arc",origin,dir,r,angle,t,damage)

func volley(at,dir,n,spacing,speed,t):
    var h=add("shot",at,dir,speed*1.13,spacing,t,12,.58)
    h.count=n
    return h

static func ray(h,i):
    return h.dir.rotated((i-(h.count-1)*.5)*h.width)

static func contains(h,pt):
    var v=pt-h.at
    match h.kind:
        "line","dash":
            var d=v.dot(h.dir)
            return d>=0 and d<=h.size and absf(v.cross(h.dir))<=h.width
        "disc":
            return v.length()<=h.size
        "annulus":
            return v.length_squared()>=h.width*h.width and v.length_squared()<=h.size*h.size
        "arc":
            return v.length()<=h.size and (v.length()<5 or v.normalized().dot(h.dir)>=cos(h.width))
    return false

func plan(name_key,raid,target,far):
    origin=raid.boss.pos
    forward=raid.boss.dir
    pace=.92-raid.core_index*.055
    var side=forward.orthogonal()
    var flip=1 if raid.rng.randi_range(0,1)==1 else -1
    var center=raid.CENTER
    match name_key:
        "forgefall":
            for row in 3:
                for column in 3:
                    var offset=Vector2((column-1)*145,90*(row-1))*flip
                    var at=raid.clamp_field(target+offset)
                    disc(at,49+row*4,1.05+row*.55,18)
            arc(forward,232,1.18,2.88,24)
        "fracture":
            annulus(origin,104,182,1.30)
            disc(origin,118,2.20,22)
            annulus(origin,148,236,2.97)
        "sundering":
            var destination=raid.boss_limit(origin+forward*278)
            var travel=origin.direction_to(destination)
            if travel==Vector2.ZERO:
                destination=raid.boss_limit(origin+side*150)
                travel=origin.direction_to(destination)
            add("dash",origin,travel,origin.distance_to(destination),34,1.18,23,1.12)
            line(destination,travel.orthogonal(),500,29,2.02,19)
            line(destination,-travel.orthogonal(),500,29,2.02,19)
            disc(destination,86,2.78,24)
        "crescents":
            for i in 3:
                var direction=forward.rotated(flip*(i-1)*.82)
                arc(direction,260,.48,1.12+i*.56,18)
                volley(origin,direction.rotated(PI*.5*flip),4,.29,151,1.39+i*.56)
        "lattice":
            for i in 4:
                var axis=target.x+(2*i-3)*91
                line(Vector2(axis,130),Vector2.DOWN,320,24,1.20+i%2*.57,18)
            for i in 3:
                line(Vector2(0,190+100*i),Vector2.RIGHT,960,24,2.42,20)
        "cage":
            annulus(far,72,126,1.27,18)
            for i in 4:
                var direction=forward.rotated(i*TAU/4+flip*.35)
                var emitter=far+direction*141
                volley(emitter,-direction,3,.30,162,1.84+i*.18)
            disc(far,66,3.00,24)
        "whiteout":
            var y=clampf(target.y,199,382)
            for i in 3:
                var x=270+i*198
                line(Vector2(x,y-92),Vector2.UP,310,60,1.15+i*.29,20)
                line(Vector2(x,y+92),Vector2.DOWN,310,60,1.15+i*.29,20)
            line(Vector2(0,y),Vector2.RIGHT,960,41,2.57,24)
        "glacier":
            for i in 5:
                var at=raid.clamp_field(target+side*flip*(i-2)*81)
                disc(at,53,1.18+i*.28,18)
                volley(at,forward,3,.35,162,2.62+i*.13)
        "doublefox":
            for i in 2:
                var direction=forward.rotated((2*i-1)*flip*.62)
                line(target-direction*550,direction,1100,32,1.32+i*.91,23)
            disc(far,67,2.96,22)
        "afterclock":
            for actor in raid.party.values():
                if actor.hp>0:
                    disc(actor.pos,60,1.18,18)
                    annulus(actor.pos,46,92,2.46,20)
            disc(origin,100,3.16,23)
        "gears":
            annulus(origin,110,181,1.24)
            annulus(origin,194,291,1.88)
            for i in 4:
                line(origin,forward.rotated(i*PI/2+flip*PI/4),960,26,2.89,22)
        "secondhand":
            for i in 6:
                var direction=forward.rotated(flip*i*.32)
                line(origin,direction,960,19,1.1+i*.34,16)
            line(origin,forward.rotated(-flip*.35),960,41,3.30,25)
        "anvil":
            for i in 3:
                for s in [-1,1]:
                    line(Vector2(target.x+s*(276-i*103),100),Vector2.DOWN,380,49,1.1+i*.48,21)
            disc(target,88,2.85,26)
        "rift":
            for i in 2:
                for j in 4:
                    line(target,Vector2.from_angle(j*PI/2+i*PI/4),900,33,1.16+i*.88,21)
        "cocoon":
            for i in 6:
                var d=Vector2.from_angle(i*TAU/6)
                volley(far+d*175,-d,3,.26,159,1.18)
            disc(far,91,2.22,22)
        "petals":
            for i in 6:
                volley(origin,forward.rotated(flip*i*.21),6,TAU/6,174,1+i*.32)
        "shards":
            for i in 2:
                for j in 9:
                    line(Vector2(55+108*j+i*54,88),Vector2.DOWN,400,29,1.18+i*.86)
        "hunt":
            for i in 3:
                disc(target,66,1.08+i*.74,18).track=true
                volley(origin,forward.rotated(i*.19),5,.32,219,1.22+i*.74)
        "dial":
            for i in 3:
                for j in 6:
                    line(origin,forward.rotated(j*TAU/6+i*flip*PI/9),970,21,1.15+i*.71)
        "chime":
            for i in 4:
                line(Vector2(0,178+73*(i if flip==1 else 3-i)),Vector2.RIGHT,960,38,1.1+i*.46)
            disc(far,86,2.96,22)
        "splitter":
            line(origin,forward,740,44,1.13,26)
            for s in [-1,1]:
                line(origin,forward.rotated(s*.51),660,34,1.8)
        "hammer":
            for i in 3:
                disc(target,61+i*12,1.05+i*.83,16+i*3).track=true
        "whirl":
            disc(origin,125,1.15)
            disc(origin,188,1.94,23)
            volley(origin,forward,10,TAU/10,156,2.05)
        "fault":
            for i in 6:
                disc(origin+forward*(65+i*83),58,1+i*.18)
            for s in [-1,1]:
                line(origin+side*s*109,forward,670,40,2.42,22)
        "ram","pounce":
            var dest=raid.boss_limit(far+origin.direction_to(far)*53)
            var dir=origin.direction_to(dest)
            if dir==Vector2.ZERO:
                dest=center
                dir=origin.direction_to(dest)
            add("dash",origin,dir,origin.distance_to(dest),39,1.24,22,1.24)
            if name_key=="ram":
                disc(dest,119,2.17,25)
            else:
                for i in 5:
                    disc(origin.lerp(dest,i*.25),53,2.65-i*.17)
        "backhand":
            arc(-forward,190,1.42,1.04)
            arc(forward,234,1.03,1.82,26)
        "needle":
            for i in 4:
                volley(origin,forward,3,.16,248,.86+i*.51).track=true
        "bloom":
            disc(target,76,1.05)
            for i in 6:
                disc(target+forward.rotated(i*TAU/6)*124,55,1.99)
        "silk":
            for s in [-1,1]:
                var d=Vector2(1,s*.57).normalized()
                line(far-d*850,d,1700,23,1.32)
            line(Vector2(0,far.y),Vector2.RIGHT,960,32,2.15)
        "wings":
            for s in [-1,1]:
                arc(side*s,319,1.05,1.14)
            volley(origin,forward,7,.19,187,1.73)
        "spiral":
            for i in 8:
                volley(origin,forward.rotated(i*flip*.29),3,TAU/3,145,.8+i*.21)
        "swarm":
            for i in 3:
                var at=center+Vector2(flip*400,(i-1)*145)
                volley(at,at.direction_to(target),5,.16,192,1.15+i*.45)
        "fang":
            for s in [-1,1]:
                line(origin+side*s*70,forward,610,38,1.03)
            line(origin,forward,630,48,1.84,24)
        "avalanche":
            for i in 6:
                var x=80+160*(i if flip==1 else 5-i)
                line(Vector2(x,65),Vector2.DOWN,402,80,1.22+i*.36)
        "tails":
            for i in 3:
                arc(forward.rotated((i-1)*flip*1.55),224,.93,1.1+i*.63,17)
        "hail":
            for i in 5:
                disc(far,52,1.1+i*.55,14).track=true
        "breath":
            arc(forward,430,.63,1.32,23)
            for s in [-1,1]:
                volley(origin,forward.rotated(s*.98),4,.19,200,1.83)
        "tick":
            for i in 8:
                line(origin,forward.rotated(i*flip*TAU/8),980,24,1.02+i*.26,15)
        "pendulum":
            for i in 5:
                var x=target.x+flip*145*sin(i*PI/2)
                line(Vector2(x,65),Vector2.DOWN,402,46,1.15+i*.54,16)
        "collapse":
            for i in 3:
                for s in [-1,1]:
                    line(Vector2(center.x+s*(345-i*131),65),Vector2.DOWN,402,66,1.24+i*.53)
            disc(center,89,2.96,22)
        "rewind":
            for i in 7:
                disc(origin.lerp(far,(3-abs(3-i))/3.0),71,1+i*.39)
        "rays":
            for i in 5:
                var d=forward.rotated(TAU*i/5)
                line(origin,d,960,22,1.28)
                volley(origin,d.rotated(PI/5),2,.17,175,1.97)
        "hourglass":
            for s in [-1,1]:
                var at=center+Vector2(0,165*s)
                volley(at,Vector2.UP*s,9,.2,165,1.02)
            line(Vector2(0,center.y),Vector2.RIGHT,960,34,2.28)
    return hits
