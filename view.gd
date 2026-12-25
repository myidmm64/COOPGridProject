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
	var pixel_scale=scale_factor*factor
	var center_px=render_point(pos)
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

func title_screen():
	night_sky()
	button(451,16,91,24,"조작법 F1","help")
	button(548,16,74,24,"♪ ON" if sound.enabled else "♪ OFF","mute")
	for y in 126:
		box(0,y,640,1,Color(INK,.68*(1.-smoothstep(92.,126.,y))))
	center(320,46,"S T A R G R O V E",GOLD,13)
	center(320,65,"별숲 원정대",MILK,38)
	for i in 4:
		var at=Vector2(179+94*i,184+sin(anim*2+i)*4)
		draw_circle(at+Vector2(0,40),17,Color(CLASS[i],.16))
		sprite(art.select[i],at,1.,i>1)
		spark(at+Vector2(-39,19),CLASS[i],2)
	panel(111,254,418,81,Color("101a2ded"),LINE)
	button(124,266,192,34,"혼자 또는 봇과 함께    Z","solo",true)
	button(324,266,192,34,"Steam 협동","steam_menu")
	center(320,307,message if message!="" else "1–4인  ·  주사위 전장  ·  보스 5연전",PALE,11)

func steam_screen():
	night_sky()
	panel(22,22,216,316,Color("101a2df0"),LINE)
	text_at(40,38,"Steam 협동",MILK,22)
	center(130,83,"야영지에서 캐릭터 선택",BLUE,11)
	for i in 4:
		sprite(art.select[i],Vector2(92+75*(i%2),143+66*floori(i/2.)),.5)
	center(130,253,"Steam 연결됨" if steam_room.available else "Steam 연결 대기",PALE,11)
	button(39,289,179,29,"돌아가기","leave")
	panel(251,22,367,316,Color("141c32ef"),LINE)
	text_at(271,40,"파티 연결",MILK,20)
	text_at(272,85,"방 만들기",GOLD,13)
	text_at(272,110,"방을 열고 준비실에서 친구를 초대하세요",PALE,11)
	if not connecting:
		button(272,139,326,33,"Steam 방 만들기","steam_host",true)
	box(272,192,326,1,LINE)
	text_at(272,206,"친구 방 참가",GOLD,13)
	panel(271,235,238,32,INK,BLUE)
	center(390,242,steam_address if steam_address!="" else "Steam 로비 ID 붙여넣기",MILK if steam_address!="" else PALE,11)
	if not connecting:
		button(516,235,82,32,"참가","steam_join")
	center(434,287,message.left(37),GOLD,10)

