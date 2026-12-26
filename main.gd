extends "res://view.gd"

const DeveloperTools=preload("res://developer_tools.gd")
var developer_tools=DeveloperTools.new()

const SEND_INTERVAL=1.0/30.0
var net:MultiplayerPeer
var input_by_id={}
var pending=0
var sync_left=0.0
const PART_SIZE=1024
var frame_id=0
var received_id=-1
var fragments={}
var connection_timer=0.0
var ui_lock=false
var dirty=true
var tapped=[]
var last_dir=Vector2i.ZERO
var priority=Vector2i.ZERO
const KEYS={KEY_UP:Vector2i.UP,KEY_LEFT:Vector2i.LEFT,KEY_DOWN:Vector2i.DOWN,KEY_RIGHT:Vector2i.RIGHT}

func _ready():
    art.build()
    steam_room.setup()
    steam_room.failed.connect(steam_failure)
    steam_room.ready_to_connect.connect(steam_connected)
    steam_room.invited.connect(steam_invite_received)
    steam_room.initialize(false)
    var arguments=OS.get_cmdline_args()+OS.get_cmdline_user_args()
    var invite_index=arguments.find("+connect_lobby")
    if invite_index>=0 and invite_index+1<arguments.size() and arguments[invite_index+1].is_valid_int():
        steam_invite_received(arguments[invite_index+1].to_int(),0)
    add_child(sound)
    developer_tools.setup(self)
    add_child(developer_tools)
    multiplayer.peer_disconnected.connect(left)
    multiplayer.connected_to_server.connect(connected)
    multiplayer.server_disconnected.connect(disconnected)
    multiplayer.connection_failed.connect(disconnected)
    queue_redraw()

func to_title():
    if net:
        multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
        net.close()
        net=null
    steam_room.leave()
    raid=Raid.new()
    developer_tools.apply_movement()
    input_by_id.clear()
    me=1
    screen="title"
    lobby_menu=false
    title_index=0
    last_dir=Vector2i.ZERO
    help=false
    tapped=[]
    pending=0
    connecting=false
    confirm_leave=false
    bot_setup_open=false
    message=""
    ui_lock=false
    dirty=true

func disconnected():
    if screen=="steam" and connecting:
        steam_failure("Steam 방에 연결할 수 없거나 방이 닫혔습니다.")
        return
    to_title()
    message="방에 연결할 수 없거나 연결이 종료됐어요."

func _exit_tree():
    if developer_tools.config.get_sections().size()>0:
        developer_tools.save_overrides()
    if net:
        multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
        net.close()
        net=null
    steam_room.stop()

func steam_failure(reason):
    if net and connecting:
        multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
        net.close()
        net=null
        me=1
    steam_room.leave()
    connecting=false
    screen="steam"
    message=reason

func steam_invite_received(id, _friend):
    if id<=0 or net or connecting or screen=="run":
        return
    steam_address=str(id)
    screen="steam"
    message="Steam 초대를 받았습니다. 참가 버튼을 누르세요."

func steam_connected(peer: MultiplayerPeer, hosting: bool):
    received_id=-1
    fragments.clear()
    net=peer
    if hosting:
        raid.stage=chosen
        raid.run.first=chosen
        raid.run.difficulty=difficulty
        raid.add_player(1,selected,steam_room.display_name())
        sync_setup()
        screen="run"
        connecting=false
        message=""
    else:
        connection_timer=25.0
        message="Steam 방장과 연결 중…"
    multiplayer.multiplayer_peer=net

func start_steam(hosting: bool):
    if connecting:
        return
    if not hosting and (not steam_address.is_valid_int() or steam_address.to_int()<=0):
        message="복사한 Steam 로비 ID를 입력하세요."
        return
    connecting=steam_room.host() if hosting else steam_room.join(steam_address.to_int())
    if connecting:
        connection_timer=25.0
        message="Steam 로비에 연결 중…"

func connected():
    me=multiplayer.get_unique_id()
    register.rpc_id(1,selected)

func left(id):
    if me!=1:
        return
    raid.party.erase(id)
    input_by_id.erase(id)
    if raid.phase=="lobby":
        sync_setup()
        var i=0
        for p in raid.party.values():
            p.slot=i
            raid.reset_garden(p)
            i+=1
    dirty=true

