extends SceneTree
const Raid=preload("res://raid.gd")
const Flight=preload("res://flight.gd")
const DT=1./60.
const IDLE=[Vector2i.ZERO,0,Vector2i.ZERO]
var failed=false
var checks=0
func verify(ok,what):
    checks+=1
    if not ok:
        failed=true
        push_error(what)

func _initialize():
    var reference=[]
    for role in 4:
        var r=Raid.new()
        r.add_player(1,role)
        r.start(0)
        r.step(2.,{})
        var p=r.party[1]
        var pilot=Flight.new()
        var index=0
        var expected_damage=0
        var expected_energy=0.
        verify(p.hp==120 and p.max==120,"shared health")
        for dir in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.RIGHT,Vector2i.DOWN]:
            r.zones[p.cell+dir]=3
            for i in 12:
                r.player_step(p,DT,[Vector2i.ZERO,0,dir if i==0 else Vector2i.ZERO])
                pilot.advance(p,DT)
                var sample=[p.pos,p.cell,p.walk,p.delay,p.moving,pilot.phase,pilot.frame,pilot.glide]
                if role==0:
                    reference.append(sample)
                else:
                    verify(reference[index]==sample,"matched motion at "+str(index))
                index+=1
                var expected=1 if p.pos.x<=r.boss.pos.x else -1
                verify(pilot.facing==expected,"retreat, crossing and vertical")
            var dist=Raid.Grid.distance(p.cell,r.boss.cell)
            var power=[15 if dist<=2 else 11,15 if dist>=5 else 11,10,12][role]
            verify(r.bullets.size()==3 and r.bullets.all(func(b):return b[2]==power),"role shots")
            expected_damage+=3*power
            expected_energy+=3*(1.44 if role==3 else 1.25)
            r.advance_bullets(1.)
        verify(is_equal_approx(p.energy,expected_energy) and p.damage==expected_damage,"common charge")
        for dx in [160,0,-160,0,160]:
            r.boss.pos=p.pos+Vector2(dx,100)
            var last=p.face
            r.player_step(p,DT,IDLE)
            var copy=Raid.new()
            copy.read_state(bytes_to_var(var_to_bytes(r.state())))
            var remote=Flight.new()
            remote.advance(copy.party[1],DT)
            verify(remote.facing==(signi(dx) if dx else last),"stationary and network orientation")
        r.boss.hazard=[p.cell]
        r.boss.mode="counter"
        r.counter(p)
        verify(is_equal_approx(p.energy,expected_energy+8.) and p.cd[1]==5. and r.boss.song==0,"common counter")
        p.energy=100.
        r.skill(p)
        verify(p.energy==0 and Raid.CAST_SOUND[role] in r.personal[1] and Raid.CAST_SOUND[role] not in r.events and not r.announcements.any(func(x):return x[0]=="voice"),"skill")
        verify(r.bullets.size()==[1,18,1,1][role] and r.bullets[0][2]==[350,19,300,275][role],"skill payload")
        verify((r.boss.song>0)==(role==3),"song only on support skill")
    var raid=Raid.new()
    raid.add_player(1,0)
    raid.add_player(22,1)
    raid.add_player(-3,2)
    raid.start(0)
    raid.step(2.,{})
    verify(raid.events==["roll"],"one opening roll")
    raid.clear_audio()
    raid.restore()
    verify(raid.events.is_empty(),"no roll on intact board")
    raid.shoot(raid.party[22],3,12)
    raid.shoot(raid.party[-3],4,12)
    raid.advance_bullets(1.)
    verify(raid.personal=={22:["orb","hit"]} and raid.events.is_empty(),"private hit and silent bot")
    raid.clear_audio()
    raid.boss.mode="counter"
    raid.boss.hazard=[raid.party[22].cell]
    raid.counter(raid.party[22])
    verify(raid.announcements==[["counter",22]],"broadcast counter once")
    raid.clear_audio()
    raid.party[-3].energy=100.
    raid.skill(raid.party[-3])
    verify(raid.announcements.is_empty() and raid.personal.is_empty(),"silent bot skill")
    var target=raid.party[1]
    var helper=raid.party[22]
    var broken=raid.zones.keys().filter(func(c):return c.y==0 or c==target.cell)
    raid.boss.cracks=broken
    raid.boss.hazard=broken
    raid.boss.kind=0
    raid.boss.mode="wind"
    raid.boss.time=0.
    raid.boss.count=1
    raid.Mechanics.advance(raid,DT)
    verify(target.hp==0 and not raid.zones.has(target.cell),"fatal crack")
    verify(broken.size()>7 and broken.all(func(c):return not raid.zones.has(c) and not raid.run.rolling.has(c)),"uncapped fracture")
    helper.cell=target.cell+Vector2i.RIGHT
    target.down=raid.RESCUE_TIME
    raid.step(DT,{})
    verify(target.hp>0 and target.cell==helper.cell,"rescue on solid ground")
    raid.restore()
    verify(broken.all(func(c):return raid.zones.has(c)),"restore all")
    var art=load("res://atlas.gd").new()
    art.build()
    for sample in [[4,69,47],[5,66,59],[6,71,35],[6,69,58]]:
        verify(art.heroes[sample[0]].get_image().get_pixel(sample[1],sample[2]).a==0,"archer bow gap")
    print(checks," facing, parity and skill checks, failed=",failed)
    quit(1 if failed else 0)
