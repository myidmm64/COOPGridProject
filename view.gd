extends Node2D

const Raid=preload("res://raid.gd")
const Atlas=preload("res://atlas.gd")
const Audio=preload("res://sound.gd")
const INK=Color("201923")
const PANEL=Color("342838")
const LINE=Color("89644e")
const PALE=Color("d5c2b8")
const MILK=Color("fff0dc")
const GOLD=Color("ffd08b")
const GREEN=Color("87d3b6")
const BLUE=Color("89c7ed")
const PINK=Color("e4a1b4")
const RED=Color("ed667b")
const CLASS=[Color("ffad69"),GREEN,Color("c5a1ec"),PINK]
const LABELS=["참격 · 무력화","화살 · 연타","눈금 · 폭발","노래 · 증폭"]
var raid=Raid.new()
var art=Atlas.new()
var sound=Audio.new()
var me=1
var selected=0
const BOT_LEVELS=["초급","보통","숙련"]
var bot_count=3
var bot_roles=[-1,-1,-1]
var bot_levels=[1,1,1]
var bot_setup_open=false
var chosen=0
var bag_choice=-1
var bag_version=-1
var auto_plan={}
var rotation_count=0
const ELEMENT=[Color("f38f6d"),Color("9fc5ff"),Color("86dfbc")]
const BAG_ORIGIN=Vector2(323,76)
const SLOT=32
const DOTS=[
	[Vector2.ZERO],
	[Vector2(-1,-1),Vector2(1,1)],
	[Vector2(-1,-1),Vector2.ZERO,Vector2(1,1)],
	[Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)],
	[Vector2(-1,-1),Vector2(1,-1),Vector2.ZERO,Vector2(-1,1),Vector2(1,1)],
	[Vector2(-1,-1),Vector2(1,-1),Vector2(-1,0),Vector2(1,0),Vector2(-1,1),Vector2(1,1)]]
const UI_SCALE=2.0
const ARENA_SCALE=4.0/3.0
const ARENA_VIEW=Transform2D(0,Vector2.ONE*ARENA_SCALE,0,Vector2.ZERO)
const PLAYER_SCALE=.75
const ALLY_OPACITY=.25
const BOSS_SCALES=[1.5,1.5,1.5,1.5]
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
	var c=Color("984824") if primary else Color("413143")
	panel(x,y,w,h,c.lightened(.18) if hover else c,Color.WHITE if hover else (GOLD if primary else LINE))
	text_at(x+w/2,y+(h-12)/2-2,caption,MILK,12,1,false)
	buttons.append([rect,action])

func bar(x,y,w,h,ratio,c):
	box(x,y,w,h,INK)
	box(x+1,y+1,w-2,h-2,Color("47374b"))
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
	var half=art.monsters[stage*4].get_size() * zoom * ARENA_SCALE * .5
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
var preview=Flight.new()

func advance_flight(dt):
	if raid.phase not in ["battle","clear"]:
		pilots.clear()
		slump=0.
		return
	slump=lerpf(slump,float(raid.boss.mode=="groggy"),1-exp(-dt*11.))
	for id in raid.party:
		if not pilots.has(id):
			var actor=Flight.new()
			actor.phase=raid.party[id].slot*1.73
			actor.last=raid.party[id].pos
			pilots[id]=actor
		pilots[id].advance(raid.party[id],dt,raid.phase=="clear")

func character(role,pos,zoom,aim):
	sprite(art.heroes[role*4],pos-Vector2(0,13),zoom*.625,aim.x<0)

func scenery(n):
	draw_texture(art.grounds[n],Vector2.ZERO)
	box(0,0,640,360,Color("170f2335"))
	# Drift behind the warning layer. Leave landing sites and safe pads clear.
	for i in 31:
		var time=anim*(.67+i%5*.09)
		var drift=sin(i*2.8+time)
		var x=fposmod(i*179+drift*14+time*5,640)
		var y=fposmod(i*137+time*[-26,24,31,-7][n],360)
		var fade=(.19+.16*absf(drift))*(1.0 if y<100 or y>284 else .54)
		sprite(art.props[4+n],Vector2(x,y),.09+.033*(i%3),false,Color(Color.WHITE,fade),drift*.45)

