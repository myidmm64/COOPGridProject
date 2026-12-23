extends RefCounted

# Draw at native pixel resolution. The same sprites are enlarged in the party screen.
const INK = Color("0c0a17")
const CREAM = Color("f3d9c8")
const GOLD = Color("d3a161")
const PALETTE = [
    ["701c35","c52744","ff6d62","926878","debfc1","fff2d9"],
    ["154553","497e80","87ead1","3b314f","655372","a796b0"],
    ["432448","815180","d597dc","5b405e","8e6586","edacc2"],
    ["671c33","9f3347","e8ad68","98614d","d5a769","ffe3aa"]
]
var skies=[]
var axe
var image:Image
var random=RandomNumberGenerator.new()
var heroes=[]
var rigs=[]
var clips=[]
var enemies=[]
var grounds=[]
var icons=[]
var weapon=[]
var emblems=[]
var armed=[]

func begin(w,h):
    image=Image.create(w,h,false,Image.FORMAT_RGBA8)
    image.fill(Color.TRANSPARENT)

func rect(x,y,w,h,c):
    if w<=0 or h<=0:
        return
    var region=Rect2i(int(x),int(y),int(w),int(h)).intersection(Rect2i(0,0,image.get_width(),image.get_height()))
    if region.has_area():
        image.fill_rect(region,c)

func oval(x,y,w,h,c):
    for i in range(-int(h),int(h)+1):
        var r=roundi(w*sqrt(maxf(0,1.0-pow(i/(h+.22),2))))
        rect(x-r,y+i,2*r+1,1,c)

func stroke(x,y,u,v,c,size=1):
    var length=maxi(1,maxi(abs(u-x),abs(v-y)))
    for i in length+1:
        var f=float(i)/length
        rect(round(lerpf(x,u,f)),round(lerpf(y,v,f)),size,size,c)

func star(x,y,c,r=2):
    rect(x-r,y,2*r+1,1,c)
    rect(x,y-r,1,2*r+1,c)

func outlined():
    var copy=image.duplicate()
    for y in range(1,image.get_height()-1):
        for x in range(1,image.get_width()-1):
            if copy.get_pixel(x,y).a==0:
                continue
            for d in [Vector2i(0,1),Vector2i(0,-1),Vector2i(1,0),Vector2i(-1,0)]:
                if copy.get_pixel(x+d.x,y+d.y).a==0:
                    image.set_pixel(x+d.x,y+d.y,INK)

func texture():
    return ImageTexture.create_from_image(image)

# Pixel polygons use integer scanlines so the sprite stays crisp at native size.
func poly(points,c,mirror=false):
    var lo=999
    var hi=-999
    for i in range(1,points.size(),2):
        lo=mini(lo,points[i])
        hi=maxi(hi,points[i])
    for y in range(lo,hi):
        var xs=[]
        for i in range(0,points.size(),2):
            var j=(i+2)%points.size()
            var a=points[i+1]
            var b=points[j+1]
            if y<min(a,b) or y>=max(a,b):
                continue
            var x=lerpf(points[i],points[j],(y+.5-a)/(b-a))
            xs.append(roundi(image.get_width()-x if mirror else x))
        xs.sort()
        for i in range(0,xs.size()-1,2):
            rect(xs[i],y,maxi(1,xs[i+1]-xs[i]),1,c)

func pair(points,c):
    poly(points,c)
    poly(points,c,true)

func gem(x,y,r,c):
    poly([x-r,y,x,y-r-1,x+r,y,x,y+r+1],c)
    poly([x-r,y,x,y-r-1,x,y+1],c.lightened(.52))
    poly([x,y+1,x+r,y,x,y+r+1],c.darkened(.45))
    star(x,y,Color.WHITE,1)

