extends RefCounted

signal ready_to_connect(peer: MultiplayerPeer, hosting: bool)
signal failed(message: String)
signal invited(lobby_id: int)

const APP_ID=480
const GAME_TAG="star-grove-raid"
const PROTOCOL="rush-steam-11"
const VIRTUAL_PORT=21452
const SUCCESS=1

var api: Object
var available=false
var lobby_id=0
var joining_id=0
var creating=false
var abandoned_creation=false
var initialized=false
var hosting_room=false

func setup():
    if api != null or DisplayServer.get_name()=="headless":
        return
    api=Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
    if api==null or not ClassDB.class_exists("SteamMultiplayerPeer"):
        return
    api.lobby_created.connect(_created)
    api.lobby_joined.connect(_joined)
    api.join_requested.connect(_invite_received)

func initialize(report=true) -> bool:
    if api==null:
        if report:
            failed.emit("GodotSteam이 로드되지 않았습니다. Windows 64비트 Godot에서 실행하세요.")
        return false
    if available:
        return true
    var status: Dictionary=api.steamInitEx(APP_ID,false)
    if int(status.get("status",-1))!=0:
        if report:
            failed.emit("Steam 클라이언트를 열고 로그인한 뒤 다시 시도하세요.")
        return false
    initialized=true
    available=true
    api.initRelayNetworkAccess()
    return true

func poll():
    if available:
        api.run_callbacks()

func host() -> bool:
    if not initialize():
        return false
    if abandoned_creation:
        failed.emit("이전 방 생성이 마무리되는 중입니다. 잠시 후 다시 시도하세요.")
        return false
    creating=true
    api.createLobby(1,4) # Steam friends-only lobby
    return true

func join(id: int) -> bool:
    if id<=0 or not initialize():
        return false
    if abandoned_creation:
        failed.emit("이전 방 생성이 마무리되는 중입니다. 잠시 후 다시 시도하세요.")
        return false
    joining_id=id
    api.joinLobby(id)
    return true

func leave():
    if creating:
        abandoned_creation=true
    creating=false
    joining_id=0
    if lobby_id!=0:
        if hosting_room:
            lock_room()
        api.leaveLobby(lobby_id)
        lobby_id=0
        hosting_room=false

func stop():
    leave()
    if is_instance_valid(api) and api.has_signal("join_requested"):
        api.lobby_created.disconnect(_created)
        api.lobby_joined.disconnect(_joined)
        api.join_requested.disconnect(_invite_received)
    if initialized:
        api.steamShutdown()
        initialized=false
        available=false

func lock_room(locked=true):
    if lobby_id!=0:
        api.setLobbyJoinable(lobby_id,not locked)

func show_invite() -> bool:
    if lobby_id==0 or not api.isOverlayEnabled():
        return false
    api.activateGameOverlayInviteDialog(lobby_id)
    return true

func display_name(steam_id: int=0) -> String:
    if not available:
        return ""
    if steam_id==0:
        return api.getPersonaName()
    var name: String=api.getFriendPersonaName(steam_id)
    return "" if name=="[unknown]" else name

func member(steam_id: int) -> bool:
    if lobby_id==0 or steam_id<=0:
        return false
    for i in api.getNumLobbyMembers(lobby_id):
        if api.getLobbyMemberByIndex(lobby_id,i)==steam_id:
            return true
    return false

func _invite_received(id: int, _friend: int):
    invited.emit(id)

func _created(result: int, id: int):
    if not creating:
        abandoned_creation=false
        if result==SUCCESS:
            api.leaveLobby(id)
        return
    creating=false
    if result!=SUCCESS:
        failed.emit("Steam 방 생성 실패 · 오류 "+str(result))
        return
    lobby_id=id
    hosting_room=true
    var peer: MultiplayerPeer=ClassDB.instantiate("SteamMultiplayerPeer")
    peer.set_server_relay(false)
    if peer.create_host(VIRTUAL_PORT)!=OK:
        leave()
        failed.emit("Steam 멀티플레이 서버를 열지 못했습니다.")
        return
    if not api.setLobbyData(id,"game",GAME_TAG) or not api.setLobbyData(id,"protocol",PROTOCOL):
        peer.close()
        leave()
        failed.emit("Steam 로비 정보를 설정하지 못했습니다.")
        return
    ready_to_connect.emit(peer,true)

func _joined(id: int, _permissions: int, _locked: bool, response: int):
    if creating or abandoned_creation:
        return
    if id!=joining_id:
        if response==SUCCESS and id!=lobby_id:
            api.leaveLobby(id)
        return
    joining_id=0
    if response!=SUCCESS:
        failed.emit("Steam 방에 참가할 수 없습니다 · 오류 "+str(response))
        return
    lobby_id=id
    if api.getLobbyData(id,"game")!=GAME_TAG or api.getLobbyData(id,"protocol")!=PROTOCOL:
        leave()
        failed.emit("같은 버전의 별숲 원정대 방인지 확인하세요.")
        return
    var owner: int=api.getLobbyOwner(id)
    var peer: MultiplayerPeer=ClassDB.instantiate("SteamMultiplayerPeer")
    peer.set_server_relay(false)
    if owner<=0 or owner==api.getSteamID() or peer.create_client(owner,VIRTUAL_PORT)!=OK:
        leave()
        failed.emit("Steam 방장과 연결을 시작하지 못했습니다.")
        return
    ready_to_connect.emit(peer,false)