func title_screen():
	draw_texture_rect_region(art.skies[chosen],Rect2(0,0,400,225),Rect2(120,0,400,225))
	box(0,0,640,360,Color("0c0c2124"))
	box(397,0,243,225,INK)
	panel(12,10,181,58,Color("101023e3"),LINE)
	center(102,15,"S T A R G R O V E",GOLD,10)
	center(102,29,"별숲 원정대",MILK,28)
	for side in [-1,1]:
		spark(Vector2(102+side*67,22),GOLD,2)
		box(102+side*57-5,22,10,1,LINE)
	# Both selection illustrations and monster frames use whole device pixels.
	var boss_pos=Vector2(289,118+round(sin(anim*2)*2))
	sprite(art.monsters[chosen*4],boss_pos,1.5,true)
	draw_set_transform(Vector2(205,416),0,Vector2(2,.42))
	draw_circle(Vector2.ZERO,36,Color("101022a0"))
	layer(2)
	sprite(art.select[selected],Vector2(103,143+round(sin(anim*3)*2)),1.0)
	for i in 9:
		spark(Vector2(103+52*cos(i*2.4),150+sin(anim+i)*40),Color(GOLD,.58),1)
	box(0,224,640,1,LINE)
	panel(194,197,191,25,INK,LINE)
	button(195,198,24,23,"‹","boss_prev")
	button(360,198,24,23,"›","boss_next")
	center(290,201,Raid.NAMES[chosen],MILK,11)
	box(0,225,640,135,Color("201a27fa"))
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
		sprite(art.heroes[i*4],Vector2(x+45,255+int(active)*round(sin(anim*5))),.5)
		center(x+44,279,Raid.ROLES[i],MILK if active else PALE)
		buttons.append([rect,"role"+str(i)])
	panel(397,12,228,287,Color("261e2bf8"),LINE)
	box(397,12,3,38,CLASS[selected])
	sprite(art.icons[12+selected],Vector2(426,32),1.0)
	text_at(444,19,Raid.ROLES[selected],MILK,20)
	text_at(611,29,LABELS[selected],CLASS[selected],12,2)
	box(411,52,198,1,LINE)
	var skills=Raid.SKILLS[selected]
	var names=["방향키","Z","X"]
	var captions=["한 칸 이동",skills[0],"정면 카운터"]
	var notes=["도착한 눈금만큼 마력탄 발사",skills[1],"파란 칸에서 보스 공격 중단"]
	for i in 3:
		var yy=64+50*i
		panel(411,yy,49,19,INK)
		center(436,yy+1,names[i],GOLD)
		text_at(469,yy+1,captions[i],MILK)
		text_at(412,yy+22,notes[i],PALE,11)
	box(411,217,198,1,LINE)
	text_at(412,219,"Lv.2   "+Raid.TRAITS[selected][0],GREEN,10)
	text_at(412,235,"Lv.4   "+Raid.TRAITS[selected][1],GOLD,10)
	box(411,256,198,1,LINE)
	button(409,263,202,24,"동료 봇 설정   "+str(bot_count)+"명","bot_setup")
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
		button(420,269,122,32,"원정 시작","start",true)
		button(196,305,248,19,"동료 봇 설정   "+str(mini(bot_capacity(),bot_count))+"명","bot_setup")


func bot_capacity() -> int:
	return 3 if screen=="title" else maxi(0,4-raid.party.size())

func bot_setup():
	buttons.clear()
	box(0,0,640,360,Color("090815c4"))
	panel(92,48,456,264)
	center(320,64,"동료 봇 설정",GOLD,21)
	var capacity=bot_capacity()
	var count=mini(bot_count,capacity)
	text_at(114,101,"봇 %d / %d명"%[count,capacity],MILK,11)
	if count>0:
		button(379,91,65,26,"제거  −","bot_remove")
	if count<capacity:
		button(449,91,77,26,"추가  +","bot_add")
	for index in 3:
		var y=125+45*index
		panel(113,y,414,37,INK,LINE)
		if index>=count:
			var empty="빈 봇 자리" if index<capacity else "플레이어 자리"
			center(320,y+9,empty,PALE,10)
			continue
		var role=bot_roles[index]
		var tint=CLASS[role] if role>=0 else PALE
		if role>=0:
			sprite(art.heroes[role*4],Vector2(133,y+19),.36)
		text_at(151,y+10,"봇 "+str(index+1),tint,11)
		var role_name=Raid.ROLES[role] if role>=0 else "자동"
		button(220,y+6,159,25,"직업  "+role_name+"  ›","bot_role_"+str(index))
		button(389,y+6,126,25,"AI  "+BOT_LEVELS[bot_levels[index]]+"  ›","bot_level_"+str(index))
	button(222,271,196,28,"완료","bot_done",true)

