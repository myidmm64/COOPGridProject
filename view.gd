extends Node2D

const Raid=preload("res://raid.gd")
const Atlas=preload("res://atlas.gd")
const Audio=preload("res://sound.gd")
const INK=Color("101b31")
const PANEL=Color("1e3046")
const LINE=Color("637b92")
const PALE=Color("c9ccd3")
const MILK=Color("fff7de")
const GOLD=Color("ffd58a")
const GREEN=Color("87d3b6")
const BLUE=Color("89c7ed")
const PINK=Color("e4a1b4")
const RED=Color("ed667b")
const CLASS=[Color("ff9174"),Color("8be3bc"),Color("c8b5ff"),Color("ffa8c6")]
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
var difficulty=1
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
const BOSS_SCALE=1.5
const BOSS_COLORS=[Color("c18c68"),Color("a38cbd"),Color("81ad87"),Color("80afb6"),Color("c49770")]
const BOARD_COLORS=[Color("392735"),Color("29263e"),Color("243535"),Color("202e42"),Color("302640")]
const TERRAIN_LINES=[Color("a55738"),Color("6e709c"),Color("48734d"),Color("5686a3"),Color("9168ab")]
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
var menu_action=""
var menu_page=""
var lobby_menu=false

func keyboard_page():
	if bot_setup_open:
		return "bots"
	if help:
		return "help"
	if confirm_leave:
		return "confirm"
	if screen=="steam":
		return "connecting" if connecting else "steam"
	if screen=="run":
		if raid.phase=="lobby" and lobby_menu:
			return "settings"
		if raid.phase in ["victory","defeat"]:
			return raid.phase
	return ""

func focus_menu():
	var page=keyboard_page()
	var actions=buttons.map(func(b):return b[1])
	if page!=menu_page or not actions.has(menu_action):
		menu_page=page
		var defaults={"steam":"steam_host","confirm":"resume","defeat":"retry","victory":"regroup","bots":"bot_done"}
		menu_action=defaults.get(page,"")
		if not actions.has(menu_action):
			menu_action=actions.front() if not actions.is_empty() else ""
	if page=="":
		return
	for item in buttons:
		if item[1]==menu_action:
			var rect=item[0]
			draw_rect(rect.grow(2),GOLD,false,2)
			spark(Vector2(rect.position.x+6,rect.get_center().y),GOLD,2)
			break

const PORTRAITS=preload("res://sprites/portraits.png")
var font=FontFile.new()

func _init():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
	var c=Color("9f4346") if primary else Color("23374c")
	panel(x,y,w,h,c.lightened(.18) if hover else c,Color.WHITE if hover else (GOLD if primary else LINE))
	text_at(x+w/2,y+(h-12)/2-2,caption,MILK,12,1,false)
	buttons.append([rect,action])

func bar(x,y,w,h,ratio,c):
	box(x,y,w,h,INK)
	box(x+1,y+1,w-2,h-2,Color("38334d"))
	var fill=(w-2)*clampf(ratio,0,1)
	box(x+1,y+1,fill,h-2,c)
	box(x+1,y+1,fill,1,c.lightened(.48))
	if h>=7:
		box(x+1,y+h-3,fill,2,c.darkened(.27))

func spark(pos,c,size):
	box(pos.x-size,pos.y,2*size+1,1,c)
	box(pos.x,pos.y-size,1,2*size+1,c)

var camera_shift=0.

func layer(value):
	factor=value
	drawing_arena=value==ARENA_SCALE
	draw_set_transform(Vector2(camera_shift*2,0),0.,Vector2.ONE*factor)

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
	var pixel_scale=scale_factor*factor
	var center_px=render_point(pos)+Vector2(camera_shift*2,0)
	var scale=Vector2(-pixel_scale if flip else pixel_scale,pixel_scale)
	if is_zero_approx(rotation_angle):
		# Snap the corners of the texture, including odd-sized frames.
		var size=tex.get_size()*pixel_scale
		var origin=(center_px-size*.5).round()
		if flip:
			origin.x+=size.x
		draw_set_transform(origin,0.,scale)
		draw_texture(tex,Vector2.ZERO,tint)
	else:
		draw_set_transform(center_px.round(),rotation_angle,scale)
		draw_texture(tex,-tex.get_size()*.5,tint)
	layer(factor)

const Flight=preload("res://flight.gd")
var pilots={}
var slump=0.


func advance_flight(dt):
	if raid.phase not in ["battle","clear","loot","report"]:
		pilots.clear()
		slump=0.
		return
	slump=lerpf(slump,float(raid.boss.mode=="groggy"),1-exp(-dt*11.))
	for id in raid.party:
		if not pilots.has(id):
			var actor=Flight.new()
			actor.phase=raid.party[id].slot*1.73
			pilots[id]=actor
		pilots[id].advance(raid.party[id],dt,raid.phase=="clear")

func portrait(role,pos):
	# Each icon is an exact 56px crop of its own 112px cell at native resolution.
	var top=Vector2(role%2,int(role/2))*112+[Vector2(34,34),Vector2(37,31),Vector2(31,31),Vector2(32,24)][role]
	layer(1.)
	draw_texture_rect_region(PORTRAITS,Rect2((pos*UI_SCALE).round()-Vector2(28,28),Vector2(56,56)),Rect2(top,Vector2(56,56)))
	layer(UI_SCALE)

func backdrop(tex,position=Vector2.ZERO):
	# Backgrounds are authored at 640×360 and drawn at an exact 2×.
	layer(1.)
	draw_texture_rect(tex,Rect2((position*UI_SCALE).round(),tex.get_size()*UI_SCALE),false)
	layer(UI_SCALE)

