extends RefCounted

const CENTER=Vector2i(5,2)
const DIR=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const LABELS=[
    ["모루 강타","용암 균열","십자 단조","좌우 압착","쌍망치","화염 추적"],
    ["나비 궤적","달의 격자","은빛 날개","쌍월","꽃비","별 가루"],
    ["빈칸 개화","씨앗 십자","덩굴 띠","가시 원","뿌리 사다리","가시 미로"],
    ["쌍거울 선","방패 압박","반사 대각선","좌우 교차","거울 파편","격자 반사"],
    ["짝수 눈금","큰 눈금","작은 눈금","빈 눈금","홀수 눈금","굴러가는 주사위"]]
const CORE=["용광로 · 불씨 사이로 이동","월식 · 빛나는 대각선",
    "가시 정원 · 빈칸과 이전 가시 피하기","거울 방패 · 빛나는 방향 피해 감소","운명의 눈금"]
const REPEATS=[[2,3,2,2,3,2],[3,2,2,2,2,2],[2,2,3,2,2,2],[2,3,2,2,2,2],[2,2,2,2,2,3]]
const AREA=Rect2i(0,0,11,5)

static func valid(c):
    return AREA.has_point(c)

static func tiles():
    var out=[]
    for x in AREA.size.x:
        for y in AREA.size.y:
            if valid(Vector2i(x,y)):
                out.append(Vector2i(x,y))
    return out

static func front(c,side,origin=CENTER):
    var d=c-origin
    var n=DIR[side]
    return d.x*n.x+d.y*n.y>=1 and abs(d.x*n.y-d.y*n.x)<=1

static func dangerous(stage,kind,c,b,pip):
    var x=c.x
    var y=c.y
    var dx=abs(x-b.cell.x)
    var dy=abs(y-b.cell.y)
    var t=b.beat
    var k=b.seed
    var a=b.target
    var v=c-a
    var parity=(t+k)%2
    if kind==6:
        return front(c,b.side,b.cell)
    if kind==7:
        match stage:
            0: return (x+2*int(y/2)+k+2*t)%5!=0 or y==(k+t)%5
            1: return posmod(x-y*(1 if (k+t)%2==0 else -1)+t+k,4)!=0
            2: return c in b.roots or (pip==0 and (x+y)%2==parity) or (x+t)%5==k%5
            3: return (x+y+parity)%3==0 or (dy==2 if b.side%2==0 else dx==3)
            4:
                return pip==0 or (pip<b.face_threshold if t%2==0 else pip>b.face_threshold)
    match stage*6+kind:
        0: return abs(v.x)<=1 if t%2==0 else abs(v.x)<=3 and abs(v.x)>0 or abs(v.y)==0
        1: return x%2==parity or y==(k+t)%5
        2: return (dy==0 or dx<=1) if t%2==0 else dy==1 or dx in [2,3]
        3: return (x<=5)==(parity==0) and y!=2
        4: return dx%3!=t%3
        5: return abs(v.x)+abs(v.y)<=2 if t%2==0 else abs(v.x)+abs(v.y) in [2,3,4]
        6: return (x+y+k+t)%3==0 or (x-y+k-t)%4==0
        7: return (x+y)%2==parity
        8: return abs(dx-dy*2)<=1 if t%2==0 else abs(dx-dy*2)>1
        9: return abs(abs(v.x)-abs(v.y))==t%2 or abs(abs(10-x-a.x)-abs(v.y))==t%2
        10: return (x*7+y*3+k+t*2)%5<=2
        11: return (pip>=4 if t%2==0 else pip in [1,2,3]) or abs(v.x)+abs(v.y)<=1+t%2
    return false