func guide():
	buttons.clear()
	box(0,0,640,360,Color("100e21c9"))
	panel(69,17,502,324,INK)
	center(320,31,"별숲 원정대   /   전투 안내",GOLD,19)
	var tips=[
		["방향키","한 번 누르면 한 칸, 누르고 있으면 연속 이동"],
		["눈금","밟으면 눈금만큼 발사 · 빈칸은 1발 · 6초마다 복원"],
		["Z","마력탄 적중으로 게이지를 100% 채우고 직업 스킬 사용"],
		["빨간 칸","테두리의 시간이 다 되기 전에 안전한 칸으로 이동"],
		["X","파란 칸에서 카운터 성공 시 본인 게이지 +8%"],
		["구조","쓰러진 동료와 같은 칸 또는 상하좌우에서 2.4초 유지"],
		["개인 가방","잡몹 3웨이브 후 구매 · R 회전 · 우클릭 취소"],
		["시너지","다른 색 장비의 변을 붙이면 내 능력치 증가"]]
	for i in tips.size():
		var yy=70+i*27
		text_at(91,yy,tips[i][0],BLUE if i==4 else GOLD)
		text_at(170,yy,tips[i][1],MILK,11)
	button(208,297,224,29,"돌아가기   F1","help",true)

# Orthographic projection of a tumbling die. Front face always ends on the rolled value.
func rolling_die(at,cell,count,left,tint):
	var t=clampf(1.-left/.52,0.,1.)
	var turn=pow(1.-minf(1.,t/.84),1.65)
	var rot=Basis(Vector3.RIGHT,turn*TAU*.93)*Basis(Vector3.UP,turn*TAU*(.56 if cell.x%2 else -.56))
	var side=12.+3.*smoothstep(.7,1.,t)
	var center_at=at-Vector2(0,6*sin(PI*t)+2*abs(sin(PI*t*2)))
	var fade=1.-smoothstep(.8,1.,t)
	box(at.x-12,at.y+10,24,4,Color(INK,fade*.8))
	var pairs=[[1,6],[2,5],[3,4]]
	pairs.remove_at(mini(count,7-count)-1)
	for axis in 3:
		var n=rot[axis]
		if abs(n.z)<.045:
			continue
		var u=Vector2(rot[(axis+1)%3].x,rot[(axis+1)%3].y)
		var v=Vector2(rot[(axis+2)%3].x,rot[(axis+2)%3].y)
		var mid=center_at+Vector2(n.x,n.y)*signf(n.z)*side
		var poly=PackedVector2Array()
		for d in [u+v,v-u,-u-v,u-v]:
			poly.append(mid+d*side)
		var color=tint.darkened(.5*(1.-abs(n.z)))
		draw_colored_polygon(poly,Color(color,fade))
		poly.append(poly[0])
		draw_polyline(poly,Color(INK,fade),1.)
		var value=(count if n.z>0 else 7-count) if axis==2 else pairs[axis][int(n.z<0)]
		var dot=INK.lerp(tint,1.-fade)
		for d in DOTS[value-1]:
			var p=mid+(u*d.x+v*d.y)*side*.59
			var size=1.45+1.05*(1.-fade)
			box(p.x-size,p.y-size,2*size,2*size,dot)

const ENEMY_COLORS=[Color("ff9967"),Color("f1be65"),Color("ec7685"),Color("9eaaff"),Color("bc83ea"),Color("7ddac9")]
const MASKS=[
	["..2......2..","..32.22.23..","..23333332..",".2334443332.","233333333332","231113311132","231413314132",".2223333222.","..22....22.."],
	["......3.....",".....343....","....34433...","...3443332..","..233333332.","223111111322",".2314411412.","..22222222..","..32....23.."],
	["..32....23..","..33222233..","..23344332..","..23144132..","..23333332..","..22222222..",".2333443332.","233112211332","222222222222"],
	["3..........3","433..33..334","343323323343","233334433332",".2331111332.","..23144132..",".3323333233.","232..22..232","2..........2"],
	[".....44.....","....4334....","...32..23...","..32.33.23..",".32.3443.23.","..32.33.23..","...32..23...","....2332....",".....22....."],
	[".....33.....","....3443....","...344332...","..33333332..",".3311331132.",".3314331432.","..22333322..","...233223...","..32.2..23.."]]

func draw_mob(m):
	var c=GOLD if m.kind==5 and m.index==3 else ENEMY_COLORS[m.kind]
	var bob=round(sin(anim*5+m.index)*3)
	var at=m.pos+Vector2(0,bob)
	var lines=MASKS[m.kind]
	var pal=[INK,INK,c.darkened(.45),c,MILK]
	draw_circle(m.pos+Vector2(0,10),21,Color(INK,.65))
	for y in lines.size():
		for x in lines[y].length():
			var k=int(lines[y][x])
			if k:
				box(at.x-27+x*4.5-1,at.y-21+y*4.5-1,6.5,6.5,INK)
	for y in lines.size():
		for x in lines[y].length():
			var k=int(lines[y][x])
			if k:
				box(at.x-27+x*4.5,at.y-21+y*4.5,4.5,4.5,pal[k])
	bar(at.x-24,at.y+22,48,5,float(m.hp)/m.max,c)