func hero(k,step):
    begin(36,48)
    var p=PALETTE[k].map(func(s):return Color(s))
    var shade=Color("161328")
    var silk=Color("383044")
    var skin=Color("cb9081")
    var stride=step*3
    var y=abs(step)
    # Three-quarter stance with an asymmetric hem and windblown sash.
    for s in [-1,1]:
        var foot=16+s*(6+stride)
        var knee=16+s*(4+stride)+2
        var sole=43-maxi(0,step*s)*3
        stroke(16+s*2,27,knee,34,shade,4)
        stroke(knee,34,foot,sole-2,INK,3)
        stroke(knee+2,34,foot+2,sole-2,silk)
        rect(foot,sole-1,6,2,INK)
        rect(foot+1,sole-2,2,1,p[1])
        rect(knee,34,3,2,p[0])
        stroke(17+s*2,28,knee+2,33,silk)
    poly([15,16,23,18,19,29,10,35,2,34+stride,8,30],p[0])
    poly([15,17,17,26,6,32+stride,9,25],shade)
    stroke(3,34+stride,12,31,p[1])
    if k==2 or k==3:
        poly([13,20,21,20,26,38,20,35,18,29,13,39,4,41,11,30],p[0])
        poly([17,24,12,38,6,39,13,29],silk)
        stroke(8,39,15,32,p[2])
    poly([14,14+y,21,14+y,24,19,20,26,23,31,13,30,15,24,11,18],shade)
    poly([16,16,21,16,22,20,16,25],p[1] if k!=2 else p[3])
    poly([13,18,17,22,22,18,18,26,14,25],p[0])
    rect(14,25,8,2,INK)
    rect(18,25,3,1,GOLD)
    stroke(13,17+y,10,22,p[0],3)
    stroke(10,22,15,26,silk,2)
    stroke(21,17+y,23,22,p[0],3)
    stroke(23,22,27,21,silk,2)
    rect(26,21,2,2,skin)
    stroke(12,17,16,16,p[2])
    poly([16,14+y,19,8+y,24,10+y,23,15+y,20,17+y],skin)
    rect(21,12+y,3,1,INK)
    rect(22,12+y,1,1,p[2])
    poly([14,14+y,13,9+y,16,6+y,22,6+y,26,10+y,23,9+y,21,13+y,20,10+y,17,16+y],p[3])
    poly([13,12+y,15,7+y,20,5+y,24,7+y,26,10+y,20,8+y,17,10+y],p[4])
    stroke(16,7+y,21,6+y,p[5])
    stroke(14,9+y,13,13+y,p[2])
    match k:
        0:
            # Lacquered half-mask, long ivory crest, crimson scarf
            poly([16,7+y,12,2,18,5+y,22,6+y,26,2,25,9+y,22,11+y],p[4])
            stroke(22,7+y,25,3,p[5])
            poly([19,13+y,25,14+y,21,17+y,17,16+y],INK)
            stroke(22,13+y,24,12+y,p[1])
            poly([18,17,9,16,3,13+step,5,17+step,11,18,18,20],p[1])
            stroke(15,18,22,16,p[2])
            stroke(8,17,2,21+stride,p[0])
        1:
            poly([17,7,11,4,7,7,8,12,2,19+step,10,15,12,8],p[3])
            stroke(8,9,4,16+step,p[4])
            rect(12,6,3,3,GOLD)
            stroke(14,15,23,16,p[1],2)
            stroke(10,9,14,16,p[0],2)
            stroke(8,13,17,28,p[0],2)
            stroke(9,11,14,19,p[2])
        2:
            poly([3,12+y,12,8+y,18,3,28,10+y,33,11+y,16,13+y],shade)
            poly([6,11+y,18,3,28,10+y,19,8+y],p[0])
            stroke(5,12+y,31,11+y,p[2])
            stroke(10,13+y,8,24,p[4])
            stroke(14,13+y,12,24,p[3],2)
            rect(26,12+y,1,5,GOLD)
        3:
            poly([18,7,12,9,10,19,3,26,11,23,16,15],p[3])
            stroke(13,10,11,19,p[4],2)
            stroke(11,19,6,23,p[5])
            stroke(14,9,12,3,GOLD)
            stroke(22,7,24,3,GOLD)
            rect(14,15,2,4,GOLD)
    outlined()
    return texture()

func make_weapon(k):
    begin(32,24)
    var tint=Color(PALETTE[k][2])
    rect(2,11,25,2,Color("553645"))
    rect(5,11,22,1,GOLD)
    if k==0:
        rect(9,8,2,8,GOLD)
        rect(11,11,16,2,Color("b72f46"))
        stroke(11,12,28,11,CREAM)
        stroke(25,11,30,9,tint)
    elif k==1:
        for s in [-1,1]:
            stroke(8,11+s*10,18,11+s*6,tint)
            stroke(18,11+s*6,21,11,GOLD,2)
        rect(8,2,1,19,Color("866372"))
        poly([24,9,31,12,24,15],CREAM)
    elif k==2:
        stroke(13,11,23,5,GOLD)
        stroke(13,12,23,18,GOLD)
        gem(23,12,4,tint)
    else:
        for s in [-1,1]:
            stroke(17,11,20,11+s*5,GOLD,2)
            stroke(20,11+s*5,26,11+s*4,tint)
        gem(22,12,3,Color("ab3953"))
    outlined()
    return texture()

