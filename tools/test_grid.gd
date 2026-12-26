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
    r.step(DT,{1:[Vector2i.ZERO,0,[Vector2i.UP]]})
    check(p.cell==Vector2i(1,0) and Raid.shrine(p.cell)==0 and p.pos!=Raid.room_point(p.cell),"lobby grid input")
    r.step(1.,{1:[Vector2i.UP,0,[]]})
    check(p.cell==Vector2i(1,0) and p.pos==Raid.room_point(p.cell),"lobby boundaries")
    r.configure(1,0,true)
    r.configure(25,3,true)
    check(r.prepared() and q.role==3,"ready")
    r.configure(25,2,true)
    for k in 7:
        r.start(0)
        check(r.phase=="battle","start immediately")
        r.zones[c]=k
        r.step(DT,{1:[Vector2i.ZERO,0,Vector2i.RIGHT]})
        check(p.cell==c and p.pos!=Raid.point(c),"instant step")
        check(r.zones[c]==k and r.die_available(p,c)==0 and r.bullets.size()==maxi(1,k),"consume pips")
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
    check(r.phase=="loot" and r.stage==0,"post-boss loot")
    r.step(600.,{})
    check(r.phase=="loot","unlimited loot")
    for item in r.run.loot:
        for dx in range(-1,2):
            for dy in range(-1,2):
                if dx==0 and dy==0:
                    continue
                var tile=item.cell+Vector2i(dx,dy)
                check(r.can_enter(tile) and r.selectable_loot(tile)==item.id,"eight neighbors")
    p.cell=Vector2i(0,0)
    q.cell=Vector2i(2,2)
    r.step(DT,{1:[Vector2i.ZERO,4,[]]})
    check(p.pick==0 and q.pick==-1,"explicit selection")
    r.step(DT,{1:[Vector2i.ZERO,4,[]]})
    check(p.pick==-1,"cancel selection")
    r.step(DT,{1:[Vector2i.ZERO,4,[]],25:[Vector2i.ZERO,4,[]]})
    check(r.run.awards.values().has(0) and r.run.awards[1]!=r.run.awards[25],"lottery")
    check(r.phase=="report" and r.run.awards.size()==2,"report and one loot per player")
    r.vote(1,r.run.round,true)
    check(not p.depart,"ignore accidental double tap")
    r.step(Raid.REPORT_TIME+.01,{})
    check(r.phase=="report","no timeout")
    r.vote(1,r.run.round,true)
    r.vote(25,r.run.round-1,true)
    r.step(30.,{})
    check(r.phase=="report","wait for second vote and ignore stale packets")
    r.vote(1,r.run.round,false)
    r.vote(25,r.run.round,true)
    r.step(DT,{})
    check(r.phase=="report","withdraw vote")
    r.vote(1,r.run.round,true)
    r.step(DT,{})
    check(r.phase=="travel","travel before fight")
    r.step(Raid.TRAVEL_TIME+.01,{})
    check(r.phase=="battle" and r.stage==1 and p.counters==1 and p.damage==0,"continue resets encounter stats")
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
    r.add_player(1,0)
    r.add_player(2,1)
    r.start(2)
    r.reveal_loot()
    var host=r.party[1]
    host.cell=Vector2i(1,0)
    r.step(.02,{1:[Vector2i.ZERO,4,[]]})
    host.cell=Vector2i(4,0)
    r.step(10.,{})
    check(host.pick==2,"choice held after moving")
    r.step(.02,{1:[Vector2i.ZERO,4,[]]})
    check(host.pick==3,"reselect item")
    r.party.erase(2)
    r.step(DT,{})
    check(r.phase=="report" and host.items[3]==1,"disconnected players do not block rewards")
    r=Raid.new()
    r.rng.seed=32
    r.add_bots(4,[0,1,2,3],[2,2,2,2])
    for difficulty in 3:
        r.rng.seed=32
        r.start(difficulty%2,difficulty)
        var seen=[]
        var bursts={}
        var broken=false
        var moved=false
        for i in 45000:
            r.step(DT,{})
            if r.phase=="battle" and r.stage not in seen:
                seen.append(r.stage)
            if r.boss.mode=="core":
                bursts[r.stage]=true
            broken=broken or not r.run.holes.is_empty()
            moved=moved or r.boss.cell!=Raid.Grid.CENTER
            if r.phase in ["victory","defeat"]:
                break
        print(difficulty," ",seen," ",r.phase," ",r.run.time+r.clock)
        var expected=range(Raid.BOSS_COUNT).map(func(i):return (difficulty%2+i)%Raid.BOSS_COUNT)
        check(seen==expected,"order")
        check(bursts.size()==Raid.BOSS_COUNT and moved and broken,"boss patterns")
        check(r.phase=="victory","five bosses")
        check(r.party.values().all(func(a):return a.total>0 and a.damage>0),"damage totals")
    r.regroup()
    check(r.phase=="lobby" and r.party.is_empty(),"remove bots")
    print(checks," checks, failed=",failed)
    quit(int(failed))