@rpc("any_peer","call_remote","reliable")
func register(role:int):
    if me!=1 or not net:
        return
    var id=multiplayer.get_remote_sender_id()
    var steam_id=int(net.get_steam_id_for_peer_id(id))
    var valid_member=steam_room.member(steam_id)
    if raid.phase!="lobby" or raid.party.size()>=4 or raid.party.has(id) or not valid_member:
        net.disconnect_peer(id)
        return
    raid.add_player(id,clampi(role,0,3),steam_room.display_name(steam_id))
    sync_setup()
    dirty=true

# Keep gameplay snapshots below the transport packet limit. Lost parts
# expire without blocking newer frames or reliable votes and sound cues.
func send_frame():
    var data=var_to_bytes(raid.state()).compress(FileAccess.COMPRESSION_DEFLATE)
    frame_id+=1
    var count=ceili(float(data.size())/PART_SIZE)
    for i in count:
        frame_part.rpc(frame_id,i,count,data.slice(i*PART_SIZE,(i+1)*PART_SIZE))

@rpc("authority","call_remote","unreliable",1)
func frame_part(serial:int,index:int,count:int,data:PackedByteArray):
    if me==1 or serial<=received_id or count<1 or count>256 or index<0 or index>=count or data.size()>PART_SIZE:
        return
    if not fragments.has(serial):
        for previous in fragments.keys():
            if previous<serial-2:
                fragments.erase(previous)
            elif previous>serial+2:
                return
        fragments[serial]={}
    var pieces=fragments[serial]
    pieces[index]=data
    if pieces.size()!=count:
        return
    var packet=PackedByteArray()
    for i in count:
        if not pieces.has(i):
            return
        packet.append_array(pieces[i])
    received_id=serial
    for previous in fragments.keys():
        if previous<=serial:
            fragments.erase(previous)
    receive_frame(packet)

func receive_frame(data:PackedByteArray):
    if me==1:
        return
    var values=bytes_to_var(data.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE))
    if not values is Array or values.size()!=10 or not values[2].has(me):
        return
    var old=raid.phase
    raid.read_state(values)
    if raid.phase=="lobby" and (connecting or old!="lobby"):
        selected=raid.party[me].role
    if old!=raid.phase:
        lobby_menu=false
        confirm_leave=false
        help=false
        buttons.clear()
        pending=0
        last_dir=Vector2i.ZERO
        tapped=[]
        pilots.clear()
    connecting=false
    screen="run"

@rpc("authority","call_remote","reliable",2)
func receive_audio(events:Array):
    for key in events:
        impact(key)

# Keep party cues on a separate channel from rapid combat sound batches.
@rpc("authority","call_remote","reliable",0)
func team_cue(kind:String,_value:int):
    if kind=="roll":
        sound.play("roll")
    elif kind=="counter":
        impact("parry")

func dispatch_audio():
    if "roll" in raid.events:
        raid.events.erase("roll")
        raid.announcements.append(["roll",0])
    if not raid.events.is_empty():
        receive_audio(raid.events)
        if net:
            receive_audio.rpc(raid.events)
    for id in raid.personal:
        if id==me:
            receive_audio(raid.personal[id])
        elif net and id in multiplayer.get_peers():
            receive_audio.rpc_id(id,raid.personal[id])
    for cue in raid.announcements:
        team_cue(cue[0],cue[1])
        if net:
            team_cue.rpc(cue[0],cue[1])
    raid.clear_audio()

@rpc("any_peer","call_remote","reliable")
func command_remote(round_id:int,move:Vector2i,bits:int,presses:Array):
    var id=multiplayer.get_remote_sender_id()
    if me!=1 or not raid.party.has(id) or raid.phase not in ["lobby","battle","loot","report"] or raid.run.round!=round_id:
        return
    if move!=Vector2i.ZERO and move not in Raid.Grid.DIR:
        return
    var previous=input_by_id.get(id,[Vector2i.ZERO,0,[]])
    var buffered:Array=previous[2]
    for dir in presses.slice(0,Raid.MAX_INPUT_BUFFER):
        if dir is Vector2i and dir in Raid.Grid.DIR:
            if buffered.size()>=Raid.MAX_INPUT_BUFFER:
                buffered.pop_back()
            buffered.append(dir)
    input_by_id[id]=[move,previous[1]|(bits&14),buffered]

