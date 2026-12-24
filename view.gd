extends Node2D

const Raid=preload("res://raid.gd")
const Atlas=preload("res://atlas.gd")
const Audio=preload("res://sound.gd")
const INK=Color("100f20")
const PANEL=Color("22233c")
const LINE=Color("555678")
const PALE=Color("b8b7d2")
const MILK=Color("fff0dc")
const GOLD=Color("e6be82")
const GREEN=Color("87d3b6")
const BLUE=Color("89c7ed")
const PINK=Color("e4a1b4")
const RED=Color("ed667b")
const CLASS=[Color("88cbd3"),GREEN,Color("c5a1ec"),PINK]
const LABELS=["쌍단검 · 근접","연사 · 원거리","폭발 · 원거리","증폭 · 중거리"]
const STATUS={"weave":"교차 광선","pollen":"꽃가루 소용돌이","frost":"빙결 전선","mirror":"거울 꽃","hands":"회전 십자","echo":"시간 잔상","rest":"주시","break":"빈틈","groggy":"그로기 ×1.8","blue":"전방 카운터!","rush":"돌진","core":"대지 붕괴","rain":"낙석","cleave":"도끼 베기","return":"뒤돌아 베기","slam":"지면 강타","quake":"외곽 폭발","leap":"도약 강타"}
var raid=Raid.new()
var art=Atlas.new()
var sound=Audio.new()
var me=1
var selected=0
var bot_count=3
var chosen=1
var vote_armed=false
const UI_SCALE=2.0
const ARENA_SCALE=4.0/3.0
const ARENA_VIEW=Transform2D(0,Vector2.ONE*ARENA_SCALE,0,Vector2.ZERO)
const PLAYER_SCALE=1.25
const BOSS_SCALES=[1.70,1.88,1.80,1.66]
var factor=UI_SCALE
var drawing_arena=false
var screen="title"
var connecting=false
var confirm_leave=false
var message=""
const SteamSession=preload("res://steam_session.gd")
var steam_room=SteamSession.new()
var steam_address=""
var help=false
var shake=0.0
var anim=0.0
var freeze=0.0
var buttons=[]
const PORTRAITS=preload("res://sprites/portraits.png")
var font=FontFile.new()

func _init():
    font.load_dynamic_font("res://Galmuri11.ttf")
    font.antialiasing=TextServer.FONT_ANTIALIASING_NONE
    font.hinting=TextServer.HINTING_NONE
    font.multichannel_signed_distance_field=false

func box(x,y,w,h,c):
    if w>0 and h>0:
        draw_rect(Rect2(round(x),round(y),round(w),round(h)),c)

