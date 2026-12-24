extends RefCounted

const CENTER=Vector2(480,290)
const CORE_NAMES=["파쇄 연쇄","만월 합주","빙하 전선","역행의 시계"]
const PILLAR_RADIUS=23.0
const CLOCK_INNER=78.0
const CLOCK_OUTER=169.0
const ECHO_RADIUS=42.0

static func build(stage: int, second: bool, flip: int) -> Array:
    match stage:
        0:
            if second:
                return [
                    shelter(Vector2(440,230),[Vector2(305,277),Vector2(570,330)],3.6,flip),
                    shelter(Vector2(380,324),[Vector2(520,242)],3.05,flip),
                    shelter(Vector2(570,278),[Vector2(440,330)],3.35,flip)]
            return [
                shelter(CENTER,[Vector2(332,255),Vector2(628,322)],4.0,flip),
                shelter(Vector2(484,213),[Vector2(382,300),Vector2(580,286)],2.65,flip),
                shelter(Vector2(490,355),[Vector2(325,285),Vector2(635,285)],2.85,flip)]
        1:
            if second:
                return [stack(Vector2(480+150*flip,290),55,3.9),spread(1,43,3.0),
                    stack(Vector2(480-160*flip,300),49,3.5),spread(2,40,3.1)]
            return [spread(0,48,4.1),stack(Vector2(480,290),62,2.65),spread(2,45,2.8)]
        2:
            if second:
                return [lane(false,480+157*flip,54,3.8),lane(true,196,31,2.3),
                    lane(true,386,29,2.0),ice_cross(Vector2(480-180*flip,212),Vector2(45,37),3.4)]
            return [lane(true,205,40,3.6),lane(false,480+150*flip,57,3.0),
                lane(true,381,37,2.15)]
        3:
            var base=PI*.25*flip
            if second:
                return [clock_gate(base,.39,3.9),clock_gate(base+flip*1.63,.35,2.3,true),
                    clock_gate(base+flip*3.21,.32,2.15,true),clock_gate(base+flip*4.81,.30,2.0,true)]
            return [clock_gate(base,.48,3.7),clock_gate(base-flip*1.52,.43,2.35),
                clock_gate(base+flip*PI,.41,2.5,true)]
    return []

static func shelter(source: Vector2, pillars: Array, duration: float, flip: int) -> Dictionary:
    var rocks=[]
    for pillar in pillars:
        rocks.append(Vector2(CENTER.x+(pillar.x-CENTER.x)*flip,pillar.y))
    var origin=Vector2(CENTER.x+(source.x-CENTER.x)*flip,source.y)
    return {"kind":"shelter","source":origin,"pillars":rocks,"time":duration,"hint":"충격파의 반대편, 기둥 그림자에 숨기"}

static func stack(at: Vector2, radius: float, duration: float) -> Dictionary:
    return {"kind":"stack","at":at,"radius":radius,"time":duration,"hint":"빛나는 등불에 파티 집결"}

static func spread(shift: int, radius: float, duration: float) -> Dictionary:
    var points=[Vector2(326,196),Vector2(634,200),Vector2(638,379),Vector2(322,382)]
    var pads=[]
    for slot in 4:
        pads.append(points[(slot+shift)%4])
    return {"kind":"spread","pads":pads,"radius":radius,"time":duration,"hint":"내 번호의 등불로 산개"}

static func lane(horizontal: bool, axis: float, width: float, duration: float) -> Dictionary:
    return {"kind":"lane","horizontal":horizontal,"axis":axis,"width":width,"time":duration,"hint":"얼지 않은 가로 띠로 이동" if horizontal else "얼지 않은 세로 띠로 이동"}

static func ice_cross(at: Vector2, half_size: Vector2, duration: float) -> Dictionary:
    return {"kind":"ice_cross","rect":Rect2(at-half_size,half_size*2),"time":duration,"hint":"가로·세로 해빙 구역이 겹치는 곳으로"}

static func clock_gate(angle: float, width: float, duration: float, record=false) -> Dictionary:
    var hint="금빛 부채꼴 안으로 · 잔상 피하기" if record else "두 원 사이 금빛 부채꼴로 이동"
    return {"kind":"clock","angle":angle,"width":width,"time":duration,"record":record,"echoes":[],"hint":hint}

static func behind_pillar(wave: Dictionary, at: Vector2) -> bool:
    for pillar in wave.pillars:
        var nearest=Geometry2D.get_closest_point_to_segment(pillar,wave.source,at)
        if nearest.distance_to(pillar)<=PILLAR_RADIUS and at.distance_to(wave.source)>pillar.distance_to(wave.source)+20:
            return true
    return false

static func safe(wave: Dictionary, player: Dictionary) -> bool:
    var at: Vector2=player.pos
    match wave.kind:
        "shelter":
            return behind_pillar(wave,at)
        "stack":
            return at.distance_to(wave.at)<=wave.radius
        "spread":
            return at.distance_to(wave.pads[player.slot])<=wave.radius
        "lane":
            return absf((at.y if wave.horizontal else at.x)-wave.axis)<=wave.width
        "ice_cross":
            return wave.rect.has_point(at)
        "clock":
            var delta=at-CENTER
            var distance=delta.length()
            if distance<CLOCK_INNER or distance>CLOCK_OUTER or absf(angle_difference(wave.angle,delta.angle()))>wave.width:
                return false
            for echo in wave.echoes:
                if at.distance_to(echo)<ECHO_RADIUS:
                    return false
            return true
    return false

static func target(wave: Dictionary, player: Dictionary, area: Rect2) -> Vector2:
    var current: Vector2=player.pos
    var options: Array[Vector2]=[]
    match wave.kind:
        "shelter":
            for pillar in wave.pillars:
                var direction=wave.source.direction_to(pillar)
                for distance in [54,82,111]:
                    options.append(pillar+direction*distance)
        "stack":
            options.append(wave.at)
        "spread":
            options.append(wave.pads[player.slot])
        "lane":
            options.append(Vector2(current.x,wave.axis) if wave.horizontal else Vector2(wave.axis,current.y))
        "ice_cross":
            options.append(wave.rect.get_center())
        "clock":
            for radius in [103,120,142]:
                for angle in [0.,-.45,.45]:
                    options.append(CENTER+Vector2.from_angle(wave.angle+angle*wave.width)*radius)
    var best=current
    var closest=INF
    for option in options:
        var point=option.clamp(area.position,area.end)
        var probe={"pos":point,"slot":player.slot}
        if safe(wave,probe) and point.distance_squared_to(current)<closest:
            best=point
            closest=point.distance_squared_to(current)
    return best