@rpc("any_peer","call_remote","reliable")
func lobby_remote(role:int,ready:bool):
    if me==1:
        raid.configure(multiplayer.get_remote_sender_id(),role,ready)
        preview_bots()
        dirty=true

func lobby_input(role,ready):
    if raid.phase!="lobby" or not raid.party.has(me):
        return
    selected=posmod(role,4)
    if me==1:
        raid.configure(1,selected,ready)
        preview_bots()
        dirty=true
    else:
        lobby_remote.rpc_id(1,selected,ready)

func begin_run(index):
    if me!=1 or raid.phase!="lobby" or not raid.prepared():
        return
    pilots.clear()
    lobby_menu=false
    if net:
        net.refuse_new_connections=true
        steam_room.lock_room()
    input_by_id.clear()
    pending=0
    screen="run"
    buttons.clear()
    bot_setup_open=false
    if raid.phase=="lobby":
        raid.add_bots(bot_count,bot_roles,bot_levels)
    tapped=[]
    raid.start(index,difficulty)
    dirty=true
    sync_left=0
    message=""

func solo():
    raid.add_player(1,selected,steam_room.display_name())
    screen="run"
    buttons.clear()
    message=""
    sync_setup()

func sync_setup():
    if me!=1 or raid.phase!="lobby":
        return
    raid.stage=chosen
    raid.run.first=chosen
    raid.run.difficulty=difficulty
    preview_bots()
    for p in raid.party.values():
        p.ready=false
    dirty=true

func preview_bots():
    if raid.phase!="lobby":
        return
    var preview=Raid.new()
    preview.party=raid.party.duplicate()
    preview.add_bots(bot_count,bot_roles,bot_levels)
    raid.run.roster=[]
    for p in preview.party.values():
        if p.peer<0:
            raid.run.roster.append([p.role,p.bot_level])

@rpc("any_peer","call_remote","reliable")
func vote_remote(round_id:int,consent:bool):
    if me==1:
        raid.vote(multiplayer.get_remote_sender_id(),round_id,consent)
        dirty=true

func activate(action):

    sound.play("select")
    if action.begins_with("bot_role_") or action.begins_with("bot_level_"):
        var index=int(action.right(1))
        if bot_setup_open and index<mini(bot_count,bot_capacity()):
            if action.begins_with("bot_role_"):
                bot_roles[index]=(bot_roles[index]+2)%(Raid.ROLES.size()+1)-1
            else:
                bot_levels[index]=(bot_levels[index]+1)%BOT_LEVELS.size()
        return
    if action.begins_with("role"):
        lobby_input(int(action.right(1)),false)
    else:
        match action:
            "difficulty": difficulty=(difficulty+1)%3
            "class_prev": lobby_input(selected-1,false)
            "class_next": lobby_input(selected+1,false)
            "ready": lobby_input(selected,not raid.party[me].ready)
            "solo": solo()
            "bot_setup": bot_setup_open=true
            "bot_done": bot_setup_open=false
            "bot_add": bot_count=mini(bot_count+1,bot_capacity())
            "bot_remove": bot_count=maxi(0,mini(bot_count,bot_capacity())-1)
            "steam_menu":
                screen="steam"
                message=""
                steam_room.initialize()
            "steam_host": start_steam(true)
            "steam_join": start_steam(false)
            "steam_invite":
                if not steam_room.show_invite():
                    DisplayServer.clipboard_set(str(steam_room.lobby_id))
                    message="오버레이를 열 수 없어 로비 ID를 복사했습니다."
            "steam_copy":
                DisplayServer.clipboard_set(str(steam_room.lobby_id))
                message="Steam 로비 ID를 복사했습니다."
            "depart":
                if raid.phase=="report" and raid.timer<=.55:
                    var consent=not raid.party[me].depart
                    if me==1:
                        raid.vote(me,raid.run.round,consent)
                        dirty=true
                    else:
                        vote_remote.rpc_id(1,raid.run.round,consent)
            "retry":
                if me==1 and raid.phase=="defeat":
                    raid.retry()
                    dirty=true
                    pilots.clear()
            "regroup":
                if me==1 and raid.phase in ["victory","defeat"]:
                    raid.regroup()
                    input_by_id.clear()
                    sync_setup()
                    if net:
                        net.refuse_new_connections=false
                        steam_room.lock_room(false)
                    message=""
                    dirty=true
                    buttons.clear()
            "boss_prev": chosen=posmod(chosen-1,Raid.BOSS_COUNT)
            "boss_next": chosen=(chosen+1)%Raid.BOSS_COUNT
            "leave": to_title()
            "resume": confirm_leave=false
            "mute": sound.enabled=not sound.enabled
            "help": help=not help

    if action in ["difficulty","boss_prev","boss_next","bot_done","bot_setup"]:
        sync_setup()