func make_axe():
    begin(76,64)
    rect(3,30,68,4,Color("553246"))
    rect(4,30,65,1,GOLD)
    for s in [-1,1]:
        poly([40,32,33,32+s*25,47,32+s*18,72,32+s*29,62,32+s*7,54,32],Color("493147"))
        poly([34,32+s*24,47,32+s*12,70,32+s*27,48,32+s*17],Color("79405b"))
        stroke(48,32+s*17,71,32+s*28,Color("e1bd9a"),2)
        stroke(53,32+s*7,64,32+s*16,GOLD)
    gem(50,32,7,Color("548aa1"))
    outlined()
    return texture()

func boss_sprite(k):
    begin(100,104)
    var deep=Color("171326")
    var mid=Color("40273c")
    var rim=ACCENTS[k]
    var bone=Color("d1aa95")
    if k==3:
        for j in 12:
            var d=Vector2.from_angle(j*PI/6)
            var at=Vector2(50,52)+d*31
            stroke(at.x,at.y,at.x+d.x*15,at.y+d.y*15,mid,3)
            gem(at.x+d.x*14,at.y+d.y*14,3,GOLD)
        for r in [39,37,34,29,27]:
            oval(50,52,r,r,[deep,GOLD,mid,rim,deep][[39,37,34,29,27].find(r)])
        for i in 24:
            var d=Vector2.from_angle(i*PI/12)
            var q=Vector2(50,52)+d*30
            stroke(q.x,q.y,q.x+d.x*5,q.y+d.y*5,deep if i%2 else GOLD,2)
        pair([50,52,22,22,41,47],rim)
        pair([50,68,21,52,50,37],GOLD)
        pair([50,64,24,52,50,42],deep)
        gem(50,52,12,Color("a72844"))
        oval(50,52,3,10,INK)
        rect(49,46,1,9,CREAM)
        outlined()
        return texture()
    if k==0:
        pair([48,53,35,62,28,78,17,92,38,92,47,72],deep)
        pair([48,67,31,71,26,84,38,79],mid)
        pair([50,79,35,67,24,32,50,38],deep)
        for j in 4:
            var y=43+j*6
            pair([49,y+8,30+j*2,y,47,y+4],mid)
            pair([48,y+8,34+j*2,y+3,47,y+6],rim)
        pair([31,38,14,36,6,71,20,75,29,58],deep)
        for j in 3:
            pair([7+j,24+j*8,28,30+j*6,39,44+j*4,11,37+j*7],mid)
            pair([7+j,24+j*8,27,30+j*6,36,40+j*4,21,31+j*7],rim)
        pair([14,50,25,58,12,56],GOLD)
        pair([50,44,35,31,36,16,50,21],deep)
        pair([41,32,19,21,14,3,23,13,37,18],GOLD)
        pair([41,31,21,18,19,11,37,21],mid)
        pair([50,25,38,15,46,17,50,7],rim)
        pair([47,33,38,27,46,30],CREAM)
        gem(50,48,6,rim)
    if k==1:
        # Mantle of a masked night moth
        pair([46,48,30,22,3,6,10,36,25,50,8,58,16,88,26,73,23,92,46,61],deep)
        for i in 4:
            pair([43,48,9+i*6,14+i*5,14+i*6,35+i*3],mid.lightened(.07*i))
        pair([40,42,4,7,29,22],rim)
        pair([41,54,12,59,16,80,19,63],rim)
        pair([41,56,27,65,26,86],mid)
        for x in [22,78]:
            gem(x,37,6,GOLD)
            gem(x,37,4,deep)
            gem(x,61,3,CREAM)
        pair([50,78,40,96,44,69,34,82,43,55,38,34,50,39],deep)
        pair([50,62,40,85,46,64,47,42],rim)
        pair([48,37,32,13,41,21],GOLD)
        pair([50,43,41,29,50,34],bone)
        pair([49,39,43,35,48,36],deep)
        gem(50,48,4,GOLD)
    if k==2:
        for i in range(-2,3):
            var x=50+i*18
            var y=4+abs(i)*12
            var side=1 if i<=0 else -1
            poly([50,79,x-side*4,y+24,x,y,x+side*4,y+14,x+side*18,y+25,50,58],Color("3a405b"))
            poly([50,72,x,y+22,x,y,x+side*6,y+19],rim)
            stroke(x,y,x+side*3,y+17,CREAM)
        pair([50,87,24,70,31,45,50,50],deep)
        pair([44,68,26,75,19,92,29,90],mid)
        pair([50,69,22,43,20,19,39,34,50,31],bone)
        pair([50,69,17,50,36,50,50,38],CREAM)
        pair([26,31,29,46,39,41],Color("922b40"))
        pair([47,55,32,46,44,49],deep)
        pair([48,56,33,55,41,57],Color("962942"))
        gem(50,42,4,rim)
        rect(47,61,6,2,INK)
        pair([50,77,28,60,32,71,20,75],Color("a9324a"))
    outlined()
    return texture()