func board():
	var b=raid.boss
	var mine=raid.party[me]
	var edge=[Color("b17a52"),Color("9d83ac"),Color("6b98a3"),Color("a48b61")][raid.stage]
	var base=[Color("392735"),Color("29263e"),Color("192e42"),Color("292639")][raid.stage]
	box(32,56,578,256,Color("0e0a16bb"))
	box(31,54,578,256,edge.darkened(.23))
	box(32,55,576,254,Color("151221"))
	for c in raid.pack.holes:
		var pit=Raid.point(c)/1.5
		box(pit.x-25,pit.y-24,50,48,Color("0e0b18"))
		for i in 6:
			box(pit.x-23+i*8,pit.y-24,6,3+i*7%9,Color("603444"))
	for cell in raid.zones:
		var at=Raid.point(cell)/1.5
		var x=at.x-25
		var y=at.y-24
		var risk=cell in b.hazard
		var tint=BLUE if b.mode=="counter" else RED
		var safe=b.mode=="core" and not risk and cell!=b.cell
		var light=b.slam>0 and cell in b.impact
		var face=base.lightened(.075 if (cell.x+cell.y)%2==1 else .04)
		if risk:
			face=Color("234369") if b.mode=="counter" else Color("732d40")
		elif safe:
			face=Color("225047")
		if light:
			face=face.lerp(Color("ff9476"),b.slam*2.6)
		var border=tint if risk else (GREEN if safe else face.lightened(.18))
		box(x,y,50,48,border)
		box(x+1,y+1,48,46,face)
		box(x+1,y+45,48,2,face.darkened(.28))
		box(x+2,y+1,46,1,face.lightened(.09))
		if not risk:
			for side in [x+3,x+45]:
				box(side,y+3,2,2,Color(edge,.5))
				box(side,y+42,2,2,Color(edge,.5))
		if risk:
			var progress=1.-b.time/b.length
			box(x+1,y+45,48*progress,2,tint.lightened(.2))
			box(x+1,y+1,48,44,Color(tint,.05+progress*.19))
			for corner in [Vector2(4,4),Vector2(45,4),Vector2(4,41),Vector2(45,41)]:
				box(x+corner.x-1,y+corner.y-1,3,3,tint)
		var count=raid.zones[cell]
		var rolling=raid.pack.rolling.get(cell,0.)
		if cell in b.cracks:
			draw_polyline(PackedVector2Array([at+Vector2(-21,-22),at+Vector2(-3,-6),at+Vector2(-9,2),at+Vector2(19,22)]),INK,3.)
		var dots=(MILK if risk else (GOLD if count>=5 else Color("c3b5b8")))
		if safe:
			dots=GREEN.lightened(.28)
		if rolling>0 and count:
			rolling_die(at,cell,count,rolling,dots)
		elif not count and not risk:
			spark(at,face.lightened(.12),2)
		for offset in (DOTS[count-1] if count and rolling<=0 else []):
			var pt=at+offset*9
			box(pt.x-2,pt.y-1,5,5,Color("151224a0"))
			box(pt.x-2,pt.y-1,5,3,dots)
			box(pt.x-1,pt.y-2,3,5,dots)
		for actor in raid.party.values():
			if actor.cell==cell and count>0:
				box(x+39,y+3,10,13,INK)
				center(x+44,y+1,count,dots,10)
				break
		if cell==mine.cell and mine.hp>0:
			draw_rect(Rect2(x+1,y+1,48,46),GOLD,false,2)
		if not raid.pack.farm and cell==b.cell:
			draw_rect(Rect2(x+1,y+1,48,46),RED,false,2)

func boss_art():
	var b=raid.boss
	if raid.pack.farm:
		for mob in raid.pack.mobs:
			if mob.hp<=0:
				continue
			draw_mob(mob)
		return
	var frame=3 if b.mode=="groggy" else (2 if b.slam>0 else int(not b.hazard.is_empty()))
	var lift=round(3*sin(anim*3)+slump*16)
	var brightness=1.+b.flash*2.
	var center_at=b.pos+Vector2(0,lift-10)
	center_at=center_at.clamp(Vector2(82,149),Vector2(878,393))
	var contact=Raid.point(b.cell)
	draw_circle(contact,33,Color("160e20aa"))
	draw_arc(contact,32,0,TAU,32,RED,2)
	var near=false
	for actor in raid.party.values():
		if actor.pos.distance_to(center_at)<88:
			near=true
	sprite(art.monsters[raid.stage*4+frame],center_at,1.5,false,Color(brightness,brightness,brightness,.86 if near else 1.))
	for c in b.hazard:
		var at=Raid.point(c)
		if c!=b.cell and at.distance_to(center_at)<135:
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				var pt=at+corner*31
				var tint=BLUE if b.mode=="counter" else RED
				draw_line(pt,pt-Vector2(0,corner.y*8),tint,2)
				draw_line(pt,pt-Vector2(corner.x*8,0),tint,2)
	if b.mode=="counter":
		sprite(art.props[8],b.pos+Vector2(Raid.Grid.DIR[b.side])*75,.75)

