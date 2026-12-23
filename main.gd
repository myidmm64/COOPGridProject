extends "res://view.gd"

const PORT=16542
const SEND_INTERVAL=1.0/30.0
var net:ENetMultiplayerPeer
var input_by_id={}
var pending=0
var sync_left=0.0
var connection_timer=0.0
var ui_lock=false
var dirty=true
var released_for=0.0

func _ready():
    art.build()
    add_child(sound)
    multiplayer.peer_disconnected.connect(left)
    multiplayer.connected_to_server.connect(connected)
    multiplayer.server_disconnected.connect(disconnected)
    multiplayer.connection_failed.connect(disconnected)
    for ip in IP.get_local_addresses():
        if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
            local_ip=ip
            break
    queue_redraw()

func to_title():
    if net:
        multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
        net.close()
        net=null
    raid=Raid.new()
    input_by_id.clear()
    me=1
    screen="title"
    pending=0
    connecting=false
    confirm_leave=false
    message=""
    ui_lock=false
    dirty=true

func disconnected():
    to_title()
    message="방에 연결할 수 없거나 연결이 종료됐어요."

func host():
    net=ENetMultiplayerPeer.new()
    if net.create_server(PORT,3)!=OK:
        net=null
        message="방 생성 실패 · UDP 16542 사용 여부를 확인하세요."
        return
    multiplayer.multiplayer_peer=net
    raid.stage=chosen
    raid.add_player(1,selected)
    screen="run"
    message=""

func join():
    if not address.is_valid_ip_address():
        message="올바른 IP 주소를 입력하세요."
        return
    net=ENetMultiplayerPeer.new()
    if net.create_client(address,PORT)!=OK:
        net=null
        message="연결을 시작할 수 없어요."
        return
    multiplayer.multiplayer_peer=net
    connecting=true
    connection_timer=7.0
    message="연결 중…"

func connected():
    me=multiplayer.get_unique_id()
    register.rpc_id(1,selected)

func left(id):
    if me!=1:
        return
    raid.party.erase(id)
    input_by_id.erase(id)
    if raid.phase=="lobby":
        var i=0
        for p in raid.party.values():
            p.slot=i
            i+=1
    dirty=true

@rpc("any_peer","call_remote","reliable")
func register(role:int):
    if me!=1 or not net:
        return
    var id=multiplayer.get_remote_sender_id()
    if raid.phase!="lobby" or raid.party.size()>=4 or raid.party.has(id):
        net.disconnect_peer(id)
        return
    raid.add_player(id,clampi(role,0,3))
    dirty=true

@rpc("authority","call_remote","unreliable_ordered",1)
func receive_frame(data:PackedByteArray):
    if me==1:
        return
    var values=bytes_to_var(data.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE))
    if not values is Array or values.size()!=10 or not values[2].has(me):
        return
    var old=raid.phase
    raid.read_state(values)
    if old!=raid.phase:
        pending=0
    connecting=false
    screen="run"

@rpc("authority","call_remote","unreliable",2)
func receive_audio(events:Array):
    for key in events:
        impact(key)

@rpc("any_peer","call_remote","unreliable_ordered",3)
func move_remote(move:Vector2,aim:Vector2,attack:bool):
    var id=multiplayer.get_remote_sender_id()
    if me!=1 or not raid.party.has(id) or not move.is_finite() or not aim.is_finite():
        return
    var old=input_by_id.get(id,[Vector2.ZERO,Vector2.RIGHT,0])
    input_by_id[id]=[move.limit_length(),aim.normalized(),(old[2]&30)|int(attack)]

@rpc("any_peer","call_remote","reliable")
func action_remote(action:int,aim:Vector2,move:Vector2):
    var id=multiplayer.get_remote_sender_id()
    if me!=1 or not raid.party.has(id) or not aim.is_finite() or not move.is_finite():
        return
    if raid.phase=="vote":
        raid.vote(id,action-64)
    elif raid.phase=="battle" and action in [2,4,8,16]:
        var old=input_by_id.get(id,[Vector2.ZERO,Vector2.RIGHT,0])
        input_by_id[id]=[move.limit_length(),aim.normalized(),old[2]|action]

func begin_run(index):
    pilots.clear()
    if net:
        net.refuse_new_connections=true
    input_by_id.clear()
    pending=0
    screen="run"
    if raid.phase=="lobby":
        raid.add_bots(bot_count)
    vote_armed=false
    raid.start(index)
    sync_left=0
    message=""

func solo():
    raid.add_player(1,selected)
    begin_run(chosen)