const ACCENTS=[Color("e55f4c"),Color("dd7398"),Color("7fbbd4"),Color("d29b61")]
const HAZE=[Color("a05a53"),Color("885573"),Color("486986"),Color("99604e")]

func shrine(x,y,w,c):
    var r=int(w*.5)
    rect(x-r*.7,y-14,w*.7,91,c)
    for j in 3:
        var yy=y-j*18
        var a=r-j*w*.09
        rect(x-a*.52,yy-19,a*1.04,21,c)
        poly([x-a,yy-8,x-a*.62,yy-9,x,yy-26,x+a*.62,yy-9,x+a,yy-8,x+a*1.12,yy-13,x+a,yy-3,x-a,yy-3,x-a*1.12,yy-13],c)
        rect(x-a,yy-3,a*2,1,c.lightened(.08))
        for i in [-1,0,1]:
            rect(x+i*a*.24,yy-20,2,5,c.lerp(GOLD,.42))
    rect(x-1,y-77,2,22,c)

func lantern(x,y,s,c):
    for i in range(4,0,-1):
        var r=s*i
        oval(x,y,r,r+2,INK.lerp(c,.1+.17/i))
    oval(x,y,s,s*1.35,c)
    oval(x,y,s*.54,s*1.1,Color("ffc698"))
    for j in [-1,1]:
        rect(x-s,y+j*s,2*s+1,2,INK)
    rect(x,y+s,1,s*3,c)

func skyline(k):
    begin(640,360)
    random.seed=732+k
    var h=HAZE[k]
    var sky=Color("141127")
    for y in 240:
        var tone=sky.lerp(h,clampf((y-8)/140.,0,1))
        rect(0,y,640,1,tone.lerp(Color("edb294"),clampf((y-101)/140.,0,.57)))
    rect(0,240,640,120,INK)
    for i in range(73,0,-1):
        oval(289,104,i,i,image.get_pixel(288,104).lerp(Color("eda287"),.006))
    oval(289,104,50,50,h.lerp(Color("ffd4b1"),.71))
    for j in 6:
        var y=20+j*24
        for i in 42:
            var x=random.randi_range(-50,680)
            var v=y+sin(x*.03)*7+random.randi_range(-6,6)
            var tone=image.get_pixel(clampi(x,0,639),int(v)).lerp(sky,.28)
            oval(x,v,random.randi_range(11,72),random.randi_range(1,5),tone)
    for j in 3:
        var c=h.lerp(sky,.31+.21*j)
        for x in 640:
            var y=124+j*22+sin(x*.023+j*4)*13+sin(x*.063)*3+random.randf_range(-2,2)
            rect(x,y,1,230-y,c)
        shrine(90+j*126,134+j*13,65+j*8,c)
    var dark=Color("171421")
    for x in [12,369,617]:
        rect(x,41,9,174,dark)
        rect(x+8,48,1,150,h)
        rect(x-13,50,34,6,dark)
        rect(x-18,36,44,9,dark)
        rect(x-20,35,48,2,Color("6d3443"))
        for side in [-1,1]:
            var a=x+4+side*13
            rect(a,53,1,27,dark)
            lantern(a,83,4,Color("d44c49"))
    rect(0,182,640,2,dark)
    rect(0,187,640,1,dark)
    for x in range(0,640,35):
        rect(x,176,4,34,dark)
        rect(x-1,175,6,2,dark)
    rect(0,200,640,160,INK)
    rect(0,200,640,2,h)
    for i in 420:
        var x=random.randi_range(0,639)
        var y=random.randi_range(202,300)
        rect(x,y,random.randi_range(3,28),1,INK.lerp(h,random.randf_range(.05,.48)))
    return texture()