func combatants():
	for id in raid.party:
		var p=raid.party[id]
		var color=GOLD if id==me else CLASS[p.role]
		var at=p.pos+Vector2(0,5)
		var stacked=[]
		for other in raid.party.values():
			if other.pos.distance_to(p.pos)<34:
				stacked.append(other.peer)
		if stacked.size()>1:
			at.x+=((stacked.find(id)-(stacked.size()-1)*.5)*34)
			at.y+=(-5 if stacked.find(id)%2==0 else 6)
		if p.hp<=0:
			sprite(art.props[15],at,.75)
			bar(at.x-21,at.y+17,42,6,p.down/Raid.RESCUE_TIME,GREEN)
		else:
			draw_circle(at+Vector2(0,14),19,Color("120c258a"))
			draw_arc(at+Vector2(0,14),19,0,TAU,20,color,1.5)
			if pilots.has(id):
				var pilot=pilots[id]
				pilot.draw_pose(self,p.role,at,.75,p.aim,pilot.phase)
			else:
				sprite(art.heroes[p.role*4],at-Vector2(0,10),.75)
		box(at.x-14,at.y-43,28,14,INK)
		center(at.x,at.y-45,"P"+str(p.slot+1),color,12)
		if p.hp>0:
			bar(at.x-19,at.y+26,38,5,float(p.hp)/p.max,color)

func particles():
	for shot in raid.bullets:
		if shot[3]<0:
			continue
		var at=shot[10]
		var norm=shot[11].direction_to(at)
		var c=CLASS[shot[7]]
		var a=1. if shot[1]==me else ALLY_OPACITY
		var size=6 if shot[6] else 3.6
		var past=at-norm*minf(17,shot[0].distance_to(at))
		draw_line(past,at,Color(c,a*.58),size)
		if shot[6]:
			sprite(art.spells[4+shot[7]],at,.45,false,Color(1.,1.,1.,a),norm.angle())
		draw_circle(at,size+2,Color(c,a*.26))
		draw_circle(at,size,Color(c,a))
		draw_circle(at,size*.57,Color(MILK,a))
	for e in raid.effects:
		if e[1]!="hit":
			continue
		var t=1.-e[4]/e[5]
		var alpha=1. if e[8]==me else ALLY_OPACITY
		sprite(art.burst(1,t),e[0],1.5 if e[7] else .5,false,Color(1,1,1,alpha))
		if e[7] and e[8]==me:
			center(e[0].x,e[0].y-32-t*34,e[3],GOLD,17)

func counter_banner():
	for effect in raid.effects:
		if effect[1]!="counter_success":
			continue
		var elapsed=effect[5]-effect[4]
		var opacity=clampf(effect[4]*4.0,0,1)
		var rise=round(8.0*(1.0-exp(-elapsed*16.0)))
		var position=Vector2(320,143-rise)
		var tint=BLUE.lerp(MILK,clampf(1.0-elapsed*4.0,0,1))
		box(position.x-88,position.y+15,22,1,Color(BLUE,opacity))
		box(position.x+66,position.y+15,22,1,Color(BLUE,opacity))
		for offset in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
			center(position.x+offset.x,position.y+offset.y,"카운터 성공",Color(INK,opacity),20)
		center(position.x,position.y,"카운터 성공",Color(tint,opacity),20)
		center(position.x,position.y+25,effect[3],Color(MILK,opacity),12)

func cutins():
	var index=0
	var cell=PORTRAITS.get_size()/2
	var octagon=[Vector2(.2,0),Vector2(.8,0),Vector2(1,.2),Vector2(1,.8),Vector2(.8,1),Vector2(.2,1),Vector2(0,.8),Vector2(0,.2)]
	for id in raid.party:
		var actor=raid.party[id]
		if actor.cutin<=.45:
			continue
		var elapsed=1.35-actor.cutin
		var visibility=clampf(minf(elapsed*9.0,(actor.cutin-.45)*6.0),0,1)
		var position=Vector2(493+index*35-9*(1-visibility),3)
		var region=Vector2(actor.role%2,int(actor.role/2))*cell
		var face=region+cell*Vector2(.55,.48)
		var crop=cell.y*.89
		var points=PackedVector2Array()
		var uv=PackedVector2Array()
		for corner in octagon:
			points.append(position+corner*26)
			uv.append((face+(corner-Vector2(.5,.5))*crop)/PORTRAITS.get_size())
		draw_polygon(points,PackedColorArray([Color.WHITE]),uv,PORTRAITS)
		index+=1