func text_at(x,y,text,color=MILK,size=12,align=0,shadow=true):
    var content=str(text)
    if align!=0:
        x-=font.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*(.5 if align==1 else 1.0)
    var pt=Vector2(round(x),round(y+size))
    if shadow:
        draw_string(font,pt+Vector2(0,1),content,HORIZONTAL_ALIGNMENT_LEFT,-1,size,INK)
    draw_string(font,pt,content,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func center(x,y,text,color=MILK,size=12):
    text_at(x,y,text,color,size,1)

func rounded(x,y,w,h,c):
    box(x,y,w,h,c)

func panel(x,y,w,h,c=PANEL,border=LINE):
    box(x+2,y+2,w-4,h,Color("070612ac"))
    for inset in [0,1]:
        var color=border if inset==0 else c
        box(x+3,y+inset,w-6,h-inset*2,color)
        box(x+inset,y+3,w-inset*2,h-6,color)
        box(x+1+inset,y+1+inset,w-2-2*inset,h-2-2*inset,color)
    if w>=45:
        box(x+4,y+2,w-8,1,Color(border,.25))
        for side in [x+2,x+w-4]:
            box(side,y+2,2,2,GOLD if h>40 else border.lightened(.23))
            box(side,y+h-4,2,2,border.lightened(.22))

func button(x,y,w,h,caption,action,primary=false):
    var rect=Rect2(x,y,w,h)
    var hover=rect.has_point(get_local_mouse_position()/2.0)
    var c=Color("306078") if primary else Color("292944")
    panel(x,y,w,h,c.lightened(.18) if hover else c,Color.WHITE if hover else (BLUE if primary else LINE))
    text_at(x+w/2,y+(h-12)/2-2,caption,MILK,12,1,false)
    buttons.append([rect,action])

func bar(x,y,w,h,ratio,c):
    box(x,y,w,h,INK)
    box(x+1,y+1,w-2,h-2,Color("363452"))
    var fill=(w-2)*clampf(ratio,0,1)
    box(x+1,y+1,fill,h-2,c)
    box(x+1,y+1,fill,1,c.lightened(.48))
    if h>=7:
        box(x+1,y+h-3,fill,2,c.darkened(.27))

func spark(pos,c,size):
    box(pos.x-size,pos.y,2*size+1,1,c)
    box(pos.x,pos.y-size,1,2*size+1,c)

func layer(value):
    factor=value
    drawing_arena=value==ARENA_SCALE
    draw_set_transform_matrix(ARENA_VIEW if drawing_arena else Transform2D(0,Vector2.ONE*factor,0,Vector2.ZERO))

func render_point(pos: Vector2) -> Vector2:
    return ARENA_VIEW*pos if drawing_arena else pos*factor

func screen_to_arena(pos: Vector2) -> Vector2:
    return ARENA_VIEW.affine_inverse()*pos

func boss_display_point(at: Vector2, stage: int, zoom: float) -> Vector2:
    var half=art.enemies[stage].get_size() * zoom * ARENA_SCALE * .5
    var pixels=ARENA_VIEW*at
    var inside=pixels.clamp(Vector2(half.x+8,half.y+89),Vector2(1272-half.x,606-half.y))
    return screen_to_arena(inside)

func sprite(tex,pos,scale_factor=1.0,flip=false,tint=Color.WHITE,rotation_angle=0.0):
    scale_factor*=factor
    draw_set_transform(render_point(pos).round(),rotation_angle,Vector2(-scale_factor if flip else scale_factor,scale_factor))
    draw_texture(tex,-tex.get_size()*.5,tint)
    layer(factor)

const Flight=preload("res://flight.gd")
var pilots={}
var slump=0.
var dial_angle=0.
var axe_angle=0.
var boss_phase=0.
var preview=Flight.new()

func advance_flight(dt):
    if raid.phase not in ["battle","clear"]:
        pilots.clear()
        slump=0.
        return
    slump=lerpf(slump,float(raid.boss.mode=="groggy"),1-exp(-dt*11.))
    boss_phase+=dt*(1.-.83*slump)
    dial_angle+=dt*(.66+.32*cos(boss_phase*TAU*4))*(1.-slump)
    var arc=raid.boss.dir.angle()-.85
    if raid.boss.mode in ["cleave","return"]:
        arc+=-.53+2.76*pow(1-raid.boss.time/raid.boss.length,4)
    axe_angle=lerp_angle(axe_angle,arc,1-exp(-dt*28))
    for id in raid.party:
        if not pilots.has(id):
            var actor=Flight.new()
            actor.phase=raid.party[id].slot*1.73
            actor.last=raid.party[id].pos
            pilots[id]=actor
        pilots[id].advance(raid.party[id],dt,raid.phase=="clear")

func character(role,pos,zoom,aim):
    preview.draw_pose(self,role,pos,zoom,aim,anim*3+role)

func rainfall(limit=307):
    for i in 65:
        var x=fposmod(i*239+i*i*17-anim*(7+i%13),640)
        var y=fposmod(i*83+i*i*7+anim*(122+i%9*16),limit)
        var d=4+i%14
        draw_line(Vector2(x,y),Vector2(x-d*.11,y+d),Color("c9b9d4",.08+.035*(i%5)),.65)
    if limit>250:
        for i in 24:
            var f=fposmod(anim*1.7+i*.31,1)
            var pt=Vector2(36+i*179%569, 60+i*53%224)
            box(pt.x-6*f,pt.y,12*f,1,Color("96839e",.23*(1-f)))
            box(pt.x-3*f,pt.y-1,6*f,1,Color("96839e",.13*(1-f)))

func scenery(n):
    var ground=art.grounds[n]
    # Crop a 16:9 region from the original texture and scale both axes equally.
    var crop_size=Vector2(640,360)/1.2
    draw_texture_rect_region(ground,Rect2(0,0,640,360),Rect2(Vector2((640-crop_size.x)*.5,50),crop_size))
    box(0,44,640,260,Color("16132938"))
    if n==1:
        rainfall()
    else:
        for i in 52:
            var drift=anim*(13+i%14)
            var pos=Vector2(fposmod(i*137+12*sin(anim+i),640),fposmod(319+i*53+drift*(-1 if n==3 else 1),320))
            var col=Color([PINK,BLUE,MILK,GOLD][n],.22+i%3*.08)
            if n==2:
                spark(pos,col,1)
            else:
                box(pos.x,pos.y,2+i%3,1,col)
                box(pos.x+1,pos.y-1,1,1,col)

func title_screen():
    draw_texture_rect(art.skies[chosen],Rect2(-45,-12,500,281.25),false)
    box(0,0,640,360,Color("0c0c2124"))
    box(397,0,243,225,INK)
    panel(12,10,181,58,Color("101023e3"),LINE)
    center(102,15,"S T A R G R O V E",GOLD,10)
    center(102,29,"별숲 원정대",MILK,28)
    for side in [-1,1]:
        spark(Vector2(102+side*67,22),GOLD,2)
        box(102+side*57-5,22,10,1,LINE)
    var boss_pos=Vector2(289,120+round(sin(anim*2)*2))
    if chosen==0:
        sprite(art.axe,boss_pos+Vector2(-41,9),1.1,false,Color.WHITE,-2.18)
    sprite(art.enemies[chosen],boss_pos,1.38,true)
    draw_set_transform(Vector2(205,389),0,Vector2(2,.42))
    draw_circle(Vector2.ZERO,36,Color("101022a0"))
    layer(2)
    character(selected,Vector2(103,161),2.5,Vector2.RIGHT)
    for i in 9:
        spark(Vector2(103+52*cos(i*2.4),150+sin(anim+i)*40),Color(GOLD,.58),1)
    box(0,224,640,1,LINE)
    panel(194,197,191,25,INK,LINE)
    button(195,198,24,23,"‹","boss_prev")
    button(360,198,24,23,"›","boss_next")
    center(290,201,Raid.NAMES[chosen],MILK,11)
    box(0,225,640,135,Color("121326f7"))
    for i in 4:
        var x=15+i*94
        var rect=Rect2(x,231,88,68)
        var active=i==selected
        var col=CLASS[i]
        var hover=rect.has_point(get_local_mouse_position()/2.0)
        panel(x,231,88,68,INK.lerp(col,.14 if active else .05),col if active or hover else LINE)
        if active:
            spark(Vector2(x+78,241),GOLD,3)
        text_at(x+8,234,"0"+str(i+1),col,10)
        sprite(art.rigs[i][8],Vector2(x+45,256+int(active)*round(sin(anim*5))),1.0)
        center(x+44,279,Raid.ROLES[i],MILK if active else PALE)
        buttons.append([rect,"role"+str(i)])
    panel(397,12,228,287,Color("17172bf8"),LINE)
    box(397,12,3,38,CLASS[selected])
    sprite(art.emblems[selected],Vector2(426,32),.8)
    text_at(444,19,Raid.ROLES[selected],MILK,20)
    text_at(611,29,LABELS[selected],CLASS[selected],12,2)
    box(411,52,198,1,LINE)
    var skills=Raid.SKILLS[selected]
    var names=["좌클릭","우클릭","SPACE","E","패시브","R"]
    var descriptions=[skills[0],skills[1],"회피",skills[2],skills[3],skills[4]]
    var yy=61
    for i in 6:
        panel(411,yy,49,19,Color("2b2a44"))
        center(436,yy+1,names[i],GOLD if i==5 else PALE)
        text_at(469,yy+1,descriptions[i],MILK)
        yy+=24
        if i>=3:
            text_at(412,yy-2,skills[i+2],PALE,11)
            yy+=16
    box(411,256,198,1,LINE)
    button(409,263,24,24,"‹","prev")
    button(589,263,24,24,"›","next")
    center(511,267,"동료 봇   "+str(bot_count)+"명",MILK,12)
    button(15,311,177,35,"전투 시작   ENTER","solo",true)
    button(199,311,255,35,"Steam 멀티플레이","steam_menu")
    button(461,311,98,35,"도움말 F1","help")
    button(566,311,59,35,"♪ ON" if sound.enabled else "♪ OFF","mute")
    if message!="":
        center(101,207,message,RED,10)

func steam_screen():
    draw_texture(art.skies[chosen],Vector2.ZERO)
    box(0,0,640,360,Color("090815bd"))
    panel(120,59,400,245)
    center(320,76,"Steam 멀티플레이",GOLD,22)
    center(320,107,Raid.ROLES[selected]+"  ·  "+("Steam 연결됨" if steam_room.available else "Steam 연결 대기"),BLUE,11)
    if not connecting:
        button(140,101,23,22,"‹","steam_role_prev")
        button(477,101,23,22,"›","steam_role_next")
    if not connecting:
        button(140,129,360,34,"Steam 방 만들기","steam_host",true)
    center(320,174,"초대를 수락하거나 Steam 로비 ID를 붙여넣으세요",PALE,11)
    panel(140,195,247,30,INK,BLUE)
    center(263,202,steam_address if steam_address!="" else "Steam 로비 ID",MILK if steam_address!="" else PALE,11)
    if not connecting:
        button(395,195,105,30,"참가","steam_join")
    center(320,233,message,GOLD,10)
    button(140,259,360,29,"돌아가기","leave")

func lobby():
    draw_texture(art.skies[raid.stage],Vector2.ZERO)
    box(0,0,640,360,Color("090815bd"))
    panel(76,32,488,296)
    center(320,47,Raid.NAMES[raid.stage],GOLD,24)
    center(320,82,"Steam 로비  "+str(steam_room.lobby_id),BLUE,11)
    var status="Steam 친구 전용  ·  최대 4명" if me==1 else "방장이 시작하면 전투에 참가합니다"
    center(320,96,message if message!="" else status,PALE,10)
    for i in 4:
        var x=96+i*113
        panel(x,113,106,136,INK)
        if i>=raid.party.size():
            center(x+53,171,"대기 중",LINE)
            continue
        var id=raid.party.keys()[i]
        var p=raid.party[id]
        center(x+53,122,("방장" if id==1 else "P"+str(i+1))+(" · 나" if me==id else ""),GOLD)
        character(p.role,Vector2(x+53,197),1.6,Vector2.RIGHT)
        center(x+53,222,Raid.ROLES[p.role],CLASS[p.role])
    button(96,269,100,32,"방 나가기","leave")
    if me==1:
        button(203,269,102,32,"친구 초대","steam_invite")
        button(312,269,101,32,"로비 ID 복사","steam_copy")
        button(420,269,122,32,"시작  ·  봇 "+str(mini(4-raid.party.size(),bot_count))+"명","start",true)


func guide():
    buttons.clear()
    box(0,0,640,360,Color("090815a8"))
    panel(58,22,524,315)
    center(320,36,"원정 수첩",GOLD,24)
    var guide_rows=[
        ["전투","WASD 이동 · 마우스 조준 · 좌클릭 유지로 연속 공격"],
        ["생존","SPACE로 회피 · E 특수기 · R 궁극기 · M 소리"],
        ["방향","보스 금색 부채꼴은 정면, 초록색은 후방 피해 +30%"],
        ["카운터","파란 돌진 예고가 보이면 정면에서 보스를 조준하고 우클릭"],
        ["붕괴","기둥 뒤 초록색 영역으로 이동하세요. 붕괴 후 전장이 좁아집니다."],
        ["그로기","무력화가 가득 차면 4.3초간 피해 1.8배 · 기믹 중에는 대기"],
        ["충전","공격 적중, 카운터, 핵심 기믹 성공으로 궁극기 충전"],
        ["보상","중복 선택 시 추첨 · 미당첨 및 미투표 시 남은 장비 중 하나 지급"],
        ["협동","Steam 친구 초대 또는 로비 ID로 참가 · 자동 부활 없음 · 전멸 시 재도전"]
    ]
    for i in guide_rows.size():
        text_at(80,76+i*23,guide_rows[i][0],GREEN)
        text_at(155,76+i*23,guide_rows[i][1],MILK)
    button(243,292,154,30,"닫기   F1","help",true)

func sector(pos,angle,spread,radius,tint):
    var points=PackedVector2Array([pos])
    for j in 29:
        points.append(pos+Vector2.from_angle(angle-spread+2*spread*j/28.0)*radius)
    draw_colored_polygon(points,Color(tint,.21))
    draw_arc(pos,radius,angle-spread,angle+spread,36,tint,2)

func strike_warning(h):
    if h.time>h.lead:
        return
    var f=clampf(1-h.time/h.lead,0,1)
    var at=h.at
    var c=[Color("ffb373"),Color("ffd2d7"),Color("e5f6ff"),GOLD][raid.stage]
    match h.kind:
        "line","dash":
            var n=h.dir.orthogonal()*h.width
            var end=at+h.dir*h.size
            draw_colored_polygon(PackedVector2Array([at-n,at+n,end+n,end-n]),Color(RED,.32))
            for signum in [-1,1]:
                draw_line(at+n*signum,end+n*signum,Color("893d42"),3)
                draw_line(at+n*signum,end+n*signum,c,1)
            draw_line(at,at.lerp(end,f),Color(c,.56),5)
            if h.kind=="dash":
                for k in range(1,6):
                    var tip=at.lerp(end,k/6.0)
                    for j in [-1,1]:
                        draw_line(tip,tip-h.dir*12+n*.38*j,MILK,3)
        "disc":
            draw_circle(at,h.size,Color(RED,.27))
            draw_circle(at,h.size*f,Color(c,.29))
            draw_arc(at,h.size,0,TAU,48,Color("893d42"),4)
            draw_arc(at,h.size,0,TAU,48,c,2)
            spark(at,c,5)
        "arc":
            sector(at,h.dir.angle(),h.width,h.size,RED)
            sector(at,h.dir.angle(),h.width,maxf(1,h.size*f),c)
            for j in [-1,1]:
                draw_line(at,at+h.dir.rotated(j*h.width)*h.size,c,2)
        "shot":
            for j in h.count:
                var d=Raid.Attacks.ray(h,j)
                draw_dashed_line(at+d*9,at+d*142,Color(c,.8),2,6)
                draw_circle(at+d*(18+f*72),4,c)

func warnings():
    var b=raid.boss
    var area=raid.field()
    var shade=Color("130e2088") if b.edge>0 else Color("130e2033")
    box(0,132,960,area.position.y-132,shade)
    box(0,area.end.y,960,466-area.end.y,shade)
    box(0,area.position.y,area.position.x,area.size.y,shade)
    box(area.end.x,area.position.y,960-area.end.x,area.size.y,shade)
    draw_rect(area,Color("f39660") if b.edge>0 else Color(GOLD,.38),false,1.5)
    for h in b.strikes:
        strike_warning(h)
    for z in raid.zones:
        var tint=RED if z[5]==0 else BLUE
        var r=z[1]
        if z[4]>0:
            box(0,66,960,400,Color(RED,.19))
            draw_circle(z[0],z[4],Color(GREEN,.27))
            draw_arc(z[0],z[4],0,TAU,70,GREEN,2)
        else:
            draw_circle(z[0],r,Color(tint,.18))
            draw_circle(z[0],r*(1-z[2]/z[3]),Color(tint,.23))
            draw_arc(z[0],r,0,TAU,54,tint,2)
    if b.mode=="blue" or b.mode=="rush":
        var normal=b.dir.orthogonal()*31
        draw_colored_polygon(PackedVector2Array([b.pos+normal,b.target+normal,b.target-normal,b.pos-normal]),Color("4481cb78"))
        for side in [-1,1]:
            draw_line(b.pos+normal*side,b.target+normal*side,BLUE,2)
        for i in 3:
            var pt=b.pos.lerp(b.target,.25+i*.25)
            draw_line(pt,pt-b.dir*8+normal*.4,BLUE,2)
            draw_line(pt,pt-b.dir*8-normal*.4,BLUE,2)
    elif b.mode in ["cleave","return"]:
        sector(b.pos,b.dir.angle(),1.38,191,RED)
        sector(b.pos,b.dir.angle(),1.38,191*(1-b.time/b.length),RED)
    var progress=clampf(1-b.time/b.length,0,1)
    if b.mode=="weave":
        var vertical=b.beat%2==0
        for i in range(0,8):
            var axis=i*140+b.angle*70
            if vertical:
                box(axis-35,66,70,400,Color(PINK,.32))
                box(axis-35*progress,66,70*progress,400,Color(RED,.45))
                for j in [-35,35]:
                    box(axis+j,66,2,400,PINK)
            else:
                box(0,axis-35,960,70,Color(PINK,.32))
                box(0,axis-35*progress,960,70*progress,Color(RED,.45))
                for j in [-35,35]:
                    box(0,axis+j,960,2,PINK)
    elif b.mode=="pollen":
        for i in 16:
            var d=Vector2.from_angle(b.angle+i*TAU/16)
            draw_dashed_line(b.pos+d*48,b.pos+d*155,Color(PINK,.87),2,7)
    elif b.mode=="frost":
        var y=b.target.y
        box(0,66,960,y-49-66,Color(RED,.43))
        box(0,y+49,960,466-y-49,Color(RED,.43))
        box(0,y-49,960,98,Color(BLUE,.28))
        for j in [-49,49]:
            box(0,y+j,960,3,BLUE)
            for i in 30:
                spark(Vector2(i*34,y+j),MILK,3)
    elif b.mode=="hands":
        for i in 4:
            var a=b.angle+i*PI/2
            sector(b.pos,a,.34,1040,RED)
            draw_line(b.pos,b.pos+Vector2.from_angle(a)*1050,Color(GOLD,.7),3)
        draw_circle(b.pos,22,RED)
    if b.mode=="core" and raid.stage>0:
        box(0,66,960,400,Color("48273466"))
        var mine=raid.party[me]
        if raid.stage==3:
            draw_arc(Raid.CENTER,118,0,TAU,72,GOLD,2)
            draw_line(Raid.CENTER,raid.objective(mine),GOLD,6)
        for i in b.core.size():
            var pt=b.core[i]
            var active=i==(mine.slot if raid.stage==2 else b.beat)
            var col=GREEN if active else PALE
            if raid.stage==2 and not raid.party.values().any(func(p):return p.slot==i):
                continue
            if raid.stage!=2 and i<b.beat:
                continue
            if raid.stage!=2 and i>b.beat:
                draw_dashed_line(b.core[i-1],pt,PALE,2,6)
            draw_circle(pt,55,Color(col,.38 if active else .09))
            draw_arc(pt,55,0,TAU,56,col,3 if active else 1)
            if active:
                draw_arc(pt,59,-PI/2,-PI/2+TAU*(1-progress),60,GOLD,4)
            for k in 8:
                spark(pt+Vector2.from_angle(k*PI/4+anim*.55)*48,col,3)
            center(pt.x,pt.y-14,("P" if raid.stage==2 else "")+str(i+1),col,20)
        if mine.hp>0 and not raid.core_safe(mine):
            draw_dashed_line(mine.pos,raid.objective(mine),GREEN,2,5)
    elif b.mode=="core":
        box(0,66,960,400,Color(RED,.28))
        for rock in b.core:
            var d=b.pos.direction_to(rock)
            var start=rock+d*21
            var end=rock+d*450
            var n=d.orthogonal()
            var w=tan(asin(26.0/b.pos.distance_to(rock)))
            var a=n*w*start.distance_to(b.pos)
            var c=n*w*end.distance_to(b.pos)
            draw_colored_polygon(PackedVector2Array([start+a,end+c,end-c,start-a]),Color(GREEN,.53))
            draw_line(start+a,end+c,GREEN,2)
            draw_line(start-a,end-c,GREEN,2)
            draw_circle(rock,26,INK)
            for j in 4:
                panel(rock.x-20+j*2,rock.y-18-j*9,40-j*4,17,Color("485673"),BLUE)
            spark(rock-Vector2(0,32),GOLD,6)
        draw_arc(b.pos,140*(1-b.time/b.length),0,TAU,80,RED,3)

func boss_art():
    var b=raid.boss
    var pos=b.pos
    var angle=b.dir.angle()
    var tint=Color("4cbdff") if b.mode=="blue" else GOLD
    draw_arc(pos,60,0,TAU,80,Color("58364488"),4)
    sector(pos,angle,1.01,60,tint)
    draw_arc(pos,60,angle+PI-1.01,angle+PI+1.01,35,GREEN,3)
    var tip=pos+b.dir*73
    var side=b.dir.orthogonal()*6
    draw_set_transform(render_point(pos),0,Vector2(1,.37)*factor)
    draw_circle(Vector2.ZERO,34,Color("12152794"))
    layer(factor)
    var scale_factor=BOSS_SCALES[raid.stage]
    var color=Color(1.45,1.16,1.2) if b.flash>.04 else Color.WHITE
    var rot=sin(anim*3)*.014
    var offset=Vector2(0,-13+sin(anim*4)*2)
    if b.mode=="groggy":
        for k in 3:
            spark(pos+Vector2(cos(anim*4+k*2.1)*18,-43+sin(anim*4+k*2.1)*4),GOLD,3)
    if b.mode=="blue":
        draw_circle(pos,46,Color(BLUE,.2+.08*sin(23*anim)))
        color=Color(.64,1.09,1.48)
    var jolt=Vector2(sin(anim*335),cos(anim*277))*shake
    if b.mode=="leap":
        var t=1-b.time/b.length
        pos-=Vector2(0,sin(t*PI)*70)
    if raid.stage==0:
        sprite(art.axe,boss_display_point(pos+Vector2(0,-16),raid.stage,scale_factor)+Vector2.from_angle(axe_angle)*32*scale_factor/1.4+jolt,scale_factor/1.4,false,Color.WHITE,axe_angle)
    if raid.stage==1:
        offset.y+=sin(anim*6)*6
        scale_factor+=sin(anim*7)*.035
        for j in 8:
            spark(pos+Vector2.from_angle(anim+j*PI/4)*56,PINK,2)
    color=color.lerp(Color(.82,.78,1),slump)
    var wind=clampf(1-b.time/maxf(.01,b.length),0,1)
    var attack=0.0 if b.mode in ["groggy","rest","break","core"] else sin(wind*PI)
    var pulse=sin(anim*3)
    var size_pulse=1.0
    match raid.stage:
        0:
            offset+=b.dir*(-9*attack)
            rot+=b.dir.x*.15*attack
            size_pulse+=pulse*.018-attack*.026
        1:
            rot+=.07*sin(anim*7+wind*TAU)
            offset.y+=3*cos(anim*7)
        2:
            offset.y-=abs(sin(anim*2.4))*6
            size_pulse+=.035*attack
            rot+=.08*b.dir.x*attack
        3:
            rot=dial_angle
            for i in 12:
                spark(pos+offset+Vector2.from_angle(i*TAU/12)*62,GOLD,3 if int(anim*4)%12==i else 1)
    scale_factor*=lerpf(size_pulse,.96,slump)
    offset.y=lerpf(offset.y,1.,slump)
    if raid.stage!=3:
        rot=lerp_angle(rot,.23,slump)
    var facing=-1 if b.dir.x<0 and raid.stage in [0,2] else 1
    var enemy=art.enemies[raid.stage]
    draw_set_transform(render_point(boss_display_point(pos+offset+jolt,raid.stage,scale_factor)),rot,Vector2(facing,1)*scale_factor*factor)
    draw_texture(enemy,-enemy.get_size()*.5,color)
    layer(factor)
    draw_arc(b.pos,60,angle-1.01,angle+1.01,35,Color(tint,.74),2)
    draw_arc(b.pos,60,angle+PI-1.01,angle+PI+1.01,35,Color(GREEN,.74),2)
    draw_colored_polygon(PackedVector2Array([tip,tip-b.dir*11+side,tip-b.dir*11-side]),tint)

func combatants():
    for id in raid.party:
        var p=raid.party[id]
        var at=p.pos
        var c=CLASS[p.role]
        if p.hp<=0:
            draw_circle(at,Raid.RESCUE_RANGE,Color("21454266"))
            draw_arc(at,Raid.RESCUE_RANGE,0,TAU,48,GREEN,2)
            var ghost=pilots.get(id,preview)
            ghost.draw_pose(self,p.role,Vector2(at.x,maxf(at.y-19,143)),PLAYER_SCALE,p.aim,ghost.phase)
            spark(at-Vector2(0,36),MILK,5)
            center(at.x,at.y+12,"구조 "+str(int(100*p.down/Raid.RESCUE_TIME))+"%",GREEN)
            bar(at.x-24,at.y+30,48,5,p.down/Raid.RESCUE_TIME,GREEN)
            continue
        draw_set_transform(render_point(at+Vector2(0,7)),0,Vector2(1,.4)*factor)
        draw_circle(Vector2.ZERO,15,Color("10162f82"))
        layer(factor)
        if id==me:
            draw_arc(at,16,0,TAU,28,GREEN,1)
            draw_line(at+p.aim*17,at+p.aim*22,MILK,2)
        var pilot=pilots.get(id,preview)
        var wave=pilot.phase
        var draw_y=maxf(at.y-19,143)
        var hover=Vector2(at.x,draw_y)
        draw_set_transform(render_point(at+Vector2(0,4)),0,Vector2(1,.31)*factor)
        draw_arc(Vector2.ZERO,15+2*sin(wave),0,TAU,24,Color(c,.75),2)
        layer(factor)
        for j in 4:
            var t=fposmod(anim*.88+j*.25,1.)
            spark(at+Vector2(16*cos(wave+j*4),4-t*23),Color(c,.65*(1-t)),1.5)
        pilot.draw_pose(self,p.role,hover,PLAYER_SCALE,p.aim,wave,Color.WHITE,true)
        if pilot.thrust>.01 and p.role==0:
            var a=p.aim.angle()
            for j in 3:
                var side=-1 if j==1 else 1
                draw_arc(hover+p.aim.orthogonal()*side*6,39+j*5,a-1.12+side*.32,a+1.12+side*.32,20,Color([MILK,c,BLUE][j],pilot.thrust*.88),3-j*.75)
        bar(at.x-15,at.y+15,30,4,float(p.hp)/p.max,c)
        if raid.party.size()>1:
            var w=63 if id<0 else 24
            var upper_limit=218 if raid.party.values().any(func(member):return member.cutin>0) else 139
            var yy=draw_y-57 if draw_y>upper_limit else at.y+21
            rounded(at.x-w*.5,yy,w,16,Color("0a0815c7"))
            center(at.x,yy+1,"P"+str(p.slot+1)+(" · BOT" if id<0 else ""),MILK if id==me else c,11)
    for shot in raid.bullets:
        var pos=shot[0]
        var enemy=shot[2]==0
        if not enemy:
            pos.y-=32*clampf((1.55-shot[5])*-4+1,0,1)
        var c=[RED,PINK,BLUE,GOLD][raid.stage] if enemy else {"arrow":GREEN,"magic":Color("9e74b5"),"star":GOLD,"seed":PINK}.get(shot[4],BLUE)
        var d=shot[1].normalized()
        var size=7 if enemy else 4
        draw_line(pos,pos-d*17,Color(c,.18),size)
        draw_line(pos,pos-d*14,c,2)
        if enemy:
            draw_circle(pos,size+3,RED)
        else:
            spark(pos,Color(c,.45),size+4)
        draw_circle(pos,size+1,INK)
        var n=d.orthogonal()*size
        draw_colored_polygon(PackedVector2Array([pos+d*size*1.8,pos+n,pos-d*size*1.8,pos-n]),c)
        draw_line(pos-d*size,pos+d*size,MILK,2)

func particles():
    for e in raid.effects:
        var pos=e[0]
        var t=1-e[4]/e[5]
        var c=Color(e[2],clampf(2-2*t,0,1))
        if e[1]=="laser":
            draw_line(pos,e[6],Color(c,.23*(1-t)),19*(1-t))
            draw_line(pos,e[6],c,8*(1-t))
            draw_line(pos,e[6],Color(MILK,c.a),2)
        if e[1]=="cut":
            var a=e[6].angle()
            draw_arc(pos,e[6].length()*(.82+.18*t),a-e[7],a+e[7],40,c,8*(1-t))
        if e[1]=="sweep":
            draw_arc(pos,165+t*26,e[6].angle()-1.38,e[6].angle()+1.38,48,c,10*(1-t))
        if e[1]=="bolt":
            draw_line(pos,e[6],c,6*(1-t))
            draw_line(pos,e[6],Color(MILK,c.a),2)
        if e[1]=="burst":
            var theme=[Color("efa66a"),PINK,BLUE,GOLD][raid.stage]
            for i in 12:
                var d=Vector2.from_angle(i*TAU/12+.35*t)
                var at=pos+d*(12+42*t)
                match raid.stage:
                    0: box(at.x,at.y-24*sin(PI*t),5,5,Color(theme,1-t))
                    1: spark(at,Color(theme,1-t),5*(1-t))
                    2: draw_line(at,at+d*17,Color(theme,1-t),3)
                    3: draw_line(at,at+d.orthogonal()*9,Color(theme,1-t),2)
        if e[1]=="ring":
            draw_arc(pos,maxf(1,e[6].x*t),0,TAU,60,c,4*(1-t))
        if e[1]=="hit":
            if t<.25:
                spark(pos,Color(MILK,1-t*4),12)
            for i in 7:
                var d=Vector2.from_angle(i*TAU/7+t)
                draw_line(pos+d*t*31,pos+d*(t*31+12*(1-t)),c,1.4)
            draw_line(pos-Vector2(39,13)*(1-t),pos+Vector2(39,13)*(1-t),Color(RED,c.a),2)
        if e[3]!="":
            center(pos.x,pos.y-22-24*t,e[3],c,18 if e[1]=="text" else 12)

func skill_icon(at,p,i):
    var c=[CLASS[p.role],BLUE,GREEN,CLASS[p.role],GOLD][i]
    var x=at.x
    var y=at.y
    var remaining=p.cd[i] if i<4 else 100-p.energy
    var ready=remaining<=0 and p.hp>0
    var bg=INK.lerp(c,.25 if ready else .08)
    panel(x-11,y-11,23,23,bg,c if ready else LINE)
    if i==0:
        sprite(art.emblems[p.role],at,.62)
    elif i==1:
        for side in [-1,1]:
            var tip=at+Vector2(0,-8)
            var outer=at+Vector2(side*8,-5)
            var base=at+Vector2(0,8)
            draw_colored_polygon(PackedVector2Array([tip,outer,outer+Vector2(0,6),base]),BLUE if side>0 else Color("6691b2"))
            draw_line(outer,base,MILK,1)
        spark(at-Vector2(0,2),MILK,4)
    elif i==2:
        sprite(art.icons[2],at,.58)
    elif i==3:
        if p.role==0:
            draw_arc(at,7,-2.3,2.7,18,MILK,2)
            sprite(art.emblems[0],at,.48)
        elif p.role==1:
            for j in [-.55,0,.55]:
                var tip=at+Vector2.from_angle(j-.75)*9
                draw_line(at-Vector2.from_angle(j-.75)*7,tip,MILK,1)
                spark(tip,GREEN,1)
        elif p.role==2:
            for j in [-3,0,3]:
                draw_line(at+Vector2(j,3),at+Vector2(j+6,-7),c,2)
            draw_circle(at+Vector2(-2,3),5,MILK)
            spark(at+Vector2(-2,3),c,3)
        else:
            box(x-4,y-6,11,3,PINK)
            for j in [-4,5]:
                box(x+j,y-4,2,9,MILK)
                draw_circle(Vector2(x+j-2,y+4),3,PINK)
    else:
        sprite(art.icons[10],at,.62)
    if not ready:
        box(x-10,y-10,21,21,Color("1b1932d9"))
        if p.hp>0:
            var label=str(int(p.energy))+"%" if i==4 else (str(ceili(remaining)) if remaining>=1 else "%.1f"%maxf(.1,remaining))
            center(x,y-8,label,MILK,11)
    if i==4:
        bar(x-10,y+7,21,4,p.energy/100.,c)

func cutins():
    var row=0
    var size=PORTRAITS.get_size()/2
    for p in raid.party.values():
        if p.cutin<=0:
            continue
        var show=minf(1,minf((1.35-p.cutin)*7,p.cutin*6))
        var x=6+row*134
        var y=round(46-59*pow(1-show,2))
        var c=CLASS[p.role]
        panel(x,y,132,48,INK,c)
        var src=Vector2(p.role%2,int(p.role/2))*size+Vector2(size.x*.20,size.y*.16)
        var crop_width=size.x*.78
        draw_texture_rect_region(PORTRAITS,Rect2(x+2,y+2,80,44),Rect2(src,Vector2(crop_width,crop_width*44.0/80.0)))
        box(x+82,y+2,1,44,c)
        center(x+107,y+3,"P"+str(p.slot+1),c,11)
        center(x+107,y+17,Raid.ROLES[p.role],MILK,10)
        center(x+107,y+31,"궁극기",GOLD,10)
        box(x+2,y+46,128*p.cutin/1.35,1,GOLD)
        row+=1

func party_hud():
    var p=raid.party[me]
    var c=CLASS[p.role]
    var bg=Color("18192ef7")
    panel(7,304,161,53,bg,c)
    sprite(art.rigs[p.role][8],Vector2(26,330),.79,false,Color.WHITE if p.hp>0 else PALE)
    text_at(46,308,"P"+str(p.slot+1)+" "+Raid.ROLES[p.role],c,12)
    text_at(161,309,str(ceili(p.hp))+"/"+str(p.max),MILK,11,2)
    if p.hp>0:
        bar(46,327,115,12,float(p.hp)/p.max,c)
        for k in range(1,8):
            box(46+14*k,328,1,10,INK)
        bar(46,343,115,6,p.energy/100.,GOLD)
    else:
        bar(46,327,115,9,p.down/Raid.RESCUE_TIME,GREEN)
        center(104,337,"구조 대기",PALE,11)
    var skills=Raid.SKILLS[p.role]
    var names=[skills[0],skills[1],"회피",skills[2],skills[4]]
    for i in 5:
        var x=174+i*60
        var tint=[c,BLUE,GREEN,c,GOLD][i]
        var active=(p.cd[i]<=0 if i<4 else p.energy>=100) and p.hp>0
        panel(x,304,57,53,bg,tint if active else LINE)
        skill_icon(Vector2(x+17,321),p,i)
        center(x+43,313,["좌","우","SPC","E","R"][i],tint,10)
        var size=9 if font.get_string_size(names[i],HORIZONTAL_ALIGNMENT_LEFT,-1,10).x>51 else 10
        center(x+28,337,names[i],MILK if active else PALE,size)
    if raid.party.size()==1:
        return
    panel(477,304,156,53,bg,LINE)
    var row=0
    for id in raid.party:
        if id==me:
            continue
        var ally=raid.party[id]
        var y=330+(row-(raid.party.size()-2)*.5)*16
        var tint=CLASS[ally.role]
        text_at(482,y-8,"P"+str(ally.slot+1)+" "+Raid.ROLES[ally.role],tint,10)
        if ally.hp>0:
            bar(540,y-4,53,8,float(ally.hp)/ally.max,tint)
            text_at(627,y-8,str(ceili(100.0*ally.hp/ally.max))+"%",MILK,10,2)
        else:
            bar(540,y-4,53,8,ally.down/Raid.RESCUE_TIME,GREEN)
            text_at(627,y-8,"구조",GREEN,10,2)
        row+=1

func hud():
    var b=raid.boss
    var mine=raid.party[me]
    var ratio=b.hp/b.max
    var layers=ceili(ratio*20)
    var pal=[Color("b93d52"),Color("c65760"),Color("954359"),Color("b7334e")]
    var gold=Color("ae895f")
    box(0,0,640,44,Color("121426ed"))
    panel(99,2,442,41,Color("202037ff"),gold)
    for side in [-1,1]:
        var x=320+side*221
        for j in 3:
            box(x-13-j*4,18+j*4,26+j*8,2,gold)
        for j in 10:
            box(x-j,13+j,2*j+1,1,gold)
            box(x-j,31-j,2*j+1,1,gold)
        draw_circle(Vector2(x,22),6,INK)
        spark(Vector2(x,22),RED,4)
    text_at(117,3,"군단장",GOLD,11)
    center(320,2,Raid.NAMES[raid.stage],MILK)
    text_at(523,3,"%.1f%%"%(ratio*100),MILK,11,2)
    box(114,18,410,12,INK)
    box(115,19,408,10,pal[(layers+2)%4].darkened(.52) if layers>1 else PANEL)
    var w=408*clampf(ratio*20-layers+1,0,1)
    box(115,19,w,10,pal[(layers-1)%4])
    box(115,19,w,2,Color(1,.9,.8,.44))
    for i in range(1,10):
        box(115+i*40.8,19,1,10,Color("17142e88"))
    center(320,17,str(ceili(b.hp))+" / "+str(int(b.max)),MILK,10)
    text_at(521,16,"×"+str(layers),GOLD,12,2)
    bar(115,30,408,4,ratio,RED)
    bar(115,35,408,5,b.stun/100.0,Color("a18ada"))
    for threshold in [.36,.72]:
        box(116+406*threshold,30,2,4,MILK)
    var accent=BLUE if b.mode=="blue" else GOLD
    center(51,5,"%02d:%02d"%[int(b.elapsed/60),int(b.elapsed)%60],GOLD)
    center(51,21,"무력 "+str(int(b.stun))+"%",MILK,11)
    center(588,5,STATUS.get(b.mode,Raid.Attacks.NAMES.get(b.mode,"")) if b.mode!="core" else ["대지 붕괴","등불 행진","빙화 각인","시계 추적"][raid.stage],accent,11)
    bar(553,24,73,7,b.time/b.length,accent)
    var hint=""
    if mine.hp<=0:
        hint="동료가 원 안에 머물면 부활합니다"
    elif b.mode=="core":
        hint=Raid.GUIDE[raid.stage]+"   %.1f초"%b.time
    elif b.mode=="groggy":
        hint="무력화 성공   ·   피해 180%"
    elif raid.party.values().any(func(p):return p.hp<=0):
        hint="동료의 원에 머물러 구조하세요"
    if hint!="":
        var hint_y=96 if raid.party.values().any(func(member):return member.cutin>0) else 46
        panel(201,hint_y,238,20,INK,GOLD)
        center(320,hint_y+2,hint,GOLD,11)
    var buffs=[]
    for pair in [["mark","낙인"],["song","진격"],["chorus","합창"]]:
        if b[pair[0]]>0:
            buffs.append(pair[1]+" "+str(ceili(b[pair[0]]))+"초")
    if buffs:
        text_at(8,282,"  ".join(buffs),GOLD,11)
    party_hud()

func rewards():
    box(0,0,640,360,Color("100f20b5"))
    var voting=raid.phase=="vote"
    center(320,29,"전리품 투표" if voting else "분배 완료",GOLD,24)
    center(320,64,"중복 선택 시 추첨  ·  미당첨 및 미투표 시 남은 장비 무작위 지급" if voting else "획득한 장비는 재도전 시 적용됩니다",MILK)
    for i in 4:
        var item=raid.offers[i]
        var x=16+153*i
        var rect=Rect2(x,98,147,164)
        var mine=(raid.party[me].vote==i) if voting else (raid.party[me].won==item)
        var hover=rect.has_point(get_local_mouse_position()/2.0) and voting and vote_armed
        var c=CLASS[item%4]
        panel(x,98,147,164,PANEL.lerp(c,.22 if mine else .0),GOLD if mine or hover else LINE)
        var at=Vector2(x+73,137)
        for r in [26,30]:
            var pts=PackedVector2Array()
            for k in 7:
                pts.append(at+Vector2.from_angle(k*TAU/6+PI/2)*r)
            draw_polyline(pts,Color(c,.65),1)
        draw_circle(at,25,INK)
        var pt=Vector2(x+73,136+sin(anim*3+i)*2)
        for j in 5:
            var a=j*TAU/5+anim*.5
            spark(pt+Vector2.from_angle(a)*19,c,1)
        sprite(art.icons[item],pt,1.5)
        center(x+73,169,Raid.GEARS[item][0],c)
        center(x+73,190,Raid.GEARS[item][1],MILK,11)
        var votes=[]
        for p in raid.party.values():
            if (voting and p.vote==i) or (not voting and p.won==item):
                votes.append("P"+str(p.slot+1))
        center(x+73,222,"  ".join(votes) if votes.size() else "—",GOLD)
        if not voting and raid.party[me].won==item:
            center(x+73,241,"선택 획득" if raid.party[me].vote==i else "무작위 획득",GREEN)
        if voting and vote_armed and raid.party[me].vote<0:
            buttons.append([rect,"vote"+str(i)])
    if voting and not vote_armed:
        center(320,264,"공격 버튼을 놓고 잠시 기다려 주세요",GOLD)
    center(320,282,"P"+str(raid.party[me].slot+1)+"  ·  "+("투표 마감  " if voting else "결과까지  ")+str(ceili(raid.timer))+"초",GREEN)
    bar(190,308,260,6,raid.timer/(22.0 if voting else 3.2),GREEN)

func end_screen(win):
    box(0,0,640,360,Color("100f20b8"))
    var rows=raid.party.values()
    rows.sort_custom(func(a,b):return a.damage>b.damage)
    var elapsed=maxf(.01,raid.boss.elapsed)
    var total=maxf(1,raid.boss.max-raid.boss.hp)
    text_at(44,21,"토벌 성공" if win else "토벌 실패",MILK if win else RED,25)
    text_at(594,32,Raid.NAMES[raid.stage]+"   /   %.1f초"%elapsed,PALE,12,2)
    panel(42,69,556,197,INK,LINE)
    text_at(57,78,"전투원",PALE)
    text_at(303,78,"총 피해량",PALE,12,2)
    text_at(378,78,"비중",PALE,12,2)
    text_at(450,78,"DPS",PALE,12,2)
    text_at(584,78,"획득 장비",PALE,12,2)
    for i in rows.size():
        var p=rows[i]
        var y=101+39*i
        var col=CLASS[p.role]
        var mine=raid.party[me].slot==p.slot
        if mine:
            box(43,y,554,38,Color(col,.1))
            box(43,y,3,38,col)
        sprite(art.rigs[p.role][8],Vector2(69,y+19),.7)
        text_at(88,y+10,"P"+str(p.slot+1)+" "+Raid.ROLES[p.role]+(" · 나" if mine else ""),col,11)
        text_at(303,y+5,str(p.damage),MILK,12,2)
        bar(187,y+24,116,5,p.damage/total,col)
        text_at(378,y+10,"%.1f%%"%(p.damage*100.0/total),MILK,12,2)
        text_at(450,y+10,"%.1f"%(p.damage/elapsed),BLUE,12,2)
        if p.won>=0:
            sprite(art.icons[p.won],Vector2(488,y+19),.75)
        text_at(584,y+10,Raid.GEARS[p.won][0] if p.won>=0 else "—",GOLD,11,2)
    button(42,291,145,35,"타이틀","leave")
    if me==1:
        button(247,291,162,35,"장비 유지 재도전" if win else "재도전","retry",not win)
        if win:
            button(436,291,162,35,"다음 보스","advance",true)
    else:
        center(520,300,"방장 선택 대기",BLUE)

func clear_scene():
    var t=Raid.CLEAR_TIME-raid.timer
    var at=raid.boss.pos
    layer(ARENA_SCALE)
    combatants()
    if t<.68:
        sprite(art.enemies[raid.stage],boss_display_point(at+Vector2(sin(90*t)*5,-12+t*18),raid.stage,BOSS_SCALES[raid.stage]),BOSS_SCALES[raid.stage],false,Color(1+t*4,1+t*3,1+t*2),t*.7)
        draw_line(at-Vector2(88,-45)*t,at+Vector2(88,-45)*t,MILK,1+t*9)
    else:
        var f=t-.68
        draw_arc(at,10+f*245,0,TAU,80,Color(GOLD,maxf(0,1-f)),5)
        for j in 86:
            var pt=at+Vector2.from_angle(j*2.4)*sqrt(f)*(48+j*2)+Vector2(0,f*f*90)
            spark(pt,Color([GOLD,GREEN,MILK][j%3],maxf(0,1-f*.55)),j%4+1)
    layer(2)
    if t>1:
        var width=clampf((t-1)*3,0,1)*320
        box(320-width,139,2*width,82,Color("100f20cd"))
        box(320-width,139,2*width,1,GOLD)
        box(320-width,220,2*width,1,GOLD)
        if t>1.28:
            center(320,150,Raid.NAMES[raid.stage]+" 격파!",GOLD,24)
            center(320,189,"토벌 시간   %.1f초"%raid.boss.elapsed,MILK)

func _draw():
    layer(2)
    buttons.clear()
    if screen=="title":
        title_screen()
    elif screen=="steam":
        steam_screen()
    elif raid.phase=="lobby":
        lobby()
    elif raid.party.has(me):
        scenery(raid.stage)
        if raid.phase=="battle":
            layer(4.0/3)
            warnings()
            boss_art()
            combatants()
            particles()
            var m=screen_to_arena(get_local_mouse_position())
            draw_arc(m,6,0,TAU,12,MILK,1)
            spark(m,GOLD,2)
            layer(2)
            cutins()
            hud()
        elif raid.phase=="clear":
            clear_scene()
        elif raid.phase in ["vote","result"]:
            rewards()
        else:
            end_screen(raid.phase=="victory")
    if confirm_leave:
        buttons.clear()
        box(0,0,640,360,Color("090815a9"))
        panel(144,120,352,120)
        center(320,141,"원정을 종료하고 타이틀로 돌아갈까요?",MILK)
        button(163,185,148,31,"계속하기","resume",true)
        button(329,185,148,31,"나가기","leave")
    if help:
        guide()