func lobby():
	night_sky()
	var own=raid.party[me]
	var role=own.role
	var online=steam_room.lobby_id!=0
	text_at(24,13,"별숲 야영지",GOLD,19)
	if me==1:
		button(209,13,117,25,"첫 상대  "+Raid.SHORT[raid.stage]+"  ›","boss_next")
		button(331,13,79,25,Raid.DIFFICULTY[raid.run.difficulty]+"  ›","difficulty")
		button(415,13,94,25,"봇 설정  "+str(mini(bot_count,bot_capacity())),"bot_setup")
	else:
		text_at(220,17,Raid.NAMES[raid.stage]+"    ·    "+Raid.DIFFICULTY[raid.run.difficulty],BLUE,12)
	button(520,13,98,25,"나가기","leave")
	panel(21,51,353,290,Color("101a2df0"),LINE)
	text_at(37,63,"캐릭터 선택",MILK,15)
	text_at(356,67,"← →   또는   1 – 4",PALE,10,2)
	for i in 4:
		var x=35+82*i
		var rect=Rect2(x,94,77,105)
		var hover=rect.has_point(get_local_mouse_position()/2.)
		panel(x,94,77,105,INK.lerp(CLASS[i],.22 if role==i else (.12 if hover else .03)),CLASS[i] if role==i or hover else LINE.darkened(.4))
		sprite(art.select[i],Vector2(x+38,135+(sin(anim*3)*3 if role==i else 0)),.5)
		center(x+38,173,Raid.ROLES[i],CLASS[i] if role==i else PALE,12)
		if role==i:
			box(x+8,195,61,2,CLASS[i])
		buttons.append([rect,"role"+str(i)])
	sprite(art.spells[role],Vector2(60,240),.5)
	text_at(88,210,Raid.SKILLS[role][0],CLASS[role],14)
	text_at(88,232,Raid.SKILL_INFO[role][0],MILK,11)
	text_at(88,249,"특수기  ·  "+Raid.SKILL_INFO[role][1],PALE,10)
	button(36,286,323,37,"준비 취소    Z" if own.ready else "이 캐릭터로 준비    Z","ready",not own.ready)
	panel(386,51,232,290,Color("101a2df0"),LINE)
	text_at(400,63,"파티",MILK,15)
	text_at(604,66,"전원 준비 시 출발",GREEN,10,2)
	var members=raid.party.values()
	members.sort_custom(func(a,b):return a.slot<b.slot)
	for i in 4:
		var y=94+i*44
		panel(398,y,208,39,INK,LINE.darkened(.45))
		if i>=members.size():
			var bots=raid.run.get("roster",[])
			if i-members.size()<bots.size():
				var bot=bots[i-members.size()]
				portrait(bot[0],Vector2(419,y+20))
				text_at(442,y+3,"P%d  동료 봇"%(i+1),PALE,11)
				text_at(442,y+20,Raid.ROLES[bot[0]],CLASS[bot[0]],10)
				text_at(596,y+10,BOT_LEVELS[bot[1]],BLUE,10,2)
			else:
				center(502,y+10,"빈 자리",PALE,10)
			continue
		var p=members[i]
		portrait(p.role,Vector2(419,y+20))
		text_at(442,y+3,"P%d  "%(i+1)+(p.name.left(7) if p.name!="" else Raid.ROLES[p.role]),MILK,11)
		text_at(442,y+20,Raid.ROLES[p.role]+("  ·  나" if p.peer==me else ""),CLASS[p.role],10)
		text_at(596,y+10,"준비" if p.ready else "선택 중",GREEN if p.ready else PALE,10,2)
	if online:
		center(502,272,message.left(20) if message!="" else str(steam_room.lobby_id),BLUE,10)
		if me==1:
			button(399,294,100,28,"친구 초대","steam_invite")
			button(503,294,102,28,"ID 복사","steam_copy")
	else:
		for i in 5:
			sprite(art.monsters[((raid.stage+i)%5)*4],Vector2(422+i*40,301),.5)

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
		["무력화","보라색 막대가 차면 4.3초간 피해 1.8배"],
		["보스 연전","보상 옆에서 투표 · Tab 기록 보기 · Z 전원 동의로 출발"]]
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
		if rolling>0 and count and raid.phase!="intro":
			rolling_die(at,cell,count,rolling,dots)
		for offset in (DOTS[count-1] if count and (rolling<=0 or raid.phase=="intro") else []):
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
		var label=at+Vector2(0,-55)
		if label.y<82:
			label=Vector2(at.x+(-36 if at.x>480 else 36),82)
		box(label.x-14,label.y,28,14,INK)
		center(label.x,label.y-2,"P"+str(p.slot+1),color,12)
		if p.hp>0:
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

func entrance():
	var elapsed=Raid.INTRO-raid.timer
	var t=clampf(elapsed*3.,0.,1.)
	var a=minf(t,clampf(raid.timer*3.,0.,1.))
	box(0,0,640,360,Color("0d0b1ec5",a*.65))
	if a<.05:
		return
	var c=BOSS_COLORS[raid.stage].lightened(.25)
	box(0,113,640,134,Color(INK,.91*a))
	box(0,113,640*t,1,c)
	box(640*(1-t),246,640*t,1,c)
	sprite(art.monsters[raid.stage*4+1],Vector2(187-30*(1-t),179),1.,false,Color(Color.WHITE,a))
	text_at(265,136,"B O S S    %02d     /     %02d"%[raid.run.leg+1,Raid.BOSS_COUNT],c,11)
	text_at(263,158,Raid.NAMES[raid.stage],MILK,22)
	text_at(265,199,"방향키  이동      Z  스킬      X  카운터",PALE,11)
	bar(265,222,236,4,elapsed/Raid.INTRO,c)

func victory_screen():
	backdrop(art.skies[0])
	box(0,0,640,360,Color("0c1324c7"))
	panel(87,44,466,270,INK,GOLD.darkened(.25))
	center(320,66,"원정 완료",GOLD,26)
	center(320,108,"%s · 보스 5마리 격파"%Raid.DIFFICULTY[raid.run.difficulty],MILK,14)
	center(320,135,"전체 전투 시간 %.1f초"%(raid.run.time+raid.clock),PALE,12)
	var own=raid.party[me]
	center(320,163,"내 누적 피해 %d   ·   카운터 %d   ·   구조 %d"%[own.total+own.damage,own.counters+own.blocks,own.rescues+own.saves],BLUE,12)
	for i in 4:
		var at=Vector2(201+79*i,220)
		sprite(art.spells[Raid.LOOT_ICONS[i]],at,.5)
		center(at.x,at.y+15,"×%d"%own.items[i],GOLD,11)
	var regroup=me==1
	button(106,270,190,29,"타이틀","leave")
	if regroup:
		button(301,270,229,29,"야영지로   ENTER","regroup",true)