func scenery(n):
	backdrop(art.grounds[n])
	box(0,0,640,360,Color("100d2b62"))
	# Drift behind the warning layer. Leave landing sites and safe pads clear.
	for i in 31:
		var time=anim*(.67+i%5*.09)
		var drift=sin(i*2.8+time)
		var x=fposmod(i*179+drift*14+time*5,640)
		var y=fposmod(i*137+time*[-26,24,17,-12,8][n],360)
		var fade=(.19+.16*absf(drift))*(1.0 if y<100 or y>284 else .54)
		sprite(art.spells[12+n%4],Vector2(x,y),.09+.033*(i%3),false,Color(Color.WHITE,fade),drift*.45)

func night_sky():
	backdrop(art.skies[1])
	box(0,0,640,360,Color("0e183945"))
	for i in 58:
		var x=posmod(137*i+int(anim*(2+i%5)),640)
		var y=posmod(53*i-int(anim*3.),346)
		spark(Vector2(x,y),Color(MILK,.3+.25*sin(anim*2+i)),i%2)

const TITLE_ACTIONS=["solo","steam_menu","help"]
var title_index=0

func title_screen():
	backdrop(art.skies[0])
	for i in 160:
		box(i*4,0,4,360,Color("121635",.92*(1.-smoothstep(21.,99.,i))))
	for i in 45:
		box(0,270+i*2,640,2,Color("10132b",.55*i/45.))
	for i in 47:
		var pt=Vector2(fposmod(i*197-anim*(3+i%5),640),fposmod(31*i-anim*5,360))
		spark(pt,Color(MILK,.35+.28*sin(anim*2+i)),i%2)
	var formation=[Vector2(448,202),Vector2(344,143),Vector2(306,253),Vector2(498,295)]
	for i in [1,3,2,0]:
		var at=formation[i]+Vector2(round(sin(anim+i)*5),round(sin(anim*2.+i)*5))
		for j in 15:
			var f=fposmod(j*.37+anim*.69,1.)
			var trail=at+Vector2(-20-84*f,17+12*sin(j)+f*15)
			box(trail.x,trail.y,1+(j%3)*3,1,Color(CLASS[i],1.-f))
		sprite(art.heroes[i*4],at,1.5 if i==0 else 1.)
		spark(at+Vector2(32,-31),MILK,2)
	text_at(43,57,"S T A R G R O V E",GOLD,12)
	for i in [3,2,1,0]:
		text_at(39,75+i,"별숲 원정대",MILK if i==0 else Color("72394d"),39,0,false)
	box(44,139,176,1,Color(GOLD,.56))
	spark(Vector2(226,139),GOLD,3)
	for i in 3:
		var y=168+i*39
		var active=title_index==i
		if active:
			for j in 86:
				box(41+j*2,y,2,32,Color(GOLD,.23*(1.-j/86.)))
			box(41,y,2,32,GOLD)
			spark(Vector2(57+round(sin(anim*4.)*2),y+16),GOLD,4)
		text_at(71,y+5,["원정 시작","Steam 협동","플레이 방법"][i],GOLD if active else MILK,15)
		buttons.append([Rect2(40,y,174,34),TITLE_ACTIONS[i]])
	text_at(42,322,message if message!="" else "↑ ↓   선택       Z   결정",MILK,11)
	button(536,318,85,26,"♪  ON   M" if sound.enabled else "♪  OFF   M","mute")

func steam_screen():
	night_sky()
	panel(22,22,216,316,Color("101a2df0"),LINE)
	text_at(40,38,"Steam 협동",MILK,22)
	center(130,83,"온실에서 캐릭터 선택",BLUE,11)
	for i in 4:
		sprite(art.select[i],Vector2(92+75*(i%2),143+66*floori(i/2.)),.5)
	center(130,253,"Steam 연결됨" if steam_room.available else "Steam 연결 대기",PALE,11)
	button(39,289,179,29,"돌아가기","leave")
	panel(251,22,367,316,Color("141c32ef"),LINE)
	text_at(271,40,"파티 연결",MILK,20)
	text_at(272,85,"방 만들기",GOLD,13)
	text_at(272,110,"방을 열고 온실에서 친구를 초대하세요",PALE,11)
	if not connecting:
		button(272,139,326,33,"Steam 방 만들기","steam_host",true)
	box(272,192,326,1,LINE)
	text_at(272,206,"친구 방 참가",GOLD,13)
	panel(271,235,238,32,INK,BLUE)
	center(390,242,steam_address if steam_address!="" else "Steam 로비 ID 붙여넣기",MILK if steam_address!="" else PALE,11)
	if not connecting:
		button(516,235,82,32,"참가","steam_join")
	center(434,287,message.left(37) if message!="" else "↑ ↓ 선택   ·   Enter 결정   ·   Ctrl+V 로비 ID",GOLD,10)

func room_floor(lobby_mode,opacity=1.):
	var own=raid.party[me]
	for x in 12:
		for y in 3:
			var cell=Vector2i(x,y)
			var at=Raid.room_point(cell)/1.5
			var index=floori(x/3.)
			var col=CLASS[index] if lobby_mode else LOOT_COLORS[((raid.run.previous if raid.phase=="travel" else raid.stage)+index)%4]
			if lobby_mode and y==2:
				col=GOLD
			var hot=own.cell==cell and raid.phase not in ["clear","travel"]
			var focus=raid.phase not in ["clear","travel"] and floori(own.cell.x/3.)==index and (not lobby_mode or (y==0 and own.cell.y==0))
			var fill=INK.lerp(col,.12+(.13 if focus else 0.)+(.21 if hot else 0.))
			var stroke=GOLD if hot else col
			box(at.x-23,at.y-23,46,46,Color(fill,.83*opacity))
			draw_rect(Rect2(at-Vector2(23,23),Vector2(46,46)),Color(stroke,(1. if hot else (.67 if focus else .28))*opacity),false,2 if hot else 1)
			if lobby_mode and y==2:
				for side in [-1,1]:
					draw_line(at+Vector2(side*5,5),at+Vector2(0,9),Color(GOLD,.6*opacity),1.)
			if lobby_mode and y==0:
				spark(at+Vector2(0,9),Color(col,.7*opacity),2)

