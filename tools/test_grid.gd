extends SceneTree
const Raid=preload("res://raid.gd")
const DT=1./60.
var checks=0
var failed=false

func check(ok,label):
    checks+=1
    if not ok:
        failed=true
        push_error(label)

func _initialize():
    seed(421)
    var r=Raid.new()
    r.rng.seed=317
    r.add_player(1,0)
    r.add_player(25,2)
    var p=r.party[1]
    var q=r.party[25]
    var c=Vector2i(3,2)
    for k in 7:
        r.start(0,true)
        r.zones[c]=k
        r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.RIGHT]})
        check(p.cell==c and p.pos!=Raid.point(c),"instant step")
        check(r.zones[c]==0 and r.bullets.size()==maxi(1,k),"consume pips")
        r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.LEFT]})
        check(p.cell==c,"delay respected")
        for j in 11:
            r.step(DT,{})
        check(p.cell==Vector2i(2,2),"buffered turn")
        for j in 12:
            r.step(DT,{})
        r.restore()
        check(r.zones[c]>0 and c in r.pack.rolling,"roll")
    r.boss.cracks=[c]
    r.fracture()
    check(not r.can_enter(c),"broken tile")
    r.restore()
    check(r.can_enter(c),"new tile")
    r.bullets.clear()
    p.energy=0.
    r.boss.mode="counter"
    r.boss.hazard=[c]
    r.step(DT,{1:[Vector2i.ZERO,2,Vector2i.RIGHT]})
    check(p.energy==8 and q.energy==0 and r.boss.mode=="rest","move and counter")
    for i in 9:
        r.loot()
    check(p.level==4 and p.gold==108 and q.xp==0,"growth")
    r.reward_phase()
    check(r.place(1,p.version,0,0,Vector2i.ZERO,true),"buy")
    check(not r.place(1,p.version,0,0,Vector2i.ZERO,true),"duplicate")
    check(q.gold==108 and q.bag.is_empty() and p.gold==73,"private")
    check(r.place(1,p.version,1,0,Vector2i.ZERO,true) and p.stats[3]>0,"synergy")
    check(not r.place(1,p.version,2,0,Vector2i.ZERO,true),"insufficient gold")
    r.place(1,p.version,-1,0,Vector2i.ZERO)
    r.step(DT,{})
    check(r.phase=="bag","waiting")
    r.place(25,q.version,-1,0,Vector2i.ZERO)
    r.step(DT,{})
    check(r.phase=="battle" and not r.pack.farm,"boss entry")
    var clone=Raid.new()
    var wire=var_to_bytes(r.state()).compress(FileAccess.COMPRESSION_DEFLATE)
    clone.read_state(bytes_to_var(wire.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE)))
    check(clone.state()==r.state(),"state sync")
    r=Raid.new()
    r.rng.seed=32
    r.add_bots(4,[0,1,2,3])
    var kinds={}
    for stage in 2:
        r.start(stage)
        var waves={}
        var bursts={}
        var moved=false
        var broken=false
        var shop=false
        for i in 12000:
            r.step(DT,{})
            if r.pack.farm:
                waves[r.pack.wave]=r.pack.mobs.size()
                for m in r.pack.mobs:
                    kinds[m.kind]=true
            elif r.boss.mode=="core":
                bursts[r.boss.count]=true
            shop=shop or r.phase=="bag"
            broken=broken or not r.pack.holes.is_empty()
            moved=moved or r.boss.cell!=Raid.Grid.CENTER
            if r.phase in ["victory","defeat"]:
                break
        check(waves=={1:2,2:3,3:4},"wave counts")
        check(bursts.has(5) and bursts.has(6),"core sequences")
        print("stage ",stage," ",r.phase," in ",r.clock)
        check(shop and moved and broken and r.phase=="victory","full stage")
    check(kinds.size()==6,"all enemy types")
    print(checks," checks, failed=",failed)
    quit(int(failed))