func controls():
    var held=Vector2i.ZERO
    for key in KEYS:
        if Input.is_physical_key_pressed(key):
            held=KEYS[key]
            if held==priority:
                break
    return [held,pending,tapped]

func navigate_menu(e):
    var key=e.keycode
    if raid.phase=="lobby" and screen=="run" and not lobby_menu and not help and not bot_setup_open and key==KEY_TAB:
        lobby_menu=true
        tapped.clear()
        menu_page="settings"
        menu_action=buttons.back()[1] if e.shift_pressed and not buttons.is_empty() else ""
        return true
    var page=keyboard_page()
    if page=="":
        return false
    if page=="steam":
        if key==KEY_BACKSPACE:
            steam_address=steam_address.left(-1)
            menu_action="steam_join"
            return true
        if e.ctrl_pressed and key==KEY_V:
            steam_address=DisplayServer.clipboard_get().strip_edges().left(19)
            menu_action="steam_join"
            return true
        if e.unicode in range(48,58):
            steam_address=(steam_address+String.chr(e.unicode)).left(19)
            menu_action="steam_join"
            return true
    if page!=menu_page or buttons.is_empty():
        return true
    var actions=buttons.map(func(item):return item[1])
    var index=actions.find(menu_action)
    if index<0:
        return true
    if key in [KEY_ENTER,KEY_KP_ENTER,KEY_Z,KEY_SPACE]:
        var action=menu_action
        if page=="settings" and (action=="ready" or action.begins_with("role")):
            lobby_menu=false
        activate(action)
        if keyboard_page()!=page:
            buttons.clear()
        return true
    if key==KEY_TAB or key in KEYS:
        var step=-1 if key in [KEY_UP,KEY_LEFT] or (key==KEY_TAB and e.shift_pressed) else 1
        var next=posmod(index+step,buttons.size())
        if key in KEYS:
            var origin=buttons[index][0].get_center()
            var dir=Vector2(KEYS[key])
            var best=INF
            for i in buttons.size():
                var delta=buttons[i][0].get_center()-origin
                var forward=delta.dot(dir)
                var side=absf(delta.cross(dir))
                if forward>0 and forward+side*2<best:
                    best=forward+side*2
                    next=i
        menu_action=actions[next]
        sound.play("select")
    return true