func end_screen(win):
	if win:
		backdrop(art.skies[0])
	box(0,0,640,360,Color("100f20b8"))
	var rows=raid.party.values()
	rows.sort_custom(func(a,b):return a.damage>b.damage)
	var elapsed=maxf(.01,raid.boss.elapsed)
	var total=maxf(1,rows.reduce(func(sum,p):return sum+p.damage,0))
	text_at(44,21,Raid.SHORT[raid.stage]+(" 격파" if win else " · 전멸"),MILK if win else RED,25)
	if win:
		sprite(art.spells[10],Vector2(207,35),.5)
	text_at(594,32,Raid.DIFFICULTY[raid.run.difficulty]+"   ·   %d / %d    ·    재도전 %d회    ·    %.1f초"%[raid.run.leg+1,Raid.BOSS_COUNT,raid.run.retries,elapsed],PALE,12,2)
	panel(42,69,556,197,INK,LINE)
	text_at(57,78,"전투원",PALE)
	text_at(303,78,"총 피해량",PALE,12,2)
	text_at(378,78,"비중",PALE,12,2)
	text_at(450,78,"DPS",PALE,12,2)
	text_at(530,78,"카운터",PALE,12,2)
	text_at(584,78,"구조",PALE,12,2)
	for i in rows.size():
		var p=rows[i]
		var y=101+39*i
		var col=CLASS[p.role]
		var mine=raid.party[me].slot==p.slot
		if mine:
			box(43,y,554,38,Color(col,.1))
			box(43,y,3,38,col)
		portrait(p.role,Vector2(69,y+19))
		text_at(88,y+10,"P"+str(p.slot+1)+" "+Raid.ROLES[p.role]+(" · 나" if mine else ""),col,11)
		text_at(303,y+5,str(p.damage),MILK,12,2)
		bar(187,y+24,116,5,(p.damage)/total,col)
		text_at(378,y+10,"%.1f%%"%((p.damage)*100.0/total),MILK,12,2)
		text_at(450,y+10,"%.1f"%((p.damage)/elapsed),BLUE,12,2)
		text_at(530,y+10,p.blocks,GOLD,12,2)
		text_at(584,y+10,p.saves,GREEN,12,2)
	if raid.phase=="report":
		for p in rows:
			var x=91+p.slot*139
			var item=raid.run.awards[p.peer]
			sprite(art.spells[Raid.LOOT_ICONS[item]],Vector2(x-26,290),.5)
			text_at(x-5,282,"P%d  "%(p.slot+1)+Raid.LOOT_NAMES[item],GOLD,10)
		center(320,319,"Tab을 놓으면 전장으로 돌아갑니다",PALE,11)
		return
	var summary="이번 보스 전투 기록"
	if win:
		summary="원정 완료    ·    전체 전투 시간 %.1f초"%(raid.run.time+elapsed)
	center(320,267,summary,PALE,10)
	button(42,291,145,35,"타이틀","leave")
	if me==1:
		if not win:
			button(211,291,158,35,"야영지","regroup")
			button(379,291,219,35,Raid.SHORT[raid.stage]+" 재도전   ENTER","retry",true)
		else:
			button(348,291,250,35,"야영지   ENTER","regroup",true)
	else:
		center(520,300,"방장 선택 대기",BLUE)

func loot_scene():
	board()
	layer(ARENA_SCALE)
	for item in raid.run.loot:
		var at=Raid.point(item.cell)
		var selected=raid.selectable_loot(raid.party[me].cell)==item.id
		for d in Raid.Grid.DIR:
			var c=item.cell+d
			if raid.zones.has(c):
				var tile=Raid.point(c)
				draw_rect(Rect2(tile-Vector2(31,30),Vector2(62,60)),Color(GOLD,.86 if selected else .28),false,1.4)
		draw_circle(at,23,INK)
		draw_arc(at,23,0.,TAU,28,GOLD if selected else BLUE,2.)
		sprite(art.spells[Raid.LOOT_ICONS[item.id]],at+Vector2(0,-4.+sin(anim*7.)*3),PLAYER_SCALE)
		center(at.x,at.y-32,Raid.LOOT_NAMES[item.id],MILK,12)
		for p in raid.party.values():
			if raid.selectable_loot(p.cell)==item.id:
				spark(at+Vector2(-15+p.slot*10,16),CLASS[p.role],2)
	combatants()
	layer(UI_SCALE)
	panel(128,7,384,40,INK,GOLD.darkened(.38))
	center(320,9,"전리품 선택   %.1f초"%raid.timer,GOLD,15)
	center(320,30,"마감 시 옆 칸에서 투표  ·  경합 추첨 후 남은 보상 무작위 지급",PALE,10)
	var choice=raid.selectable_loot(raid.party[me].cell)
	panel(72,318,496,30,INK,LINE)
	var caption="방향키로 이동 · 상하좌우로 붙으면 투표" if choice<0 else Raid.LOOT_NAMES[choice]+"   ·   "+Raid.LOOT_DESCRIPTIONS[choice]
	center(320,323,caption,MILK,12)

