extends RefCounted

const SIZE = Vector2i(8,6)
const FAMILIES = ["불꽃","달빛","바람"]
# Each entry has a base stat, a percentage and a footprint. Families cycle by icon.
const ITEMS = [
    ["태양 송곳니","탄 피해",6,[0,1,2]],
    ["수정 열매","충전",5,[0]],
    ["바람 깃털","스킬 피해",9,[0,1]],
    ["붉은 나침반","탄 피해",5,[0,8]],
    ["폭풍 반지","충전",8,[0,1,8]],
    ["새벽 향유","스킬 피해",7,[0]],
    ["거인 망치","탄 피해",7,[0,1,2,9]],
    ["여우 장화","충전",7,[0,8,9]],
    ["모래시계","스킬 피해",12,[0,1,9]],
    ["그림자 비늘","탄 피해",4,[0]],
    ["푸른 별","충전",6,[0,1]],
    ["사슴 뿔","스킬 피해",13,[0,8,9,10]]
]
const LINKS = ["불꽃 + 달빛   탄 피해 +2%","달빛 + 바람   충전 +3%","바람 + 불꽃   스킬 피해 +4%"]
const EXTRA = [2,3,4]

static func footprint(item,rotation,anchor):
    var cells=[]
    var corner=Vector2i(10,10)
    for code in ITEMS[item][3]:
        var c=Vector2i(code%8,int(code/8))
        for i in rotation:
            c=Vector2i(-c.y,c.x)
        corner=corner.min(c)
        cells.append(c)
    for i in cells.size():
        cells[i]+=anchor-corner
    return cells

static func pieces(bag,skip=-1):
    var occupied={}
    for i in bag.size():
        if i!=skip:
            for c in bag[i].cells:
                occupied[c]=i
    return occupied

# Each pair of items earns one link, even when two edges touch.
static func links(bag,occupied,item,cells):
    var found={}
    for cell in cells:
        if not Rect2i(Vector2i.ZERO,SIZE).has_point(cell) or occupied.has(cell):
            return null
        for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
            var i=occupied.get(cell+d,-1)
            if i>=0 and bag[i].item%3!=item%3:
                found[i]=[0,0,2,1][item%3+bag[i].item%3]
    return found

static func stats(bag):
    var result=[0,0,0,0,0,0]
    var occupied={}
    for i in bag.size():
        var piece=bag[i]
        result[piece.item%3]+=ITEMS[piece.item][2]
        for k in links(bag,occupied,piece.item,piece.cells).values():
            result[k]+=EXTRA[k]
            result[k+3]+=1
        for c in piece.cells:
            occupied[c]=i
    return result

static func best(bag,item):
    var occupied=pieces(bag)
    var score=-INF
    var choice=[]
    for rotation in 4:
        var base=footprint(item,rotation,Vector2i.ZERO)
        for y in SIZE.y:
            for x in SIZE.x:
                var cells=[]
                for c in base:
                    cells.append(c+Vector2i(x,y))
                var adjacent=links(bag,occupied,item,cells)
                if adjacent==null:
                    continue
                var value=adjacent.size()*10.0-y-x*.21
                if value>score:
                    score=value
                    choice=cells
    return choice
# Select the placement that costs the fewest pieces if a full bag needs a swap.
static func plan(bag,item):
    var cells=best(bag,item)
    if not cells.is_empty():
        return {"cells":cells,"retire":[]}
    var occupied=pieces(bag)
    var replace=[]
    for rotation in 4:
        var base=footprint(item,rotation,Vector2i.ZERO)
        for x in SIZE.x:
            for y in SIZE.y:
                var attempt=[]
                var overlap=[]
                for d in base:
                    var c=Vector2i(x,y)+d
                    if not Rect2i(Vector2i.ZERO,SIZE).has_point(c):
                        break
                    attempt.append(c)
                    if occupied.has(c) and occupied[c] not in overlap:
                        overlap.append(occupied[c])
                if attempt.size()==base.size() and (cells.is_empty() or overlap.size()<replace.size()):
                    cells=attempt
                    replace=overlap
    replace.sort()
    replace.reverse()
    return {"cells":cells,"retire":replace}