func _input(e):
    if e is InputEventKey and e.pressed and not e.echo:
        if e.keycode==KEY_F10 or (e.keycode==KEY_ESCAPE and developer_tools.open()):
            pending=0
            tapped.clear()
            ui_lock=false
            developer_tools.toggle()
            get_viewport().set_input_as_handled()
            return
    if e is InputEventMouseMotion and screen=="title" and not help:
        for item in buttons:
            if item[0].has_point(e.position/2.) and item[1] in TITLE_ACTIONS:
                title_index=TITLE_ACTIONS.find(item[1])
    if developer_tools.open():
        if e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed and e.keycode==KEY_TAB:
            developer_tools.switch_tab()
            get_viewport().set_input_as_handled()
        return
    if e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
        ui_lock=false
    if not e.is_pressed() or e.is_echo():
        return
    if e is InputEventKey:
        if e.keycode==KEY_ESCAPE:
            if bot_setup_open:
                bot_setup_open=false
                sync_setup()
            elif help:
                help=false
            elif lobby_menu:
                lobby_menu=false
            elif screen=="steam" or raid.phase=="lobby":
                to_title()
            else:
                confirm_leave=not confirm_leave
            return
        if e.keycode==KEY_F1 and not bot_setup_open and not confirm_leave:
            help=not help
            return
        if e.keycode==KEY_M:
            sound.enabled=not sound.enabled
            return
        if navigate_menu(e):
            return
        if screen=="title" and not help:
            if e.keycode in [KEY_UP,KEY_DOWN,KEY_TAB]:
                title_index=posmod(title_index+(-1 if e.keycode==KEY_UP or e.shift_pressed else 1),3)
                sound.play("select")
            elif e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_Z]:
                activate(TITLE_ACTIONS[title_index])
            return
        if screen=="run" and raid.phase=="report" and not help and not confirm_leave:
            if e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_Z]:
                activate("depart")
                return
        if screen=="run" and raid.phase not in ["battle","loot","report"] and not help and not confirm_leave:
            if raid.phase=="lobby":
                if e.physical_keycode in KEYS:
                    push_direction(e.physical_keycode)
                elif e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_Z]:
                    var player=raid.party[me]
                    var near=Raid.shrine(player.cell)
                    if player.ready or player.cell.y==2 or e.keycode==KEY_ENTER:
                        activate("ready")
                    elif near>=0:
                        activate("role"+str(near))
                elif e.keycode in range(KEY_1,KEY_5):
                    activate("role"+str(e.keycode-KEY_1))
            elif e.keycode==KEY_ENTER and me==1 and raid.phase in ["defeat","victory"]:
                activate("retry" if raid.phase=="defeat" else "regroup")
            return
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:

        for item in buttons:
            if item[0].has_point(e.position/2.0):
                ui_lock=true
                if item[1]=="ready" or item[1].begins_with("role"):
                    lobby_menu=false
                activate(item[1])
                return
    if screen!="run" or help or confirm_leave:
        return
    if raid.phase not in ["battle","loot","report"]:
        return
    if e is InputEventKey:
        if e.physical_keycode in KEYS:
            push_direction(e.physical_keycode)
        elif e.physical_keycode==KEY_Z:
            pending|=4 if raid.phase=="loot" else 8
        elif e.physical_keycode==KEY_X:
            pending|=2

func push_direction(key):
    priority=KEYS[key]
    if tapped.size()>=Raid.MAX_INPUT_BUFFER:
        tapped.pop_back()
    tapped.append(priority)

func impact(key):
    sound.play(key)
    if key=="parry":
        shake=8.
    elif key=="hit":
        shake=maxf(shake,2.5)

func _process(_dt):
    steam_room.poll()

func _physics_process(dt):
    sound.select_score(raid.stage%2 if screen=="run" and raid.phase in ["battle","clear","loot","report","travel"] else 2)
    anim+=dt
    shake=maxf(0,shake-32*dt)
    queue_redraw()
    if connecting:
        connection_timer-=dt
        if connection_timer<=0:
            disconnected()
    if screen!="run":
        pilots.clear()
        return
    sync_left-=dt
    var command=[Vector2i.ZERO,0,[]]
    if raid.phase in ["lobby","battle","loot","report"] and not (confirm_leave or help or ui_lock or bot_setup_open or lobby_menu or developer_tools.open()):
        command=controls()
    if me!=1:
        advance_flight(dt)
        if raid.phase in ["lobby","battle","loot","report"] and (command[0]!=last_dir or command[1] or not command[2].is_empty()):
            command_remote.rpc_id(1,raid.run.round,command[0],command[1],command[2])
            last_dir=command[0]
        pending=0
        tapped=[]
        return
    if not net and (confirm_leave or help or developer_tools.open()):
        return
    if raid.phase=="lobby" and raid.prepared() and not bot_setup_open:
        begin_run(chosen)
        command=[Vector2i.ZERO,0,[]]
    if freeze>0:
        freeze-=dt
    else:
        input_by_id[me]=command
        pending=0
        tapped=[]
        var previous=raid.phase
        raid.step(dt,input_by_id)
        advance_flight(dt)
        for cmd in input_by_id.values():
            cmd[1]=0
            cmd[2]=[]
        if previous!=raid.phase:
            buttons.clear()
            if raid.phase=="battle":
                pilots.clear()
            dirty=true
            input_by_id.clear()
        dispatch_audio()
    if net and (dirty or sync_left<=0):
        sync_left=SEND_INTERVAL
        dirty=false
        send_frame()