func garden_actor(slot,role,pos,label,ready,mine,flip=false):
	var tint=GOLD if mine else (GREEN if ready else PALE)
	draw_circle(pos+Vector2(0,12),14,Color("080e18a8"))
	draw_arc(pos+Vector2(0,11),13,0,TAU,24,tint,1.)
	sprite(art.heroes[role*4],pos+Vector2(0,-4+round(sin(anim*3+slot)*2)),.5,flip)
	var nameplate="P%d "%(slot+1)+label
	var w=font.get_string_size(nameplate,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+8
	box(pos.x-w/2,pos.y+13,w,14,Color("0b1428ec"))
	center(pos.x,pos.y+13,nameplate,tint,10)

func lobby():
	backdrop(art.grounds[2])
	box(0,0,640,360,Color("08142c48"))
	box(0,0,640,40,Color("0c1324d4"))
	var own=raid.party[me]
	var near=Raid.shrine(own.cell)
	var online=steam_room.lobby_id!=0
	var bots=raid.run.get("roster",[])
	for i in 48:
		var pt=Vector2(42+fposmod(i*137+sin(i+anim)*7,554),43+fposmod(i*37-anim*(3+i%6),248))
		spark(pt,Color(GOLD,.3+.26*sin(anim*2+i)),i%2)
	text_at(23,9,"별빛 온실",GOLD,16)
	if me==1:
		button(120,8,100,24,"시작  "+Raid.SHORT[raid.stage]+"  ›","boss_next")
		button(225,8,72,24,Raid.DIFFICULTY[raid.run.difficulty]+"  ›","difficulty")
		button(302,8,66,24,"봇  "+str(bots.size()),"bot_setup")
		if online:
			button(380,8,67,24,"초대","steam_invite")
			button(452,8,77,24,"ID 복사","steam_copy")
	else:
		text_at(120,11,Raid.NAMES[raid.stage]+"   ·   "+Raid.DIFFICULTY[raid.run.difficulty],MILK,12)
	button(545,8,72,24,"나가기","leave")
	room_floor(true)
	for i in 4:
		var x=104+i*144
		var tint=CLASS[i]
		var rect=Rect2(x-67,43,134,100)
		var focus=near==i or rect.has_point(get_local_mouse_position()/2.)
		for k in 4:
			draw_circle(Vector2(x,87),42-k*7,Color(tint,.11 if focus else .04))
		sprite(art.select[i],Vector2(x,80+round(sin(anim*2+i)*2)),.5)
		box(x-46,119,92,19,Color("101424ee"))
		center(x,120,str(i+1)+"   "+Raid.ROLES[i],tint,12)
		box(x-46,137,92,1,tint)
		if own.role==i:
			spark(Vector2(x-40,127),GOLD,3)
			spark(Vector2(x+40,127),GOLD,3)
		buttons.append([rect,"role"+str(i)])
	var count=bots.size()
	var actors=[]
	for i in bots.size():
		var slot=raid.party.size()+i
		actors.append([slot,bots[i][0],Raid.room_point(Raid.garden_spawn(slot))/1.5,"봇",true,false,false])
	for p in raid.party.values():
		if p.ready:
			count+=1
		var label="준비" if p.ready else ("나" if p.peer==me else p.name.left(4))
		actors.append([p.slot,p.role,p.pos/1.5,label,p.ready,p.peer==me,p.face<0])
	for a in actors:
		var stack=actors.filter(func(b):return b[2].distance_to(a[2])<22.)
		var shift=(stack.find(a)-(stack.size()-1)*.5)*26
		garden_actor(a[0],a[1],a[2]+Vector2(shift,0),a[3],a[4],a[5],a[6])
	box(0,298,640,62,Color("0d1425f4"))
	box(0,298,640,1,Color(GOLD,.6))
	var role=near if near>=0 and not own.ready else own.role
	sprite(art.spells[role],Vector2(42,328),1.)
	text_at(67,304,Raid.ROLES[role]+"   ·   "+Raid.SKILLS[role][0],CLASS[role],13)
	text_at(67,324,Raid.SKILL_INFO[role][0],MILK,10)
	text_at(67,339,Raid.SKILL_INFO[role][1],PALE,10)
	var hint="윗줄 Z 직업  ·  Tab 메뉴"
	if own.ready:
		hint="파티 대기 중   ·   Z 취소"
	elif near>=0:
		hint="Z   "+Raid.ROLES[near]+" 선택"
	elif own.cell.y==2:
		hint="Z   원정 준비"
	center(316,308,"방향키 선택  ·  Z 결정" if lobby_menu else hint,GOLD,11)
	center(316,330,"Esc  그리드로" if lobby_menu else (message.left(17) if message!="" else "1 – 4 직업   ·   Tab 메뉴"),PALE,10)
	var color=GREEN if own.ready else GOLD
	panel(424,308,188,41,INK.lerp(color,.1),color)
	center(518,312,("준비 취소" if own.ready else "원정 준비")+"    %d / %d"%[count,raid.party.size()+bots.size()],color,13)
	center(518,331,"아래 칸 Z    ·    Enter",MILK,10)
	buttons.append([Rect2(424,308,188,41),"ready"])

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
			portrait(role,Vector2(133,y+19))
		text_at(151,y+10,"봇 "+str(index+1),tint,11)
		var role_name=Raid.ROLES[role] if role>=0 else "자동"
		button(220,y+6,159,25,"직업  "+role_name+"  ›","bot_role_"+str(index))
		button(389,y+6,126,25,"AI  "+BOT_LEVELS[bot_levels[index]]+"  ›","bot_level_"+str(index))
	button(222,271,196,28,"완료","bot_done",true)
	center(162,277,"Tab 이동",PALE,10)
	center(476,277,"Z 변경",PALE,10)

func guide():
	buttons.clear()
	box(0,0,640,360,Color("100e21c9"))
	panel(69,17,502,324,INK)
	center(320,31,"별숲 원정대   /   전투 안내",GOLD,19)
	var tips=[
		["방향키","한 번 누르면 한 칸 · 누르고 있으면 연속 이동"],
		["눈금","같은 눈금을 각자 사용 · 사용한 칸은 내 화면에서 빈칸"],
		["Z","마력탄 적중으로 게이지를 100% 채우고 직업 스킬 사용"],
		["빨간 칸","테두리의 시간이 다 되기 전에 안전한 칸으로 이동"],
		["X","파란 칸에서 카운터 성공 시 본인 게이지 +8%"],
		["구조","쓰러진 동료와 같은 칸 또는 상하좌우에서 2.4초 유지"],
		["무력화","보라색 막대가 차면 3.8초간 피해 1.8배"],
		["보스 연전","보상 주변 8칸에서 Z로 선택 · 분배 후 Z로 진행 투표"]]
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

func terrain_gap(at):
	var color=TERRAIN_LINES[raid.stage]
	var area=Rect2(at-Vector2(25,24),Vector2(50,48))
	draw_rect(area,Color("0a1322e8").lerp(color,.13))
	draw_rect(area,color.darkened(.4),false,1.)
	var corner=area.position+Vector2(3,3)
	match raid.stage:
		0:
			for i in 4:
				draw_line(corner+Vector2(0.,9.*i),corner+Vector2(44.,9.*i+6.),color.darkened(.28),2.)
		1:
			draw_arc(at,15.,.44,4.9,17,color,.9)
			spark(at+Vector2(6,-4),color,2)
		2:
			for i in 4:
				var y=at.y-12+i*8
				draw_polyline(PackedVector2Array([Vector2(at.x-22,y),Vector2(at.x-8,y+5),Vector2(at.x+5,y-3),Vector2(at.x+21,y+4)]),color,1.)
		3:
			draw_polyline(PackedVector2Array([at+Vector2(-21,12),at+Vector2(-6,-12),at+Vector2(7,-5),at+Vector2(19,-20)]),color,2.)
		4:
			center(at.x,at.y-10,"×",color,15)
			draw_rect(area.grow(-7),color.darkened(.33),false,1.)

func board():
	var b=raid.boss
	var mine=raid.party[me]
	var edge=BOSS_COLORS[raid.stage]
	var base=BOARD_COLORS[raid.stage]
	box(32,55,576,254,Color("12162ab5"))
	draw_rect(Rect2(31,54,578,256),edge,false,1)
	for x in [31,609]:
		for y in [54,310]:
			spark(Vector2(x,y),GOLD,3)
	for y in Raid.Grid.AREA.size.y:
		for x in Raid.Grid.AREA.size.x:
			var c=Vector2i(x,y)
			if Raid.Grid.TERRAIN[raid.stage][y][x]==".":
				terrain_gap(Raid.point(c)/1.5)
	for c in raid.run.holes:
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
		draw_rect(Rect2(x+.5,y+.5,49,47),Color(border,.96 if risk or safe else .75),false,1)
		box(x+1,y+1,48,46,Color(face,.91 if risk or safe or light else .55))
		box(x+1,y+45,48,2,Color(face.darkened(.28),.64))
		box(x+2,y+1,46,1,Color(face.lightened(.09),.45))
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
		if cell in b.roots:
			draw_polyline(PackedVector2Array([at+Vector2(-16,16),at+Vector2(-6,8),at+Vector2(-2,14),at+Vector2(9,6),at+Vector2(16,14)]),Color("94dc9f"),2.)
		var count=0 if raid.phase=="loot" else raid.die_available(mine,cell)
		var rolling=raid.run.rolling.get(cell,0.) if count>0 else 0.
		if cell in b.cracks:
			draw_polyline(PackedVector2Array([at+Vector2(-21,-22),at+Vector2(-3,-6),at+Vector2(-9,2),at+Vector2(19,22)]),INK,3.)
		var dots=(MILK if risk else (GOLD if count>=5 else Color("c3b5b8")))
		if safe:
			dots=GREEN.lightened(.28)
		if rolling>0 and count:
			rolling_die(at,cell,count,rolling,dots)
		for offset in (DOTS[count-1] if count and (rolling<=0) else []):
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
		if cell==b.cell:
			draw_rect(Rect2(x+1,y+1,48,46),RED,false,2)
	if b.mode=="core":
		party_markers()

func party_markers():
	var b=raid.boss
	for cell in b.pads:
		var at=Raid.point(cell)/1.5
		draw_rect(Rect2(at-Vector2(23,22),Vector2(46,44)),GOLD,false,2)
		if raid.stage==4:
			for id in b.goals:
				if b.goals[id]==cell and raid.party.has(id):
					var color=GOLD if id==me else CLASS[raid.party[id].role]
					var label="P%d · %d"%[raid.party[id].slot+1,b.faces[cell]]
					box(at.x-22,at.y-20,40,13,INK)
					center(at.x-2,at.y-21,label,color,10)
		else:
			draw_arc(at,16.+sin(anim*10.)*2,0,TAU,24,GOLD,2)
	for id in b.marked:
		if raid.party.has(id) and raid.party[id].hp>0:
			var at=raid.party[id].pos/1.5
			draw_arc(at,35.,0.,TAU,32,Color("b0b1ffa9"),2.)
	for pair in b.pairs:
		if not raid.party.has(pair[0]) or not raid.party.has(pair[1]):
			continue
		var a=raid.party[pair[0]]
		var ally=raid.party[pair[1]]
		if a.hp>0 and ally.hp>0:
			var color=GREEN if Raid.Grid.distance(a.cell,ally.cell)<=2 else RED
			draw_dashed_line(a.pos/1.5,ally.pos/1.5,color,2.,5.)
			for p in [a,ally]:
				draw_arc(p.pos/1.5,14.,.15,TAU-.15,24,color,1.5)

# Local impact recoil is display-only. Keep the board, HUD and simulation still.
func recoil():
	return (Vector2(sin(anim*107.),cos(anim*83.)*.68)*shake).round()

func shatter(at,start,t):
	var fade=1.-t
	var span=1.-pow(fade,3.)
	var cyan=Color("64e8ff",fade)
	var white=Color("f7ffff",fade)
	var axis=start.direction_to(at)
	if axis.is_zero_approx():
		axis=Vector2.RIGHT
	var normal=axis.orthogonal()
	if t<.26:
		draw_line(start,at+axis*48,Color("4fcfff",.64-t*2),9.-26.*t)
		draw_line(start,at+axis*48,white,3.)
	for i in 18:
		var d=axis.rotated(i*TAU/18.+.13)
		var length=54.+float((i*19)%57)
		var head=at+d*(15.+span*length)
		var tail=head-d*(6.+float(i%4)*7.)*fade
		draw_line(tail,head,cyan if i%3 else white,1.+2.*fade)
		if i%3==1:
			spark(head,white,1+int(3.*fade))
	for j in [-1,1]:
		var a=axis.angle()+j*1.57
		draw_arc(at,23+span*65,a-1.15,a+1.15,22,cyan,1.+3.*fade)
		var edge=at+normal*j*(32+span*110)
		draw_line(at+normal*j*span*77,edge,white,1.+3.*fade)
	if t<.58:
		sprite(art.burst(2,t/.58),at,2.25,false,Color(1,1,1,fade))

func boss_art():
	var b=raid.boss
	var frame=3 if b.mode=="groggy" else (2 if b.slam>0 else int(not b.hazard.is_empty()))
	var lift=round(3*sin(anim*3)+slump*16)
	var brightness=1.+b.flash*2.
	var center_at=b.pos+Vector2(0,lift-10)
	center_at=center_at.clamp(Vector2(82,149),Vector2(878,393))+recoil()
	for e in raid.effects:
		if e[1]=="shatter":
			var age=e[5]-e[4]
			frame=3 if age<.27 else frame
			center_at+=e[6].direction_to(e[0])*round(9.*sin(PI*age/e[5])*(e[4]/e[5]))
			brightness+=maxf(0.,1.4-age*13.)
	var contact=Raid.point(b.cell)
	draw_circle(contact,33,Color("160e20aa"))
	draw_arc(contact,32,0,TAU,32,RED,2)
	var near=false
	for actor in raid.party.values():
		if actor.pos.distance_to(center_at)<88:
			near=true
	sprite(art.monsters[raid.stage*4+frame],center_at,BOSS_SCALE,false,Color(brightness,brightness,brightness,.86 if near else 1.))
	for c in b.hazard:
		var at=Raid.point(c)
		if c!=b.cell and at.distance_to(center_at)<135:
			for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				var pt=at+corner*31
				var tint=BLUE if b.mode=="counter" else RED
				draw_line(pt,pt-Vector2(0,corner.y*8),tint,2)
				draw_line(pt,pt-Vector2(corner.x*8,0),tint,2)
	if b.ward:
		var direction=Vector2(Raid.Grid.DIR[b.side]).angle()
		draw_arc(contact,42.,direction-1.52,direction+1.52,24,Color("355674"),7.)
		draw_arc(contact,42.,direction-1.52,direction+1.52,24,Color("ffdcae"),3.)
	if b.mode=="counter":
		sprite(art.spells[8],b.pos+Vector2(Raid.Grid.DIR[b.side])*75,1.5)

func wake(pos,dir,power):
	var side=dir.orthogonal()
	var tail=pos-dir*17+Vector2(0,6)
	for i in [-1,1]:
		var start=tail+side*i*5
		draw_line(start,start-dir*14*power,Color(BLUE,power*.53),1.5)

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
			sprite(art.spells[9],at+Vector2(0,sin(anim*4.)*2-5),1.5)
			bar(at.x-21,at.y+17,42,6,p.down/Raid.RESCUE_TIME,GREEN)
		else:
			draw_circle(at+Vector2(0,14),19,Color("120c258a"))
			draw_arc(at+Vector2(0,14),19,0,TAU,20,color,1.5)
			if pilots.has(id):
				var pilot=pilots[id]
				pilot.draw_pose(self,p.role,at)
			else:
				sprite(art.heroes[p.role*4],at-Vector2(0,10),PLAYER_SCALE,p.face<0)
		var label=at+Vector2(0,20 if raid.phase in ["loot","report"] else -55)
		if label.y<82:
			label=Vector2(at.x+(-36 if at.x>480 else 36),82)
		box(label.x-14,label.y,28,14,INK)
		center(label.x,label.y-2,"P"+str(p.slot+1),color,12)
		if p.hp>0 and raid.phase=="battle":
			bar(at.x-19,at.y+26,38,5,float(p.hp)/p.max,color)

func particles():
	for shot in raid.bullets:
		if shot[3]<0:
			continue
		var at=shot[10]
		var norm=shot[11].direction_to(at)
		var c=CLASS[shot[7]] if shot[6] else BLUE
		var a=1. if shot[1]==me else ALLY_OPACITY
		var size=5 if shot[6] else 2.8
		var past=at-norm*minf(17,shot[0].distance_to(at))
		draw_line(past,at,Color(c,a*.42),size)
		if shot[6]:
			sprite(art.spells[4+shot[7]],at,PLAYER_SCALE,false,Color(1,1,1,a),norm.angle() if shot[7]<2 else 0.)
		else:
			draw_circle(at,4,Color(c,a*.43))
			draw_circle(at,2.6,Color(c,a))
			spark(at,Color(MILK,a),2)
	for e in raid.effects:
		var t=1.-e[4]/e[5]
		if e[1]=="shatter":
			shatter(e[0],e[6],t)
			continue
		if e[1]=="guard" or e[1]=="rescue":
			sprite(art.burst(2 if e[1]=="guard" else 3,t),e[0],1.5)
			continue
		if e[1]=="damage" and e[8]==me:
			var size=19 if e[7] else 15
			var tint=GOLD if e[7] else MILK
			var at=e[0]+Vector2(18. if e[7] else -18.,-42.-t*28.)
			at.y=maxf(at.y,86.)
			var opacity=minf(1.,(1.-t)*3.8)
			for offset in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
				center(at.x+offset.x,at.y+offset.y,e[3],Color(INK,opacity),size)
			center(at.x,at.y,e[3],Color(tint,opacity),size)
			continue
		if e[1]!="hit":
			continue
		var alpha=1. if e[8]==me else ALLY_OPACITY
		var role=raid.party[e[8]].role if e[7] and raid.party.has(e[8]) else 1
		sprite(art.burst(role,t),e[0],1.5 if e[7] or (e[8]==me and t<.45) else .75,false,Color(1,1,1,alpha))
		if e[8]==me and t<.5:
			var d=raid.boss.pos.direction_to(e[0])
			for a in [-.8,.24,.8]:
				var ray=d.rotated(a)
				draw_line(e[0]+ray*(6+t*38),e[0]+ray*(22+t*16),Color(GOLD,1.-2.*t),2.)

func counter_banner():
	for effect in raid.effects:
		if effect[1]!="counter_success":
			continue
		var elapsed=effect[5]-effect[4]
		var opacity=clampf(effect[4]*4.0,0,1)
		var rise=round(8.0*(1.0-exp(-elapsed*16.0)))
		var position=Vector2(320,103-rise)
		var tint=BLUE.lerp(MILK,clampf(1.0-elapsed*4.0,0,1))
		box(position.x-88,position.y+15,22,1,Color(BLUE,opacity))
		box(position.x+66,position.y+15,22,1,Color(BLUE,opacity))
		for offset in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
			center(position.x+offset.x,position.y+offset.y,"카운터 성공",Color(INK,opacity),20)
		center(position.x,position.y,"카운터 성공",Color(tint,opacity),20)
		var width=font.get_string_size(str(effect[3]),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+16
		box(position.x-width*.5,position.y+25,width,18,Color(INK,.87*opacity))
		center(position.x,position.y+25,effect[3],Color(MILK,opacity),12)

func cutins():
	var index=0
	for id in raid.party:
		var actor=raid.party[id]
		if actor.cutin<=.45:
			continue
		var elapsed=1.35-actor.cutin
		var visibility=clampf(minf(elapsed*9.0,(actor.cutin-.45)*6.0),0,1)
		var position=Vector2(492+index*35-9*(1-visibility),2)
		var center_px=(position+Vector2(14,14)).round()
		draw_rect(Rect2(center_px-Vector2(15,15),Vector2(30,30)),CLASS[actor.role],false,1.)
		portrait(actor.role,center_px)
		index+=1

func hud():
	var b=raid.boss
	var p=raid.party[me]
	panel(158,4,324,31,Color("122039"),LINE)
	text_at(168,6,"%02d:%02d"%[int(b.elapsed/60),int(b.elapsed)%60],PALE,10)
	center(320,5,Raid.NAMES[raid.stage],MILK,12)
	panel(12,5,128,29,Color("15142be8"),LINE)
	text_at(21,12,Raid.DIFFICULTY[raid.run.difficulty],GOLD,11)
	text_at(130,12,"보스  %d / %d"%[raid.run.leg+1,Raid.BOSS_COUNT],MILK,11,2)
	panel(513,30,119,22,Color("15142be8"),LINE)
	text_at(626,32,"눈금 복원 %.1f초"%raid.run.refresh,BLUE,10,2)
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
	var role_color=CLASS[p.role]
	panel(30,315,233,41,Color("17152aee"),role_color.darkened(.2))
	portrait(p.role,Vector2(50,335))
	text_at(72,317,"P%d"%(p.slot+1),role_color,10)
	text_at(177,317,"%d / %d"%[p.hp,p.max],MILK,10,2)
	bar(71,332,107,9,float(p.hp)/p.max,RED)
	bar(71,343,107,6,p.energy/100.,GOLD)
	for index in 2:
		var x=185+37*index
		var ratio=p.energy/100. if index==0 else 1.-p.cd[1]/Raid.COUNTER_COOLDOWN
		var c=GOLD if index==0 else BLUE
		panel(x,319,33,33,INK,c if ratio>=1 else LINE)
		sprite(art.spells[p.role] if index==0 else art.spells[8],Vector2(x+16,335),1.)
		if ratio<1:
			box(x+1,320,31,31,Color("100d22ab"))
			center(x+16,327,"%d%%"%int(p.energy) if index==0 else "%.1f"%p.cd[1],MILK,11)
		else:
			spark(Vector2(x+30,321),c,2+int(sin(anim*6.)>0))
		bar(x+2,347,29,4,ratio,c)
	var row=0
	for id in raid.party:
		if id==me:
			continue
		var q=raid.party[id]
		var y=316+row*13
		var c=CLASS[q.role]
		box(472,y,137,13,Color("191326e5"))
		text_at(480,y-2,"P%d"%(q.slot+1),c,10)
		bar(505,y+3,97,7,float(q.hp)/q.max if q.hp>0 else q.down/Raid.RESCUE_TIME,c if q.hp>0 else GREEN)
		row+=1
	if p.hp<=0:
		center(320,279,"구조 대기 중   %.1f초"%(Raid.RESCUE_TIME-p.down),MILK,13)

func victory_screen():
	backdrop(art.skies[0])
	box(0,0,640,360,Color("0c1324c7"))
	panel(87,44,466,270,INK,GOLD.darkened(.25))
	center(320,66,"원정 완료",GOLD,26)
	center(320,108,"%s · 보스 5마리 격파"%Raid.DIFFICULTY[raid.run.difficulty],MILK,14)
	var own=raid.party[me]
	var elapsed=maxf(.01,raid.run.time+raid.clock)
	center(320,135,"클리어 전투 %.1f초   ·   내 평균 %.1f DPS"%[elapsed,(own.total+own.damage)/elapsed],PALE,12)
	center(320,163,"내 누적 피해 %d   ·   카운터 %d   ·   구조 %d"%[own.total+own.damage,own.counters+own.blocks,own.rescues+own.saves],BLUE,12)
	for i in 4:
		var at=Vector2(201+79*i,220)
		sprite(art.spells[Raid.LOOT_ICONS[i]],at,.5)
		center(at.x,at.y+15,"×%d"%own.items[i],GOLD,11)
	center(320,249,"← → 선택   ·   Z / Enter 결정",PALE,10)
	var regroup=me==1
	button(106,270,190,29,"타이틀","leave")
	if regroup:
		button(301,270,229,29,"온실로","regroup",true)

const LOOT_COLORS=[Color("fbd083"),Color("c8abff"),Color("89dcff"),Color("ff9b98")]

func damage_strip():
	var rows=raid.party.values()
	rows.sort_custom(func(a,b):return a.damage>b.damage if a.damage!=b.damage else a.slot<b.slot)
	var peak=maxf(1.,rows[0].damage)
	var seconds=maxf(.01,raid.clock)
	panel(12,5,616,55,Color("0c1427ee"),LINE)
	text_at(24,12,Raid.SHORT[raid.stage]+(" 전멸" if raid.phase=="defeat" else " 격파"),RED if raid.phase=="defeat" else GOLD,14)
	text_at(24,35,"%02d:%02d   ·   %d/5"%[int(seconds/60),int(seconds)%60,raid.run.leg+1],PALE,10)
	for i in rows.size():
		var p=rows[i]
		var x=119+125*i
		var col=CLASS[p.role]
		box(x,11,1,42,Color(LINE,.6))
		if raid.phase=="report":
			sprite(art.spells[Raid.LOOT_ICONS[raid.run.awards[p.peer]]],Vector2(x+19,29),.5)
		else:
			portrait(p.role,Vector2(x+19,30))
		text_at(x+37,10,"P%d"%(p.slot+1),GOLD if p.peer==me else col,11)
		text_at(x+117,10,"%.1f DPS"%(p.damage/seconds),MILK,10,2)
		bar(x+37,26,80,5,p.damage/peak,col)
		text_at(x+37,35,"구조 %d"%p.saves,GREEN,10)
		text_at(x+117,35,"카운터 %d"%p.blocks,BLUE,10,2)

func defeat_scene():
	box(0,0,640,360,Color("100f2080"))
	damage_strip()
	center(320,128,"원정대 전멸",RED,23)
	center(320,163,"← → 선택   ·   Z / Enter 결정",MILK,11)
	button(98,186,115,31,"타이틀","leave")
	if me==1:
		button(223,186,115,31,"온실","regroup")
		button(348,186,195,31,"재도전","retry",true)
	else:
		center(406,193,"방장 선택 대기",BLUE)

func loot_scene():
	var mine=raid.party[me]
	var near=raid.selectable_loot(mine.cell)
	var picked=0
	for p in raid.party.values():
		if p.pick>=0:
			picked+=1
	room_floor(false)
	for i in raid.run.loot.size():
		var item=raid.run.loot[i]
		var id=item.id
		var at=Raid.room_point(item.cell)/1.5
		var col=LOOT_COLORS[id]
		var locked=mine.pick==id
		var active=near==id
		var x=at.x
		panel(x-70,71,140,54,INK.lerp(col,.19 if active else .04),GOLD if locked else (col if active else LINE))
		center(x,76,Raid.LOOT_NAMES[id],col,13)
		center(x,96,Raid.LOOT_DESCRIPTIONS[id],MILK,10)
		if active:
			box(x-64,121,128,2,col)
		var rise=smoothstep(0.,.34,raid.timer)
		var pt=at-Vector2(0,round(7*sin(PI*rise)))
		draw_circle(at,22,INK)
		draw_arc(at,21,0,TAU,8,col,2. if active else 1.)
		if active:
			for k in 4:
				spark(at+Vector2.from_angle(anim*1.6+k*PI*.5)*20,col,2)
		sprite(art.spells[Raid.LOOT_ICONS[id]],pt+Vector2(0,round(sin(anim*3+i)*2)),1.)
		var voters=[]
		for p in raid.party.values():
			if p.pick==id:
				voters.append(p)
		for j in voters.size():
			var p=voters[j]
			var vx=x+(j-(voters.size()-1)*.5)*24
			box(vx-11,126,22,14,INK)
			center(vx,126,"P%d"%(p.slot+1),GOLD if p.peer==me else CLASS[p.role],10)
	layer(ARENA_SCALE)
	combatants()
	layer(UI_SCALE)
	damage_strip()
	box(0,302,640,58,Color("0c1427ef"))
	text_at(32,309,"전리품 선택   %d / %d"%[picked,raid.party.size()],GOLD,13)
	text_at(32,333,"전원 선택 시 분배   ·   경합 시 추첨",PALE,10)
	var prompt="아이템 주변 8칸에서 Z"
	if near>=0:
		prompt="Z   "+Raid.LOOT_NAMES[near]+(" 취소" if near==mine.pick else " 선택")
	text_at(605,309,prompt,MILK,13,2)
	text_at(605,333,"내 선택   "+Raid.LOOT_NAMES[mine.pick] if mine.pick>=0 else "대각선에서도 선택 가능",GOLD if mine.pick>=0 else PALE,10,2)

func camp_scene():
	room_floor(false)
	layer(ARENA_SCALE)
	combatants()
	var t=1.-raid.timer/Raid.REPORT_TIME
	var votes=0
	for p in raid.party.values():
		var item=raid.run.awards[p.peer]
		var at=p.pos+Vector2(0,-27)
		if t<1.:
			for drop in raid.run.loot:
				if drop.id==item:
					at=Raid.room_point(drop.cell).lerp(at,smoothstep(0.,1.,t))-Vector2(0,62*sin(t*PI))
			spark(at,GOLD,6)
			sprite(art.spells[Raid.LOOT_ICONS[item]],at,PLAYER_SCALE)
		if p.depart:
			votes+=1
	layer(UI_SCALE)
	damage_strip()
	var own=raid.party[me]
	var reward=raid.run.awards[me]
	panel(146,76,348,47,INK,LOOT_COLORS[reward])
	sprite(art.spells[Raid.LOOT_ICONS[reward]],Vector2(174,100),1.)
	text_at(202,80,Raid.LOOT_NAMES[reward]+" 획득",GOLD,13)
	text_at(202,101,Raid.LOOT_DESCRIPTIONS[reward],MILK,10)
	text_at(476,92,"추첨 보상" if own.pick!=reward else "선택 보상",PALE,10,2)
	box(0,302,640,58,Color("0c1427ef"))
	var dest="원정 완료" if raid.run.leg+1>=Raid.BOSS_COUNT else "다음  ·  "+Raid.SHORT[(raid.stage+1)%Raid.BOSS_COUNT]
	text_at(32,321,dest,GOLD,13)
	for p in raid.party.values():
		var x=166+p.slot*45
		var color=GREEN if p.depart else LINE
		panel(x,318,41,26,INK,color)
		center(x+20,323,"P"+str(p.slot+1),color if p.depart else PALE,10)
	text_at(407,322,"%d / %d"%[votes,raid.party.size()],MILK,12,2)
	if raid.timer<=.55:
		button(428,315,181,31,"투표 취소    Z" if own.depart else "진행에 투표    Z","depart",not own.depart)
	else:
		center(518,322,"아이템 획득 중",PALE,11)

func travel_scene():
	var t=clampf(1.-raid.timer/Raid.TRAVEL_TIME,0.,1.)
	var stride=smoothstep(0.,1.,t)
	var scroll=round(640.*stride)
	backdrop(art.grounds[raid.run.previous],Vector2(-scroll,0))
	backdrop(art.grounds[raid.stage],Vector2(640-scroll,0))
	box(0,0,640,360,Color("100d2b62"))
	camera_shift=-scroll
	layer(UI_SCALE)
	room_floor(false,1.-smoothstep(.0,.45,t))
	camera_shift=640-scroll
	layer(UI_SCALE)
	board()
	layer(ARENA_SCALE)
	boss_art()
	camera_shift=0
	layer(UI_SCALE)
	for p in raid.party.values():
		var from=raid.run.departure[p.peer]/1.5
		var to=p.pos/1.5
		var pos=from.lerp(to,stride)+Vector2(minf(54.,617.-from.x)*sin(PI*t),-(45.+p.slot*8)*sin(PI*t))
		var airborne=t>.06 and t<.92
		var pose=1+int(t*12+p.slot)%3
		if airborne:
			for j in 3:
				box(pos.x-34-j*6,pos.y-2+j*4,19-j*4,1,Color(CLASS[p.role],.58*sin(PI*t)))
		sprite(art.flight[p.role*4+pose] if airborne else art.heroes[p.role*4],pos-Vector2(0,4),.5,t>.9 and p.face<0)
	center(320,14,Raid.NAMES[raid.stage],Color(MILK,sin(PI*t)),15)

func clear_scene():
	var t=Raid.CLEAR_TIME-raid.timer
	var at=raid.boss.pos
	var pulse=smoothstep(.68,Raid.CLEAR_TIME,t)
	for cell in raid.zones:
		var center_pt=Raid.point(cell)/1.5
		var size=48.*(1.-smoothstep(0.,.64,t))
		if size>1:
			var square=Rect2(center_pt-Vector2.ONE*size*.5,Vector2.ONE*size)
			draw_rect(square,Color(BOARD_COLORS[raid.stage],.72))
			draw_rect(square,Color(BOSS_COLORS[raid.stage],.34),false)
	if pulse>0.:
		room_floor(false,pulse)
	layer(ARENA_SCALE)
	combatants()
	if t<.68:
		sprite(art.monsters[4*raid.stage+3],boss_display_point(at+Vector2(sin(90*t)*5,-12+t*18),raid.stage,BOSS_SCALE),BOSS_SCALE,false,Color(1+t*4,1+t*3,1+t*2),0.)
		draw_line(at-Vector2(88,-45)*t,at+Vector2(88,-45)*t,MILK,1+t*9)
	else:
		var f=t-.68
		if f<.5:
			sprite(art.burst(1,f*2),at,3.75)
		draw_arc(at,10+f*245,0,TAU,80,Color(GOLD,maxf(0,1-f*2.2)),5)
		for j in 86:
			var pt=at+Vector2.from_angle(j*2.4)*sqrt(f)*(48+j*2)+Vector2(0,f*f*90)
			spark(pt,Color([GOLD,GREEN,MILK][j%3],maxf(0,1-f*2.1)),j%4+1)
		for i in 4:
			var stop=Raid.room_point(Raid.LOOT_CELLS[i])
			var item=(raid.stage+i)%4
			var pos=at.lerp(stop,pulse)-Vector2(0,90*sin(pulse*PI))
			sprite(art.spells[Raid.LOOT_ICONS[item]],pos,1.5,false,Color(Color.WHITE,minf(1.,f*9.)))
	layer(2)
	if t>.5:
		var fade=smoothstep(.5,.73,t)
		box(206,9,228,32,Color(INK,.83*fade))
		center(320,14,Raid.SHORT[raid.stage]+" 격파",Color(GOLD,fade),16)

func _draw():
	layer(2)
	buttons.clear()
	if screen=="title":
		title_screen()
	elif screen=="steam":
		steam_screen()
	elif raid.phase=="lobby":
		lobby()
	elif raid.party.has(me) and raid.phase=="travel":
		travel_scene()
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
		elif raid.phase=="loot":
			loot_scene()
		elif raid.phase=="report":
			camp_scene()
		elif raid.phase=="clear":
			clear_scene()
		elif raid.phase=="victory":
			victory_screen()
		else:
			defeat_scene()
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
	focus_menu()
