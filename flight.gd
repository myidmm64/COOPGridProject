extends RefCounted

# Registered airborne and attack cels. Frame clocks follow each replicated action.
var phase=0.0
var facing=1
var last=Vector2.ZERO
var glide=0.
var frame=0
var flying=false
var down=0.
var pain=0.
var dash=false
var trail=[]
var tail_time=0.

func pose_aim(p) -> Vector2:
    return p.strike_aim if p.swing>0 or p.cast>0 or p.cutin>.85 else p.aim

func advance(p,dt,cleared=false):
    phase+=dt*3.35
    var aim=pose_aim(p)
    if absf(aim.x)>.06 and p.hp>0:
        facing=-1 if aim.x<0 else 1
    var moving=p.moving and not cleared and p.hp>0
    glide=move_toward(glide,float(moving),dt*6.5)
    down=move_toward(down,float(p.hp<=0),dt*6.)
    pain=clampf(p.flash/.22,0,1) if p.hp>0 else 0.
    dash=p.roll>0 and p.hp>0 and not cleared
    tail_time=maxf(0,tail_time-dt)
    flying=false
    frame=0
    if down>.25 or pain>.64:
        frame=1
    elif dash:
        flying=true
        frame=1 if p.roll>.195 else (2 if p.roll>.058 else 3)
    elif moving and p.cast<=0 and p.cutin<=.85 and p.walk<.085:
        flying=true
        frame=1 if p.walk<.035 else 2
    elif not cleared and (p.cutin>.85 or p.cast>0 or p.swing>0):
        var length=.17
        var remaining=p.swing
        if p.cutin>.85:
            remaining=p.cutin-.85
            length=.5
        elif p.cast>0:
            remaining=p.cast
            length=.5 if p.cd[3]>0 and p.cd[1]<4.66 else .34
        # Immediate shots and melee share a short anticipation and a longer release.
        var u=clampf(1-remaining/length,0,1)
        frame=1 if u<.16 else (2 if u<.64 else 3)
        tail_time=.045
    elif tail_time>0:
        frame=3
    elif glide>.05:
        flying=true
        frame=3 if glide<.55 else (1 if sin(phase*2)<.56 else 2)
    else:
        flying=sin(phase-.55)>.2
    for ghost in trail:
        ghost.life-=dt
    while not trail.is_empty() and trail.front().life<=0:
        trail.pop_front()
    last=p.pos

func draw_pose(view,role,at,zoom,_aim,clock,tint=Color.WHITE,record=false):
    var pos=at+Vector2(-facing*round(pain*2),round(1.85*sin(clock)*(1-down)+down*13)-10)
    var texture=(view.art.flight if flying else view.art.heroes)[role*4+frame]
    var color=tint.lerp(Color(1.7,1.2,1.1),pain).lerp(Color(.73,.82,1,.53),down)
    if record:
        for ghost in trail:
            view.sprite(ghost.texture,ghost.pos,zoom,ghost.flip,Color(view.CLASS[role],ghost.life*2.4))
        if dash and (trail.is_empty() or trail.back().life<.092):
            trail.append({"texture":texture,"pos":pos,"flip":facing<0,"life":.13})
    view.sprite(texture,pos,zoom,facing<0,color)
