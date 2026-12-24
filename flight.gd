extends RefCounted

# All poses share one local 52x48 skeleton. One instance per party member.
const ROOT=Vector2(26,24)
const WRIST=[Vector2(39,23),Vector2(40,25),Vector2(40,25),Vector2(40,22)]
var facing=1
var turn=0.0
var travel=Vector2.ZERO
var last=Vector2.ZERO
var dash=0.0
var thrust=0.0
var pain=0.0
var spell=0.0
var down=0.0
var trail=[]
var phase=0.0

func pose_aim(p) -> Vector2:
    return p.strike_aim if p.swing>0 or p.cast>0 or p.cutin>.85 else p.aim

func advance(p,dt,cleared=false):
    phase+=dt*3.35
    var rate=1-exp(-dt*14)
    var delta=p.pos-last
    last=p.pos
    var speed=delta/(119*dt) if delta.length()<20 else Vector2.ZERO
    travel=travel.lerp(speed.limit_length(1.6),rate)
    var aim=pose_aim(p)
    var side=-1 if aim.x<0 else 1
    var attacking=p.swing>0 or p.cast>0 or p.cutin>.85
    if attacking and p.hp>0:
        facing=side
        turn=0.
    var turning=absf(aim.x)>.09 and side!=facing and p.hp>0
    turn=move_toward(turn,1. if turning else 0.,dt*22)
    if turning and turn>=1.:
        facing=side
    down=lerpf(down,float(p.hp<=0),1-exp(-dt*8))
    var burst=sin(PI*clampf(p.roll/.245,0,1))
    var hit=sin(PI*pow(clampf(1-p.flash/.22,0,1),.65)) if p.hp>0 else 0.
    var slash=sin(PI*pow(clampf(1-p.swing/.17,0,1),.72))
    var casting=maxf(p.cutin-.85,p.cast)
    var cast=sin(PI*clampf(casting/.5,0,1))
    if cleared:
        burst=0
        hit=0
        slash=0
        cast=0
    dash=lerpf(dash,burst,1-exp(-dt*31))
    pain=lerpf(pain,hit,1-exp(-dt*39))
    spell=lerpf(spell,cast,1-exp(-dt*19))
    thrust=lerpf(thrust,slash*(1-pain)*(1-dash),1-exp(-dt*42))
    if not trail.is_empty():
        for ghost in trail:
            ghost.life-=dt
        while not trail.is_empty() and trail.front().life<=0:
            trail.pop_front()

func draw_pose(view,role,at,zoom,aim,clock,tint=Color.WHITE,record=false):
    var wave=sin(clock)
    var swing=thrust*(1-down)
    var lean=travel.x*facing
    var pitch=aim.y*.32*(swing+spell)
    var recoil=pain*.23
    var tilt=.11*lean+.14*dash+.13*swing-recoil+.29*down+.016*wave+.14*turn
    var shift=Vector2(facing*(swing*3-pain*2),wave*1.8-2.6*spell+down*10+.65*travel.y)
    var pos=at+(shift-Vector2(0,9))*zoom
    var scale=zoom*view.factor*(1.-down*.24)
    var base=Transform2D(tilt,Vector2.ONE,0,-ROOT.rotated(tilt))
    var root=Transform2D(0,Vector2(facing,1)*scale,0,view.render_point(pos).round())*base
    var color=tint.lerp(Color(1.55,1.35,1.23),pain).lerp(Color(.77,.92,1,.55),down)
    var arm=-.11*wave-.36*spell+.11*swing+pitch+.16*pain
    var wrist=[1.36,-.17,.82,.53][role]*swing+.44*spell+sin(clock-.4)*.045
    var lag=.23*lean+.24*dash+.12*swing
    var far=joint(Vector2(31,24),arm)
    var parts=[
        joint(Vector2(16,32),sin(clock-.86)*.09+lag*.22),
        joint(Vector2(20,35),lag+.13*sin(clock-.66)),
        joint(Vector2(25,35),lag*.78+.11*sin(clock-1.8)),
        far,Transform2D.IDENTITY,
        joint(Vector2(26,20),-tilt*.56+.035*sin(clock-.6)+pitch*.23),
        joint(Vector2(21,23),.11*sin(clock-.4)+lag*.6+swing*[.66,-.38,.24,.28][role]+spell*.35),
        far*joint(WRIST[role],wrist)]
    if record:
        for ghost in trail:
            paint(view,role,ghost.root,ghost.parts,Color(view.CLASS[role],ghost.life*2.2))
        if dash>.18 and (trail.is_empty() or trail.back().life<.098):
            trail.append({"life":.125,"parts":parts,"root":root})
    paint(view,role,root,parts,color)
    view.layer(view.factor)

func joint(pivot,a):
    return Transform2D(a,pivot-pivot.rotated(a))

func paint(view,role,root,parts,color):
    for i in [0,1,2,3,4,5,6,7]:
        var t=root*parts[i]
        t.origin=t.origin.round()
        view.draw_set_transform_matrix(t)
        view.draw_texture(view.art.rigs[role][i],Vector2.ZERO,color)