func hud():
	var b=raid.boss
	var p=raid.party[me]
	panel(158,4,324,31,Color("1a1525"),LINE)
	text_at(168,6,"%02d:%02d"%[int(b.elapsed/60),int(b.elapsed)%60],PALE,10)
	center(320,5,(Raid.Encounters.TITLES[raid.stage][raid.pack.wave-1]+"   %d / 3"%raid.pack.wave) if raid.pack.farm else Raid.NAMES[raid.stage],MILK,12)
	panel(6,4,120,47,Color("1a1525ed"),LINE)
	panel(513,30,119,22,Color("1a1525ed"),LINE)
	text_at(12,5,"Lv.%d   %d G"%[p.level,p.gold],GOLD,12)
	bar(12,23,105,6,p.xp/30.,GREEN)
	text_at(12,32,"경험치 %d / 30"%p.xp,PALE,10)
	text_at(626,32,"눈금 복원 %.1f초"%raid.pack.refresh,BLUE,10,2)
	if p.notice>0:
		box(204,5,232,15,Color("1a1525"))
		center(320,5,("Lv.%d   "%p.level)+(Raid.TRAITS[p.role][0 if p.level==2 else 1] if p.level in [2,4] else "공격력 +6%   충전 +3%"),GOLD,11)
	text_at(470,6,"%d%%"%ceili(100.*b.hp/b.max),GOLD,10,2)
	bar(168,21,304,7,float(b.hp)/b.max,RED)
	bar(168,28,304,4,b.stun/100.,CLASS[2])
	if b.hint!="":
		box(184,36,272,17,Color("1c1525ea"))
		if not b.hazard.is_empty():
			box(184,51,272*b.time/b.length,2,BLUE if b.mode=="counter" else RED)
		center(320,36,b.hint,BLUE if b.mode=="counter" else GOLD,10 if b.hint.length()>23 else 11)
	if b.hint=="" and not b.hazard.is_empty():
		bar(230,39,180,5,b.time/b.length,RED)
	if b.song>0:
		box(132,34,49,18,INK)
		center(156,35,"♪ %.1f"%b.song,GREEN,10)
	panel(30,315,407,41,Color("211a29"))
	sprite(art.heroes[p.role*4],Vector2(53,333),.5)
	text_at(77,319,"P%d"%(p.slot+1),GOLD)
	text_at(181,319,"%d / %d"%[p.hp,p.max],MILK,11,2)
	bar(76,338,106,9,float(p.hp)/p.max,RED)
	sprite(art.spells[12+p.role],Vector2(204,335),.75)
	text_at(222,319,Raid.SKILLS[p.role][0],GREEN if p.energy>=100 else MILK,11)
	text_at(325,319,"%d%%"%int(p.energy),GOLD,11,2)
	bar(222,338,103,9,p.energy/100.,GOLD)
	sprite(art.props[8],Vector2(349,335),.75)
	text_at(369,319,"카운터" if p.cd[1]<=0 else "%.1f초"%p.cd[1],BLUE,11)
	bar(368,338,57,9,1.-p.cd[1]/5.,BLUE)
	var row=0
	for id in raid.party:
		if id==me:
			continue
		var q=raid.party[id]
		var y=316+row*13
		var c=CLASS[q.role]
		box(472,y,137,13,Color("191326e5"))
		text_at(480,y-2,"P%d"%(q.slot+1),c,10)
		bar(505,y+3,97,7,float(q.hp)/q.max,c)
		row+=1
	if p.hp<=0:
		center(320,279,"구조 대기 중   %.1f초"%(Raid.RESCUE_TIME-p.down),MILK,13)

func bag_cell(at):
	return Vector2i(((at-BAG_ORIGIN)/SLOT).floor())

func chosen_item():
	if bag_choice<3:
		return raid.party[me].choices[bag_choice]
	return raid.party[me].bag[bag_choice-3].item

func preview_valid(cell):
	var item=chosen_item()
	var candidate=Raid.Bag.footprint(item,rotation_count,cell)
	var bag=raid.party[me].bag
	return Raid.Bag.links(bag,Raid.Bag.pieces(bag,bag_choice-3),item,candidate)!=null

