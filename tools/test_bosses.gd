extends SceneTree
const Raid=preload("res://raid.gd")
const DT=1./60.

func _initialize():
    check_motion()
    check_arenas()
    check_party()
    print("Verified layouts, wide patterns, party failure and success, buffered movement, and normal damage.")
    quit()

func check_motion():
    var r=Raid.new()
    r.add_player(1,0)
    r.start(0)
    r.step(2.,{})
    var p=r.party[1]
    r.player_step(p,DT,[Vector2i.ZERO,0,[Vector2i.RIGHT]])
    assert(p.cell==Vector2i(3,2) and p.pos!=Raid.point(p.cell))
    r.player_step(p,DT,[Vector2i.ZERO,0,[Vector2i.RIGHT,Vector2i.DOWN]])
    assert(p.queued==[Vector2i.RIGHT,Vector2i.DOWN])
    for i in 26:
        r.player_step(p,DT,[Vector2i.ZERO,0,[]])
    assert(p.cell==Vector2i(4,3) and p.queued.is_empty())
    r.bullets.clear()
    r.shoot(p,3,12)
    r.advance_bullets(1.)
    var popups=r.effects.filter(func(e):return e[1]=="damage" and e[8]==1)
    assert(popups.size()==1 and popups[0][3]==36 and not popups[0][7])

func check_arenas():
    var layouts=[]
    for stage in Raid.BOSS_COUNT:
        var tiles=Raid.Grid.tiles(stage)
        assert(Raid.Grid.CENTER in tiles and tiles.size()<55 and tiles not in layouts)
        layouts.append(tiles)
        var accessible=[tiles[0]]
        for c in accessible:
            for d in Raid.Grid.DIR:
                if c+d in tiles and c+d not in accessible:
                    accessible.append(c+d)
        assert(accessible.size()==tiles.size())
        var r=Raid.new()
        r.add_player(1,0)
        r.start(stage)
        for kind in 6:
            var distinct={}
            for beat in Raid.Grid.BEATS[stage][kind]:
                r.boss.target=Vector2i(2,2)
                r.boss.seed=11
                r.boss.beat=beat
                r.boss.side=beat%4
                for j in tiles.size():
                    var c=tiles[j]
                    if Raid.Grid.dangerous(stage,kind,c,r.boss,j%6+1):
                        distinct[c]=true
            assert(distinct.size()>=10 and distinct.size()<=tiles.size(),"coverage stage %d attack %d"%[stage,kind])

func check_party():
    for stage in Raid.BOSS_COUNT:
        var r=Raid.new()
        r.rng.seed=45
        for i in 4:
            r.add_player(i+1,i)
        r.start(stage,2)
        var actors=r.Mechanics.living_players(r)
        r.boss.hp=roundi(r.boss.max*.6)
        r.Mechanics.telegraph(r)
        var b=r.boss
        assert(b.mode=="core" and not b.goals.is_empty())
        var failure_cell=Vector2i.ZERO
        if stage in [0,4]:
            failure_cell=r.zones.keys().filter(func(c):return c not in b.pads)[0]
        elif stage==3:
            failure_cell=r.zones.keys().filter(func(c):return Raid.Grid.distance(c,b.pads[0])>1)[0]
        for p in actors:
            p.cell=failure_cell
        if stage==2:
            actors[1].cell=Vector2i(10,4)
        assert(not r.Mechanics.party_failures(r,actors).is_empty())
        for p in actors:
            if b.goals.has(p.peer):
                p.cell=b.goals[p.peer]
        assert(r.Mechanics.party_failures(r,actors).is_empty())
