extends Node

const TRACKS=["forge","moon","home"]
const MUSIC_GAIN=[-12.,-12.,-10.]
const GAIN={"parry":-4,"strike":-15,"heavy":-14,"dice":-8,
    "blade":-24,"orb":-24,"bell":-13,"counter":-10,"hurt":-17,"alarm":-6,
    "ult":-12,"volley":-9,"nova":-13,"chorus":-16,"clear":-20,"select":-17}
# Alternate takes on a shared event clock. Do not use the raid RNG here.
const TAKES={"orb":["blade","orb","blade"],"hit":["strike","heavy","strike"],"roll":["dice"]}
var counts={"orb":0,"hit":0,"roll":0}
var duck=0.
var parry_until=0
var alarm_until=0
var routine_duck=0.
var sounds={}
var last_play={}
var track=-1
var scores=[]
var decks=[]
var active=0
var mix=1.
var volumes={}
var alarm_choice=1
var hurt_choice=0
var original_hurt:AudioStream
var chorus_choice=0
var original_chorus:AudioStream
var preview_player:AudioStreamPlayer
var preview_key=""
var preview_time=0.
var enabled=true:
    set(value):
        enabled=value
        if not enabled:
            duck=0.
            routine_duck=0.
            parry_until=0
            alarm_until=0
            last_play.clear()
            for child in get_children():
                if child is AudioStreamPlayer:
                    child.stop()
                    if child not in decks and child!=preview_player:
                        child.queue_free()
        elif track>=0 and not decks.is_empty():
            mix=1.
            decks[active].volume_db=music_volume(track)
            decks[active].play()

func select_score(index):
    if track==index or scores.is_empty():
        return
    track=index
    active=1-active
    var player=decks[active]
    player.stop()
    player.stream=scores[index]
    player.set_meta("track_index",index)
    player.volume_db=-65.
    mix=0.
    if enabled:
        player.play()

func _ready():
    var bank=preload("res://audio/combat.res")
    for key in GAIN:
        sounds[key]=bank.get_meta(key)
    original_hurt=sounds["hurt"]
    original_chorus=sounds["chorus"]
    for name_key in TRACKS:
        var theme=load("res://audio/%s.wav"%name_key)
        theme.loop_mode=AudioStreamWAV.LOOP_FORWARD
        theme.loop_end=roundi(theme.get_length()*theme.mix_rate)
        scores.append(theme)
    for i in 2:
        var player=AudioStreamPlayer.new()
        add_child(player)
        decks.append(player)
    preview_player=AudioStreamPlayer.new()
    add_child(preview_player)
    select_score(2)

func gain_delta(key,group):
    var ratio=(volumes.get("master",100)/100.)*(volumes.get(group,100)/100.)*(volumes.get(key,100)/100.)
    return linear_to_db(maxf(.00001,ratio))

func music_volume(index):
    return MUSIC_GAIN[index]+gain_delta(TRACKS[index],"bgm")

func fx_volume(key):
    return GAIN[key]+gain_delta(key,"sfx")

func set_volume_override(key,percent):
    volumes[key]=percent
    if not is_node_ready():
        return
    for stream in get_children():
        if stream.has_meta("take"):
            refresh_effect(stream)
    refresh_preview()
    _process(0.)

func set_alarm_choice(index):
    alarm_choice=clampi(index,0,8)
    var clip=load("res://audio/alarms/%d.wav"%alarm_choice) if alarm_choice>0 else null
    change_sample("alarm",clip)

func set_hurt_choice(index):
    hurt_choice=clampi(index,0,3)
    var clip=load("res://audio/hurt/%d.wav"%hurt_choice) if hurt_choice>0 else original_hurt
    change_sample("hurt",clip)

func set_chorus_choice(index):
    chorus_choice=clampi(index,0,3)
    var clip=load("res://audio/chorus/%d.wav"%chorus_choice) if chorus_choice>0 else original_chorus
    change_sample("chorus",clip)

func change_sample(key,clip):
    sounds[key]=clip
    for stream in get_children():
        if stream.get_meta("take","")==key:
            stream.stop()
            stream.queue_free()
    if preview_key==key:
        stop_preview()

func refresh_effect(stream):
    var take=stream.get_meta("take")
    var gain=fx_volume(take)
    stream.volume_db=gain-routine_duck if stream.is_in_group("routine") else gain

func refresh_preview():
    if not is_instance_valid(preview_player) or preview_key=="":
        return
    var index=TRACKS.find(preview_key)
    preview_player.volume_db=music_volume(index) if index>=0 else fx_volume(preview_key)

func preview(key):
    stop_preview()
    if not enabled:
        return
    var index=TRACKS.find(key)
    var clip=scores[index] if index>=0 else sounds.get(key)
    if clip==null:
        return
    preview_key=key
    preview_time=3.0 if index>=0 else clip.get_length()+.08
    preview_player.stream=clip
    refresh_preview()
    preview_player.play()

func stop_preview():
    preview_key=""
    preview_time=0.
    if is_instance_valid(preview_player):
        preview_player.stop()

func _process(dt):
    if not enabled or track<0:
        return
    if preview_time>0.:
        preview_time-=dt
        if preview_time<=0.:
            stop_preview()
    var now=Time.get_ticks_msec()
    var target=0.
    if now<parry_until:
        target=6.
    elif now<alarm_until:
        target=3.
    var desired_routine=target*1.5
    var previous_routine=routine_duck
    routine_duck=move_toward(routine_duck,desired_routine,dt*(170. if desired_routine>routine_duck else 38.))
    if previous_routine!=routine_duck:
        for stream in get_children():
            if stream.is_in_group("routine"):
                refresh_effect(stream)
    if preview_player.playing:
        target=maxf(target,28. if preview_key in TRACKS else 5.)
    duck=move_toward(duck,target,dt*(95. if duck<target else 21.))
    if mix>=1.:
        decks[active].volume_db=music_volume(track)-duck
        return
    mix=minf(1.,mix+dt/.8)
    decks[active].volume_db=music_volume(track)-duck+linear_to_db(maxf(.001,sin(mix*PI*.5)))
    var previous_track:int=decks[1-active].get_meta("track_index",track)
    var previous_gain=music_volume(previous_track)
    decks[1-active].volume_db=previous_gain-duck+linear_to_db(maxf(.001,cos(mix*PI*.5)))
    if mix>=1.:
        decks[1-active].stop()

func play(key):
    if not enabled or (not sounds.has(key) and not TAKES.has(key)):
        return
    if key=="alarm" and sounds.get("alarm")==null:
        return
    var now=Time.get_ticks_msec()
    if key=="parry":
        parry_until=now+290
    elif key=="alarm":
        alarm_until=now+230
    last_play[key]=now
    var take=key
    if key in TAKES:
        take=TAKES[key][counts[key]%TAKES[key].size()]
        counts[key]+=1
    var player=AudioStreamPlayer.new()
    add_child(player)
    if key in TAKES:
        if key!="roll":
            player.add_to_group("routine")
        player.pitch_scale=[1.,.96,1.025,.935,1.01][counts[key]%5]
    player.stream=sounds[take]
    player.set_meta("take",take)
    refresh_effect(player)
    player.finished.connect(player.queue_free)
    player.play()

func _exit_tree():
    for player in get_children():
        if player is AudioStreamPlayer:
            player.stop()
            player.stream=null
    scores.clear()
    sounds.clear()
