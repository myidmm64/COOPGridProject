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
    check(not r.prepared(),"pending")
    r.configure(25,3,true)
    check(r.prepared() and q.role==3,"ready")
    r.configure(25,2,true)
    for k in 7:
        r.start(0)
        check(r.phase=="intro","boss intro")
        r.step(2.,{})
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
        check(r.zones[c]>0 and c in r.run.rolling,"roll")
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
    check(p.blocks==1,"successful counter")
    p.energy=100.
    r.skill(p)
    check(p.energy==0 and p.cutin>0,"skill")
    r.boss.hp=0
    r.step(DT,{})
    check(r.phase=="clear","clear animation")
    r.step(3.,{})
    check(r.phase=="intro" and r.stage==1 and p.counters==1,"direct next")
    r.step(2.,{})
    p.hp=0
    q.hp=0
    r.step(DT,{})
    check(r.phase=="defeat","wipe")
    r.retry()
    check(r.stage==1 and r.run.leg==1 and p.counters==1 and r.run.retries==1,"checkpoint")
    var clone=Raid.new()
    var wire=var_to_bytes(r.state()).compress(FileAccess.COMPRESSION_DEFLATE)
    clone.read_state(bytes_to_var(wire.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE)))
    check(clone.state()==r.state(),"state sync")
    r=Raid.new()
    r.rng.seed=32
    r.add_bots(4,[0,1,2,3])
    for difficulty in 3:
        r.start(difficulty%2,difficulty)
        var seen=[]
        var bursts={}
        var broken=false
        var moved=false
        for i in 24000:
            r.step(DT,{})
            if r.phase=="battle" and r.stage not in seen:
                seen.append(r.stage)
            if r.boss.mode=="core":
                bursts[r.boss.count]=true
            broken=broken or not r.run.holes.is_empty()
            moved=moved or r.boss.cell!=Raid.Grid.CENTER
            if r.phase in ["victory","defeat"]:
                break
        print(difficulty," ",seen," ",r.phase," ",r.run.time+r.clock)
        check(seen==[difficulty%2,1-difficulty%2],"order")
        check(bursts.has(5) and bursts.has(6) and moved and broken,"boss patterns")
        check(r.phase=="victory","two bosses")
        check(r.party.values().all(func(a):return a.total>0 and a.damage>0),"damage totals")
    r.regroup()
    check(r.phase=="lobby" and r.party.is_empty(),"remove bots")
    print(checks," checks, failed=",failed)
    quit(int(failed))
