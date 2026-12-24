extends SceneTree
# Run with --headless --script res://tools/test_grid.gd
const Raid=preload("res://raid.gd")
const Bag=Raid.Bag
const Grid=Raid.Grid
const DT=1./60.
var checks=0

func check(ok,label):
    if not ok:
        push_error("FAIL "+label)
        quit(1)
    checks+=1

func ticks(r,n,command={}):
    for i in n:
        r.step(DT,command)

func _initialize():
    seed(421)
    var r=Raid.new()
    r.rng.seed=317
    r.add_player(1,0)
    r.add_player(25,2)
    var p=r.party[1]
    var q=r.party[25]
    for k in range(1,7):
        r.start(0)
        r.zones[Vector2i(3,2)]=k
        r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.RIGHT]})
        ticks(r,16)
        check(p.cell==Vector2i(3,2) and r.bullets.size()==k,"one step, pip count")
        ticks(r,42)
        check(p.damage==10*k and p.energy==1.25*k,"projectile impact")
        ticks(r,20,{1:[Vector2i.RIGHT,0,Vector2i.ZERO]})
        check(p.cell==Vector2i(3,2) and not p.moving,"center blocked")
    r.start(1)
    q.cell=Vector2i(3,3)
    q.pos=Raid.point(q.cell)
    r.zones[Vector2i(3,2)]=6
    r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.RIGHT],25:[Vector2i.ZERO,0,Vector2i.UP]})
    ticks(r,16)
    check(r.bullets.size()==12 and p.pips==q.pips,"simultaneous arrival")
    r.boss.mode="counter"
    r.boss.hazard=[p.cell]
    r.step(DT,{1:[Vector2i.ZERO,2,Vector2i.ZERO]})
    check(p.energy==8 and q.energy==0 and r.boss.mode=="rest" and p.cd[1]==5,"counter owner")
    p.energy=100
    r.step(DT,{1:[Vector2i.ZERO,8,Vector2i.ZERO]})
    check(p.energy==0 and p.cutin>0,"charged skill")
    q.hp=0
    ticks(r,146)
    check(q.hp==ceili(q.max*.3),"rescue")
    r.boss.hp=0
    r.step(DT,{})
    check(r.phase=="clear","clear window")
    ticks(r,180)
    check(r.phase=="bag" and p.choices.size()==3 and q.choices.size()==3,"independent offers")
    var ver=r.pack.version
    p.choices=[9,1,5]
    q.choices=[3,1,5]
    check(not r.place(25,ver,0,0,Vector2i.ZERO),"out of turn")
    check(r.place(1,ver,0,0,Vector2i.ZERO),"first piece")
    check(not r.place(1,ver,1,0,Vector2i.RIGHT),"reject duplicate")
    check(not r.place(25,ver+1,1,0,Vector2i.ZERO),"reject overlap")
    check(r.place(25,ver+1,3,1,Vector2i(2,0)),"move old item")
    check(r.place(25,ver+2,1,0,Vector2i(1,0)),"second piece")
    check(r.phase=="victory" and r.pack.stats==[6,5,0,1,0,0],"adjacency")
    r.start(2)
    r.zones[Vector2i(3,2)]=4
    r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.RIGHT]})
    ticks(r,60)
    check(p.damage==44 and is_equal_approx(p.energy,5.25),"applied team stats")
    var clone=Raid.new()
    var wire=var_to_bytes(r.state()).compress(FileAccess.COMPRESSION_DEFLATE)
    clone.read_state(bytes_to_var(wire.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE)))
    check(clone.state()==r.state(),"snapshot round trip")
    r.reward_phase()
    r.party.erase(1)
    r.step(DT,{})
    check(r.pack.turn==25,"disconnect")
    var full=[]
    for y in 6:
        for x in 8:
            full.append({"item":1,"cells":[Vector2i(x,y)]})
    var plan=Bag.plan(full,6)
    check(plan.retire.size()==4 and plan.cells.size()==4,"packed inventory")
    var cells=Grid.tiles()
    for stage in 4:
        r.start(stage)
        for kind in 8:
            var beats=Grid.REPEATS[stage][kind] if kind<6 else (1 if kind==6 else 4)
            for beat in beats:
                for key in 6:
                    var b={"side":key%4,"seed":key,"beat":beat,"target":cells[key*5]}
                    var safe=0
                    for c in cells:
                        if not Grid.dangerous(stage,kind,c,b,r.zones[c]):
                            safe+=1
                    check(safe>0 and safe<cells.size(),"stage %d attack %d beat %d"%[stage,kind,beat])
    print("Grid checks processed: ",checks)
    quit()