func draw_piece(cells,item,alpha=1.,bad=false):
	var c=RED if bad else ELEMENT[item%3]
	for cell in cells:
		if not Rect2i(Vector2i.ZERO,Raid.Bag.SIZE).has_point(cell):
			continue
		var at=BAG_ORIGIN+Vector2(cell)*SLOT
		box(at.x+1,at.y+1,30,30,Color(c,alpha))
		box(at.x+2,at.y+2,28,28,Color(c.darkened(.62),alpha))
		for d in Raid.Grid.DIR:
			if cell+d in cells:
				var seam=at+Vector2(16,16)+Vector2(d)*15
				box(seam.x-5,seam.y-5,10,10,Color(c.darkened(.62),alpha))
		if cell==cells.front():
			sprite(art.icons[item],at+Vector2(16,16),1.,false,Color(1,1,1,alpha))
		else:
			spark(at+Vector2(15,15),Color(c,alpha),3)

func rewards():
	var pack=raid.party[me]
	var active=pack
	var mine=not active.ready
	if bag_version!=pack.version or not mine:
		bag_choice=-1
	var mouse=get_local_mouse_position()/2.
	var cell=bag_cell(mouse)
	var inside=Rect2i(Vector2i.ZERO,Raid.Bag.SIZE).has_point(cell)
	box(0,0,640,360,Color("0e0b19ba"))
	panel(19,13,602,334,Color("211a29fc"),LINE)
	text_at(37,22,"개인 상점",GOLD,20)
	text_at(157,30,"Lv.%d   %d G"%[active.level,active.gold],GREEN if mine else PALE)
	text_at(261,21,"Lv.2  "+Raid.TRAITS[active.role][0],GREEN,10)
	text_at(261,35,"Lv.4  "+Raid.TRAITS[active.role][1],GOLD,10)
	text_at(596,27,"개인 가방   /   P%d"%(active.slot+1),PALE,12,2)
	box(37,53,563,1,LINE)
	text_at(38,59,"장비를 가방에 배치하면 구매합니다" if mine else "동료의 선택을 기다리는 중",MILK,11)
	for i in 3:
		var item=active.choices[i]
		var info=Raid.GEARS[item]
		var c=ELEMENT[i]
		var y=80+i*53
		var rect=Rect2(36,y,244,47)
		var glow=i==bag_choice or (mine and rect.has_point(mouse))
		panel(36,y,244,47,INK.lerp(c,.2 if glow else .05),MILK if glow else c.darkened(.22))
		sprite(art.icons[item],Vector2(60,y+23),1.)
		text_at(83,y+4,info[0],c,13)
		text_at(83,y+24,info[1]+" +%d%%"%info[2],MILK,11)
		for d in Raid.Bag.footprint(item,rotation_count if i==bag_choice else 0,Vector2i.ZERO):
			box(231+d.x*9,y+10+d.y*9,8,8,c)
		var available=mine and i not in active.sold and active.gold>=Raid.PRICES[i]
		if not available:
			box(37,y+1,242,45,Color("170f2399"))
		text_at(219,y+15,"완료" if i in active.sold else "%dG"%Raid.PRICES[i],GOLD if available else PALE,11,2)
		if available:
			buttons.append([rect,"pick_"+str(i)])
	for i in 3:
		var y=245+17*i
		box(40,y+4,6,6,ELEMENT[i])
		box(48,y+4,6,6,ELEMENT[(i+1)%3])
		text_at(62,y,Raid.Bag.LINKS[i],PALE,10)
		text_at(274,y,"×%d"%pack.stats[i+3],GOLD,10,2)
	for x in 8:
		for y in 6:
			var at=BAG_ORIGIN+Vector2(x,y)*SLOT
			box(at.x,at.y,31,31,Color("4d3945"))
			box(at.x+1,at.y+1,29,29,Color("181424"))
			spark(at+Vector2(15,15),Color("463647"),2)
	for i in pack.bag.size():
		var piece=pack.bag[i]
		draw_piece(piece.cells,piece.item,.3 if i+3==bag_choice else 1.)
	var forecast=pack.stats
	var status="배치하여 구매 · 기존 장비도 클릭하여 이동"
	if bag_choice>=0:
		status="R 회전 · 우클릭 취소"
		if bag_choice<3 and not auto_plan.retire.is_empty():
			status="자동 배치 시 붉은 장비 %d개 교체"%auto_plan.retire.size()
			for index in auto_plan.retire:
				draw_piece(pack.bag[index].cells,pack.bag[index].item,.85,true)
		if inside:
			var item=chosen_item()
			var cells=Raid.Bag.footprint(item,rotation_count,cell)
			var links=Raid.Bag.links(pack.bag,Raid.Bag.pieces(pack.bag,bag_choice-3),item,cells)
			draw_piece(cells,item,.84,links==null)
			if links!=null:
				var preview_bag=pack.bag.duplicate()
				if bag_choice>=3:
					preview_bag.remove_at(bag_choice-3)
				preview_bag.append({"cells":cells,"item":item})
				forecast=Raid.Bag.stats(preview_bag)
			status="배치 불가" if links==null else "인접 시너지 %d개   ·   클릭하여 배치"%links.size()
	elif inside:
		var over=Raid.Bag.pieces(pack.bag).get(cell,-1)
		if over>=0:
			var entry=pack.bag[over]
			var info=Raid.GEARS[entry.item]
			status="P%d   %s   /   %s +%d%%"%[entry.slot+1,info[0],info[1],info[2]]
	for i in 3:
		var delta=forecast[i]-pack.stats[i]
		var label=["탄","충전","스킬"][i]+" +%d%%"%pack.stats[i]
		if delta!=0:
			label+=" → %d%%"%forecast[i]
		center(355+93*i,57,label,(RED if delta<0 else GOLD) if delta!=0 else ELEMENT[i],10 if delta!=0 else 11)
	center(451,277,"다른 색의 변이 닿으면 개인 강화",GOLD,11)
	if mine:
		text_at(39,309,status,MILK,10)
		if bag_choice<0:
			button(427,302,173,29,"정리 완료 · 보스 진입","ready_shop",true)
		else:
			button(301,302,77,29,"회전 R","rotate")
			button(384,302,65,29,"취소","cancel")
			if bag_choice<3:
				button(455,302,145,29,"자동 배치" if auto_plan.retire.is_empty() else "표시 장비 교체","auto",true)
	else:
		center(320,309,"준비 완료   %d / %d    ·    동료가 정리를 마치면 보스전에 진입합니다"%[raid.party.values().filter(func(q):return q.ready).size(),raid.party.size()],MILK,11)