func camp_scene():
	if Input.is_key_pressed(KEY_TAB):
		end_screen(true)
		return
	board()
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
					at=Raid.point(drop.cell).lerp(at,smoothstep(0.,1.,t))-Vector2(0,62*sin(t*PI))
			spark(at,GOLD,6)
			sprite(art.spells[Raid.LOOT_ICONS[item]],at,PLAYER_SCALE)
		if p.depart:
			votes+=1
	layer(UI_SCALE)
	panel(31,6,578,42,INK,LINE)
	var own=raid.party[me]
	var reward=raid.run.awards[me]
	sprite(art.spells[Raid.LOOT_ICONS[reward]],Vector2(57,27),.5)
	text_at(81,9,Raid.LOOT_NAMES[reward]+" 획득",GOLD,12)
	text_at(81,26,Raid.LOOT_DESCRIPTIONS[reward],MILK,10)
	text_at(592,10,"내 DPS   %.1f"%[own.damage/maxf(.01,raid.clock)],BLUE,12,2)
	text_at(592,26,"Tab 유지  ·  파티 전투 기록",PALE,10,2)
	var dest="원정 완료" if raid.run.leg+1>=Raid.BOSS_COUNT else "다음  ·  "+Raid.SHORT[(raid.stage+1)%Raid.BOSS_COUNT]
	text_at(32,324,dest,GOLD,13)
	for p in raid.party.values():
		var x=168+p.slot*45
		var color=GREEN if p.depart else LINE
		panel(x,320,41,26,INK,color)
		center(x+20,325,"P"+str(p.slot+1),color if p.depart else PALE,10)
		if p.depart:
			box(x+4,342,33,2,GREEN)
	text_at(411,325,"%d / %d"%[votes,raid.party.size()],MILK,12,2)
	button(428,318,181,30,"투표 취소    Z" if own.depart else "진행에 투표    Z","depart",not own.depart)

func travel_scene():
	var destination=(raid.run.first+raid.run.leg)%Raid.BOSS_COUNT
	var t=clampf(1.-raid.timer/Raid.TRAVEL_TIME,0.,1.)
	var stride=smoothstep(0.,1.,t)
	var scroll=round(640.*stride)
	backdrop(art.grounds[raid.stage],Vector2(-scroll,0))
	backdrop(art.grounds[destination],Vector2(640-scroll,0))
	box(0,0,640,360,Color("0e152b94"))
	var amber=BOSS_COLORS[destination].lightened(.38)
	var gate=Vector2(round(682.-scroll),195)
	draw_arc(gate,68.,-PI,0,40,Color(amber,.72),4.)
	draw_arc(gate,58.,-PI,0,36,Color(amber,.48),2.)
	for side in [-1,1]:
		box(gate.x+side*67-2,gate.y,4,72,Color(amber,.69))
		box(gate.x+side*58-1,gate.y,2,72,Color(amber,.48))
	for i in 16:
		var trail_x=fposmod(i*119.-720.*stride,640.)
		var trail_y=104.+float((i*37)%156)
		box(trail_x,trail_y,13+i%4*6,1,Color(amber,sin(PI*t)*.31))
	var players=raid.party.values()
	players.sort_custom(func(a,b):return a.slot<b.slot)
	for p in players:
		var hop=round(3.*sin(anim*18.+p.slot))
		var pos=Vector2(round(-40.+stride*635.-p.slot*31),208.+p.slot%2*24+hop)
		var pose=1+posmod(int(anim*12.+p.slot),3)
		sprite(art.flight[p.role*4+pose],pos,.5)
	box(0,0,640,54,Color(INK,.86))
	box(0,306,640,54,Color(INK,.86))
	center(320,27,"다음 상대   ·   "+Raid.NAMES[destination],MILK,16)
	bar(206,324,228,4,t,amber)
	var cover=smoothstep(.72,1.,t)
	box(0,0,640,360,Color(INK,cover))

func clear_scene():
	var t=Raid.CLEAR_TIME-raid.timer
	var at=raid.boss.pos
	layer(ARENA_SCALE)
	combatants()
	if t<.68:
		sprite(art.monsters[4*raid.stage+3],boss_display_point(at+Vector2(sin(90*t)*5,-12+t*18),raid.stage,BOSS_SCALE),BOSS_SCALE,false,Color(1+t*4,1+t*3,1+t*2),0.)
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
			sprite(art.spells[11],Vector2(320,110),1.)
			center(320,189,"전리품이 나타나는 중",MILK)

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
		elif raid.phase=="intro":
			board()
			entrance()
		elif raid.phase=="victory":
			victory_screen()
		else:
			end_screen(false)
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
