extends SceneTree
const Raid=preload("res://raid.gd")
const Flight=preload("res://flight.gd")
const DT=1./60.
var failed=false
var checks=0
func verify(ok,what):
    checks+=1
    if not ok:
        failed=true
        push_error(what)

func _initialize():
    for role in 4:
        var r=Raid.new()
        r.add_player(1,role)
        r.start(0)
        r.step(2.,{})
        var p=r.party[1]
        var pilot=Flight.new()
        var expected=1
        for dir in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
            if dir.x:
                expected=dir.x
            for i in 18:
                r.player_step(p,DT,[Vector2i.ZERO,0,dir if i==0 else Vector2i.ZERO])
                pilot.advance(p,DT)
                verify(pilot.facing==expected,"step, shot and recovery face")
            var copy=Raid.new()
            copy.read_state(bytes_to_var(var_to_bytes(r.state())))
            var remote=Flight.new()
            remote.advance(copy.party[1],DT)
            verify(remote.facing==expected,"snapshot face")
        verify(not pilot.flying,"idle recovery")
        r.bullets.clear()
        r.claimed.clear()
        match role:
            0:
                p.previous=r.boss.cell+Vector2i.LEFT*2
                p.cell=p.previous+Vector2i.RIGHT
                r.arrive(p)
                verify(p.close_in and r.bullets[0][2]==16,"lunge")
                p.previous=p.cell
                r.bullets.clear()
                r.arrive(p)
                verify(not p.close_in and r.bullets[0][2]==14,"adjacent")
            1:
                p.cell=Vector2i(1,1)
                p.line=0
                p.shots=0
                for i in 3:
                    r.zones[p.cell+Vector2i.RIGHT]=1
                    p.delay=0.
                    r.player_step(p,DT,[Vector2i.RIGHT,0,Vector2i.ZERO])
                verify(p.line==3 and r.bullets[-1][2]==24,"third arrow, straight bonus")
                p.delay=0.
                r.player_step(p,DT,[Vector2i.DOWN,0,Vector2i.ZERO])
                verify(p.line==1,"turn resets")
            2:
                p.stored=0
                r.zones[p.cell]=6
                r.arrive(p)
                r.claimed.clear()
                r.arrive(p)
                verify(p.stored==6 and p.pips==0,"blank preserves best")
            3:
                verify(p.beats==0 and r.boss.rhythm==1.,"fourth beat")
                r.boss.song=3.
                r.shoot(p,1,100,true)
                r.advance_bullets(1.)
                verify(p.damage==130,"no stacked anthems")
        p.energy=100.
        r.skill(p)
        pilot.advance(p,DT)
        verify(pilot.facing==expected and Raid.CAST_SOUND[role] in r.events,"cast")
        if role==2:
            verify(p.stored==0 and r.bullets[-1][2]==342,"release stored six")
        r.start(0)
        verify(p.line==0 and p.stored==0 and p.beats==0 and not p.close_in,"reset")
    print(checks," trait and facing checks, failed=",failed)
    quit(1 if failed else 0)