func end_screen(win):
	box(0,0,640,360,Color("100f20b8"))
	var rows=raid.party.values()
	rows.sort_custom(func(a,b):return a.damage>b.damage)
	var elapsed=maxf(.01,raid.boss.elapsed)
	var total=maxf(1,raid.boss.max-raid.boss.hp)
	text_at(44,21,"토벌 성공" if win else "토벌 실패",MILK if win else RED,25)
	if win:
		sprite(art.props[12],Vector2(180,35),.75)
	text_at(594,32,Raid.NAMES[raid.stage]+"   /   %.1f초"%elapsed,PALE,12,2)
	panel(42,69,556,197,INK,LINE)
	text_at(57,78,"전투원",PALE)
	text_at(303,78,"총 피해량",PALE,12,2)
	text_at(378,78,"비중",PALE,12,2)
	text_at(450,78,"DPS",PALE,12,2)
	text_at(584,78,"성장",PALE,12,2)
	for i in rows.size():
		var p=rows[i]
		var y=101+39*i
		var col=CLASS[p.role]
		var mine=raid.party[me].slot==p.slot
		if mine:
			box(43,y,554,38,Color(col,.1))
			box(43,y,3,38,col)
		sprite(art.heroes[p.role*4],Vector2(69,y+19),.36)
		text_at(88,y+10,"P"+str(p.slot+1)+" "+Raid.ROLES[p.role]+(" · 나" if mine else ""),col,11)
		text_at(303,y+5,str(p.damage),MILK,12,2)
		bar(187,y+24,116,5,p.damage/total,col)
		text_at(378,y+10,"%.1f%%"%(p.damage*100.0/total),MILK,12,2)
		text_at(450,y+10,"%.1f"%(p.damage/elapsed),BLUE,12,2)
		text_at(584,y+10,"Lv.%d   %d G"%[p.level,p.gold],GOLD,11,2)
	button(42,291,145,35,"타이틀","leave")
	if me==1:
		button(247,291,162,35,"다시 사냥" if win else "재도전","retry",not win)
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
		sprite(art.monsters[4*raid.stage+3],boss_display_point(at+Vector2(sin(90*t)*5,-12+t*18),raid.stage,BOSS_SCALES[raid.stage]),BOSS_SCALES[raid.stage],false,Color(1+t*4,1+t*3,1+t*2),0.)
		draw_line(at-Vector2(88,-45)*t,at+Vector2(88,-45)*t,MILK,1+t*9)
	else:
		var f=t-.68
		if f<.5:
			sprite(art.burst(1,f*2),at,3.75)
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
			sprite(art.props[13],Vector2(320,110),1.0)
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
			board()
			layer(ARENA_SCALE)
			boss_art()
			combatants()
			particles()
			layer(2)
			cutins()
			hud()
			counter_banner()
		elif raid.phase=="clear":
			clear_scene()
		elif raid.phase=="bag":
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
	if bot_setup_open:
		bot_setup()
	elif help:
		guide()
