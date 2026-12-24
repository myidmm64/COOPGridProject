extends RefCounted

const CENTER=Vector2i(5,2)
const DIR=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const LABELS=[
    ["모루 강타","용암 균열","십자 단조","좌우 압착","쌍망치","화염 추적"],
    ["나비 궤적","달의 격자","은빛 날개","쌍월","꽃비","별 가루"],
    ["고드름 행렬","동결 지대","서리 십자","빙벽","눈보라","발자국"],
    ["분침 회전","초침","시차","역행","한밤의 종","태엽 감기"]]
const CORE=["용광로 · 불씨 사이로 이동","월식 · 빛나는 대각선","빙하 · 열린 행을 따라 이동","별시계 · 눈금"]
const REPEATS=[[1,2,1,2,2,1],[3,2,2,1,1,1],[3,1,1,2,3,2],[3,2,2,2,1,2]]
const AREA=Rect2i(0,0,11,5)

static func valid(c):
    return AREA.has_point(c) and (abs(c.x-5)>1 or abs(c.y-2)>1)

static func tiles():
    var out=[]
    for x in AREA.size.x:
        for y in AREA.size.y:
            if valid(Vector2i(x,y)):
                out.append(Vector2i(x,y))
    return out

static func front(c,side):
    var d=c-CENTER
    var n=DIR[side]
    return d.x*n.x+d.y*n.y>=2 and abs(d.x*n.y-d.y*n.x)<=1

static func dangerous(stage,kind,c,b,pip):
    var x=c.x
    var y=c.y
    var dx=abs(x-5)
    var dy=abs(y-2)
    var t=b.beat
    var k=b.seed
    var a=b.target
    var v=c-a
    var parity=(t+k)%2
    if kind==6:
        return front(c,b.side)
    if kind==7:
        match stage:
            0: return (x+2*int(y/2)+k+t)%4!=0
            1: return posmod(x-y*(1 if k%2==0 else -1)+t+k,3)!=0
            2: return y!=[1,2,3,2][t] and x!=[2,8][k%2]
            3: return pip%2!=parity
    match stage*6+kind:
        0: return abs(v.x)<=1
        1: return x%2==parity
        2: return dy==0 or dx<=1
        3: return (x<=5)==(parity==0) and dy!=2
        4: return dx%3!=t
        5: return abs(v.x)+abs(v.y)<=2
        6: return (x+y+k+t)%3==0
        7: return (x+y)%2==parity
        8: return abs(dx-dy*2)<=1 if t==0 else abs(dx-dy*2)>1
        9: return abs(v.x)==abs(v.y) or abs(10-x-a.x)==abs(v.y)
        10: return (x*7+y*3+k)%5<=2
        11: return pip>=4
        12: return (y+k+t)%3==0
        13: return max(abs(v.x),abs(v.y))<=1 or dy==2
        14: return x==a.x or y==a.y
        15: return dx>=3 if t==0 else dx<=3
        16: return (x+t+k)%4<=1
        17: return abs(v.x)+abs(v.y)<=1 or y==(a.y+2)%5
        18: return front(c,(k+t)%4) or front(c,(k+t+2)%4)
        19: return dx==t+2 or dy==t
        20: return pip%2==parity
        21: return (x+2*y+k-t)%4>=2
        22: return dy<=1
        23: return (x+2*t+k)%5<=2
    return false
