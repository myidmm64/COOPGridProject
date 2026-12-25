extends RefCounted

# Animation follows the replicated last horizontal step, never a homing projectile.
var phase=0.
var facing=1
var flying=false
var frame=0
var pain=0.
var glide=0.
var travel=Vector2.ZERO
var last_step=1.
const TEMPO=[3.8,3.25,2.6,3.05]
const LIFT=[1.5,2.,3.,2.5]

func advance(p,dt,cleared=false):
    phase+=dt*TEMPO[p.role]
    facing=p.face
    pain=clampf(p.flash/.22,0,1) if p.hp>0 else 0.
    var moving=p.moving and not cleared and p.hp>0
    if moving:
        travel=p.aim
        last_step=p.walk
    else:
        last_step+=dt
    glide=move_toward(glide,float(moving),dt*(15. if moving else 7.))
    frame=0
    flying=false
    if p.hp<=0 or cleared:
        glide=0.
        last_step=1.
    elif p.cast>0 or p.cutin>.85:
        var u=1.-(p.cast/.34 if p.cast>0 else (p.cutin-.85)/.5)
        frame=1 if u<.18 else (2 if u<.72 else 3)
    elif last_step<.225:
        flying=true
        frame=1 if last_step<.05 else (2 if last_step<.14 else 3)

func draw_pose(view,role,at):
    var bob=round(LIFT[role]*sin(phase))
    var pos=at+Vector2(-facing*round(pain*2),bob-10)
    var tex=(view.art.flight if flying else view.art.heroes)[role*4+frame]
    if glide>0:
        view.wake(role,pos,travel,glide)
    view.sprite(tex,pos,view.PLAYER_SCALE,facing<0,Color.WHITE.lerp(Color(1.6,1.24,1.16),pain))
