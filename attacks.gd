extends RefCounted

const CENTER=Vector2i(5,2)
const DIR=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
const AREA=Rect2i(0,0,11,5)

# Holes here are permanent. The raid tracks collapsed floor separately.
const TERRAIN=[
    ["###########","###.###.###","###########","###.###.###","###########"],
    ["..#######..",".#########.","###########",".#########.","..#######.."],
    ["####.######","##.####.###","###########","###.####.##","######.####"],
    ["#####.#####","###########","###########","###########","#####.#####"],
    ["##.#####.##","###########",".#########.","###########","##.#####.##"]]
const MOVES=[
    ["용광로 분출","쌍망치 충격파","단층 파열","철판 압착","낙하 불덩이","용암 파도"],
    ["월광 가위","반월 파동","보름달과 삭","별빛 낙하","초승달 날개","달그림자"],
    ["가시 개화","정원 잠식","덩굴 사냥","독화분 파동","뿌리벽","씨앗 폭주"],
    ["방패 전진","거울 이중상","회전 반격","빛의 경계","거울 파편","왕의 대각선"],
    ["큰 눈의 심판","작은 눈의 심판","빈칸 압류","짝수 봉인","홀수 봉인","굴러오는 주사위"]]
const BEATS=[[3,2,1,2,2,3],[2,3,2,3,2,2],[2,3,2,3,2,2],[2,2,4,2,2,2],[2,2,2,2,2,3]]

static func tiles(stage=0):
    var cells=[]
    for y in AREA.size.y:
        for x in AREA.size.x:
            if TERRAIN[stage][y][x]=="#":
                cells.append(Vector2i(x,y))
    return cells

static func front(c,side,origin=CENTER,width=1):
    var d=c-origin
    var n=DIR[side]
    return d.x*n.x+d.y*n.y>=1 and abs(d.x*n.y-d.y*n.x)<=width

static func distance(a,b):
    return absi(a.x-b.x)+absi(a.y-b.y)

static func dangerous(stage,kind,c,b,pip):
    var dx=absi(c.x-b.cell.x)
    var dy=absi(c.y-b.cell.y)
    var target_offset=c-b.target
    var t:int=b.beat
    var seed_value:int=b.seed
    var parity=(t+seed_value)%2
    if kind==6:
        return front(c,b.side,b.cell)
    match stage:
        0:
            match kind:
                0: return posmod(c.x-t*2-seed_value,5)<3
                1: return dx+dy<=4 if t==0 else dx+dy>=3
                2: return absi(target_offset.x)<=1 or c.y==b.target.y
                3: return (c.x<=5)==(parity==0)
                4: return distance(c,b.target)<=3 or distance(c,Vector2i(10-b.target.x,4-b.target.y))<=2
                5: return posmod(c.y-t-seed_value,5)<3
        1:
            match kind:
                0: return posmod(c.x-c.y*(1 if t==0 else -1)-seed_value,5)<3
                1: return posmod(c.x+t*3-seed_value,11)<6
                2: return dx+dy>=4 if t==0 else dx+dy<=4
                3: return (c.x*3+c.y*2+seed_value+t*2)%7<4
                4: return (dx-dy*2)<=1 if t==0 else (dx-dy*2)>=-1
                5: return posmod(c.x+c.y+t*2+seed_value,6)<4
        2:
            match kind:
                0: return pip==0 or posmod(c.x+2*c.y+seed_value+t,5)<2
                1: return c in b.roots or (t+c.y)%3==0
                2: return distance(c,b.target)<=4 or absi(target_offset.y)==2
                3: return dx+dy in [t+1,t+2,t+3]
                4: return absi(target_offset.x)<2 or (c.y+t)%3==0
                5: return (c.x*2+c.y*3+seed_value+t)%7<4
        3:
            match kind:
                0: return front(c,b.side,b.cell,2)
                1: return absi(target_offset.x)<=1 or absi(c.x-(10-b.target.x))<=1
                2: return front(c,b.side,b.cell,3)
                3: return c.y<=2 if parity==0 else c.y>=2
                4: return dx in [1,2,4] or dy==0
                5: return posmod(c.x+c.y*(1 if t==0 else -1)+seed_value,5)<3
        4:
            match kind:
                0: return pip>=4 or (pip==0 and (c.x+t)%2==0)
                1: return pip>0 and pip<=3 or (pip==0 and (c.y+t)%2==0)
                2: return pip==0 or posmod(c.x+c.y+t+seed_value,4)<2
                3: return pip%2==0
                4: return pip%2==1 or (pip==0 and (c.y+t)%2==1)
                5: return posmod(c.x-t*3-seed_value,11)<6
    return false