func ground(k):
    begin(640,360)
    random.seed=862+k
    var h=HAZE[k]
    var dark=Color("100f1d")
    var base=Color("242137").lerp(h,.19)
    image.fill(dark)
    for j in 18:
        var y=42+15*j
        for i in 9:
            var x=i*87-43*(j%2)
            var tile=base.lerp(h,random.randf_range(.015,.12))
            rect(x,y,86,14,tile)
            rect(x,y,86,1,tile.lightened(.05))
            for a in 12:
                rect(x+random.randi_range(1,68),y+random.randi_range(1,13),random.randi_range(1,20),1,tile.darkened(.11))
    for j in 760:
        var x=random.randi_range(13,626)
        var y=random.randi_range(54,295)
        var v=abs(x-321)/320.0
        var tone=base.lerp(h,random.randf_range(.08,.26)*(1-v*.65))
        rect(x,y,random.randi_range(2,27),1,tone)
    # Faded painted seal on the rain-soaked deck.
    for i in 600:
        var angle=TAU*i/600
        for r in [71,74,86]:
            var at=Vector2(320,175)+Vector2.from_angle(angle)*r
            if random.randf()>.23:
                rect(at.x,at.y,2,1,base.lerp(h,.35))
    for j in 8:
        var d=Vector2.from_angle(TAU*j/8)
        var at=Vector2(320,175)+d*81
        stroke(at.x-d.y*9,at.y+d.x*9,at.x+d.y*9,at.y-d.x*9,base.lerp(h,.34),2)
    for x in [0,613]:
        rect(x,0,27,360,dark)
        rect(x+4,0,18,360,Color("21192a"))
        rect(x+13,0,2,360,h.darkened(.46))
        for j in 4:
            var y=79+j*64
            rect(x+1,y-21,24,46,dark)
            lantern(x+13,y,4,Color("d75043"))
    for y in [44,302]:
        rect(0,y,640,5,dark)
        rect(0,y+2,640,1,h.darkened(.35))
        for i in range(32,620,66):
            rect(i,y-7,15,18,dark)
            rect(i+2,y-7,11,2,h)
            rect(i+5,y-3,5,3,Color("d0735f"))
            for j in 19:
                var dy=random.randi_range(8,55)
                rect(i+random.randi_range(-10,16),y+dy*(1 if y==44 else -1),random.randi_range(2,10),1,base.lerp(h,.65-dy*.01))
    return texture()

func relic(k):
    begin(32,32)
    var gold=Color("c57b4a")
    var blue=Color("74a0bc")
    var light=Color("a4d9d0")
    var purple=Color("ae8cc7")
    var red=Color("d66562")
    match k:
        0,9:
            for i in 21:
                var w=9-int(i*.38)
                rect(10+i*.22,5+i,w,1,CREAM if k==0 else purple)
                rect(11+i*.22,5+i,w*.4,1,Color.WHITE if k==0 else light)
            rect(8,4,14,5,gold)
            rect(10,5,10,2,GOLD)
            star(16,7,red,3)
        1,5:
            oval(16,19,9,9,blue if k==5 else red)
            oval(16,17,7,6,light if k==5 else Color("ff8993"))
            rect(11,14,3,4,CREAM)
            rect(13,6,6,6,gold)
            if k==1:
                oval(21,6,6,3,Color("90ea84"))
            else:
                rect(11,8,10,3,light)
                star(18,19,CREAM,4)
        2,7:
            for j in 5:
                stroke(6+j,24-j*2,22+j,17-j*3,light if j%2 else blue,3)
            stroke(4,26,21,11,CREAM,2)
            if k==7:
                rect(7,14,9,11,red)
                rect(4,21,14,6,gold)
                rect(6,13,11,3,GOLD)
        3,4,10:
            oval(16,17,10,10,gold)
            oval(16,17,8,8,GOLD)
            oval(16,17,6,6,INK)
            var c=[blue,purple,light][k%3]
            if k==3:
                stroke(11,22,21,12,red,2)
            else:
                oval(16,8,6,5,c)
            star(15,9,CREAM,3)
        6:
            stroke(6,24,21,9,gold,4)
            for i in 13:
                stroke(8+i,10+i,15+i,3+i,blue if i%9>2 else light,2)
            star(17,12,GOLD,3)
        8:
            for i in 17:
                var w=abs(8-i)
                rect(15-w,8+i,w*2+2,1,light)
                if i>11 or i<6:
                    rect(16-w,8+i,w*2,1,GOLD)
            for y in [5,24]:
                rect(6,y,20,3,gold)
        11:
            for s in [-1,1]:
                stroke(15,24,15+s*10,14,CREAM,3)
                rect(15+s*10,5,3,10,CREAM)
                rect(15+s*5,9,2,11,GOLD)
            oval(16,22,4,4,red)
            star(16,21,GOLD)
    outlined()
    return texture()