func activate(action):
    if action.begins_with("vote") and not vote_armed:
        return
    sound.play("dodge")
    if action.begins_with("role"):
        selected=int(action.right(1))
    elif action.begins_with("vote"):
        var n=int(action.right(1))
        if me==1:
            raid.vote(me,n)
        else:
            action_remote.rpc_id(1,64+n,Vector2.ZERO,Vector2.ZERO)
    else:
        match action:
            "solo": solo()
            "prev": bot_count=posmod(bot_count-1,4)
            "next": bot_count=(bot_count+1)%4
            "host": host()
            "join":
                screen="address"
                address=""
                message=""
            "connect": join()
            "start": begin_run(chosen)
            "retry": begin_run(raid.stage)
            "again": begin_run(raid.stage)
            "boss_prev": chosen=posmod(chosen-1,4)
            "boss_next": chosen=(chosen+1)%4
            "advance": begin_run((raid.stage+1)%4)
            "leave": to_title()
            "resume": confirm_leave=false
            "mute": sound.enabled=not sound.enabled
            "help": help=not help

func controls():
    var movement=Vector2(
        int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
        int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()
    var aim=raid.party[me].pos.direction_to(get_local_mouse_position()*.75)
    if aim==Vector2.ZERO:
        aim=Vector2.RIGHT
    return [movement,aim,int(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))|pending]

func _input(e):
    if e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
        ui_lock=false
    if not e.is_pressed() or e.is_echo():
        return
    if e is InputEventKey:
        if e.keycode==KEY_ESCAPE:
            if help:
                help=false
            elif screen=="address" or raid.phase=="lobby":
                to_title()
            else:
                confirm_leave=not confirm_leave
            return
        if screen=="address" and not connecting:
            if e.keycode==KEY_BACKSPACE:
                address=address.left(-1)
            elif e.keycode==KEY_ENTER:
                join()
            elif e.ctrl_pressed and e.keycode==KEY_V:
                address=DisplayServer.clipboard_get().strip_edges().left(45)
            elif e.unicode in range(48,58) or e.unicode==46:
                address=(address+String.chr(e.unicode)).left(45)
            return
        if e.keycode==KEY_F1:
            help=not help
            return
        if e.keycode==KEY_M:
            sound.enabled=not sound.enabled
            return
        if screen=="title" and not help:
            if e.keycode in range(KEY_1,KEY_5):
                selected=e.keycode-KEY_1
            if e.keycode==KEY_ENTER:
                solo()
            return
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        if raid.phase=="vote" and not vote_armed:
            released_for=0.0
        for item in buttons:
            if item[0].has_point(e.position/2.0):
                ui_lock=true
                activate(item[1])
                return
    if screen!="run" or help or confirm_leave or raid.phase!="battle":
        return
    var bit=0
    if e is InputEventKey:
        bit={KEY_SPACE:4,KEY_E:8,KEY_R:16}.get(e.physical_keycode,0)
    elif e is InputEventMouseButton:
        if e.button_index==MOUSE_BUTTON_RIGHT:
            bit=2
        elif e.button_index==MOUSE_BUTTON_LEFT:
            pending|=1
    if bit>0:
        if me==1:
            pending|=bit
        else:
            var cmd=controls()
            action_remote.rpc_id(1,bit,cmd[1],cmd[0])

func impact(key):
    sound.play(key)
    if key in ["counter","ult","hurt","hit","clear"]:
        shake=maxf(shake,1.15 if key=="hit" else 3.7)
        if me==1 and key in ["counter","ult","hit"]:
            if key!="hit" or raid.party.size()==1:
                freeze=maxf(freeze,.012 if key=="hit" else .068)

func _physics_process(dt):
    if raid.phase!="vote":
        vote_armed=false
        released_for=0
    elif not vote_armed:
        released_for=0.0 if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else released_for+dt
        vote_armed=raid.timer<=22-Raid.VOTE_LOCK and released_for>=.32
    sound.select_score(chosen if screen=="title" else raid.stage)
    anim+=dt
    if freeze<=0 and (net or not (confirm_leave or help)):
        advance_flight(dt)
    shake=maxf(0,shake-15*dt)
    queue_redraw()
    if connecting:
        connection_timer-=dt
        if connection_timer<=0:
            disconnected()
    if screen!="run":
        return
    sync_left-=dt
    var command=[Vector2.ZERO,Vector2.RIGHT,0]
    if raid.phase=="battle" and not (confirm_leave or help or ui_lock):
        command=controls()
    if me!=1:
        if sync_left<=0 and raid.phase=="battle":
            move_remote.rpc_id(1,command[0],command[1],bool(command[2]&1))
            pending=0
            sync_left=SEND_INTERVAL
        return
    if not net and (confirm_leave or help):
        return
    if freeze>0:
        freeze-=dt
    else:
        input_by_id[me]=command
        pending=0
        var previous=raid.phase
        raid.step(dt,input_by_id)
        for cmd in input_by_id.values():
            cmd[2]&=1
        if previous!=raid.phase:
            dirty=true
            input_by_id.clear()
        for key in raid.events:
            impact(key)
        if net and not raid.events.is_empty():
            receive_audio.rpc(raid.events)
        raid.events.clear()
    if net and (dirty or sync_left<=0):
        sync_left=SEND_INTERVAL
        dirty=false
        receive_frame.rpc(var_to_bytes(raid.state()).compress(FileAccess.COMPRESSION_DEFLATE))
