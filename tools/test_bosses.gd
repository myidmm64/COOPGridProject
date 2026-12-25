extends SceneTree
const Raid=preload("res://raid.gd")

func _initialize():
    seed(45)
    var r=Raid.new()
    r.rng.seed=12
    r.add_player(1,0)
    for stage in Raid.BOSS_COUNT:
        r.start(stage)
        r.step(2.,{})
        r.boss.hp=roundi(r.boss.max*.6)
        r.Mechanics.telegraph(r)
        assert(r.boss.mode=="core" and r.boss.hazard.size()>0 and r.boss.hazard.size()<r.zones.size())
        assert(r.boss.ward==(stage==3))
        print(Raid.SHORT[stage], " · ", r.boss.hint, " · danger tiles ",r.boss.hazard.size())
        if stage==2:
            var before=r.boss.hazard.duplicate()
            r.boss.beat=1
            r.Mechanics.telegraph(r)
            assert(not r.boss.roots.is_empty() and r.boss.roots.all(func(c):return c in before and c in r.boss.hazard))
        if stage==3:
            var p=r.party[1]
            r.boss.side=2
            p.cell=r.boss.cell+Vector2i.RIGHT
            r.shoot(p,1,100)
            r.advance_bullets(2.)
            p.cell=r.boss.cell+Vector2i.LEFT
            r.shoot(p,1,100)
            r.advance_bullets(2.)
            assert(p.damage==135,"right side ward must absorb 65%")
        if stage==4:
            for c in r.zones:
                r.zones[c]=4 if c.x%2==0 else 2
            r.boss.beat=2
            r.Mechanics.telegraph(r)
            assert(r.boss.face_threshold==4 and r.boss.hazard.all(func(c):return r.zones[c]<4))
            r.boss.beat=1
            r.Mechanics.telegraph(r)
            assert(r.boss.face_threshold==3 and r.boss.hazard.all(func(c):return r.zones[c]>3))
    quit()