# Optional imported transparent PNGs, facing right. Fall back per frame.
func asset(key,fallback):
    var path="res://sprites/"+key+".png"
    if ResourceLoader.exists(path):
        var tex=load(path)
        if tex is Texture2D and tex.get_size()==fallback.get_size():
            return tex
    return fallback

# Horizontal, transparent frame strips in the same space as the existing poses.
func slice_clip(tex):
    var frames=[]
    if tex.get_height()!=48 or tex.get_width()%36!=0 or tex.get_width()>36*32:
        return frames
    for i in int(tex.get_width()/36):
        var frame=AtlasTexture.new()
        frame.atlas=tex
        frame.region=Rect2(i*36,0,36,48)
        frame.filter_clip=true
        frames.append(frame)
    return frames

func read_clips(stem):
    var result={}
    for action in ["idle","walk","attack","hurt"]:
        var path="res://sprites/"+stem+"_"+action+"_sheet.png"
        if not ResourceLoader.exists(path):
            continue
        var tex=load(path)
        if tex is Texture2D:
            var frames=slice_clip(tex)
            if not frames.is_empty():
                result[action]=frames
                continue
        push_warning("Expected a single strip of 1–32 frames, 36x48 each: "+path)
    return result

# A one-pixel, low-contrast upper rim keeps the dark uniforms visible on slate.
func edge_light(tex):
    var src=tex.get_image()
    if src.is_compressed():
        src.decompress()
    src.convert(Image.FORMAT_RGBA8)
    var result=src.duplicate()
    var size=src.get_size()
    for y in size.y-1:
        for x in range(1,size.x-1):
            if src.get_pixel(x,y).a>0:
                continue
            if src.get_pixel(x,y+1).a>0 or src.get_pixel(x+1,y).a>0:
                result.set_pixel(x,y,Color("c4c1e065"))
    return ImageTexture.create_from_image(result)

func build():
    for i in 12:
        icons.append(asset("gem"+str(i),relic(i)))
    for i in 4:
        var stem=["warrior","archer","mage","support"][i]
        var strips=read_clips(stem)
        emblems.append(asset("gem"+str(i+12),icons[i]))
        var integrated=ResourceLoader.exists("res://sprites/"+stem+"_strike.png")
        armed.append(integrated)
        if integrated:
            for action in ["attack","hurt"]:
                var suffix="_strike" if action=="attack" else "_recoil"
                var path="res://sprites/"+stem+suffix+".png"
                if not strips.has(action) and ResourceLoader.exists(path):
                    strips[action]=[edge_light(load(path))]
        clips.append(strips)
        heroes.append([asset(stem+"_idle",hero(i,0)),asset(stem+"_walk1",hero(i,1)),asset(stem+"_walk2",hero(i,-1))])
        if integrated:
            for f in 3:
                heroes[i][f]=edge_light(heroes[i][f])
        if strips.has("idle"):
            heroes[i][0]=strips.idle[0]
        weapon.append(asset(stem+"_weapon",make_weapon(i)))
        var sheet=load("res://sprites/"+stem+"_rig.png")
        var pieces=[]
        for n in 9:
            var part=AtlasTexture.new()
            part.atlas=sheet
            part.region=Rect2(n*52,0,52,48)
            part.filter_clip=true
            pieces.append(part)
        rigs.append(pieces)
    axe=asset("axe",make_axe())
    for k in 4:
        enemies.append(asset(["guardian","lune","seola","orr"][k],boss_sprite(k)))
        grounds.append(asset("court"+str(k),ground(k)))
        skies.append(grounds[k])
