extends Node

const TRACKS=["forge","moon","home"]
const MUSIC_GAIN=[-12.,-12.,-10.]
const GAIN={"parry":-4,"strike":-15,"heavy":-14,"dice":-8,
    "blade":-24,"orb":-24,"bell":-13,"counter":-10,"hurt":-17,"alarm":-3,
    "ult":-12,"volley":-9,"nova":-13,"chorus":-16,"clear":-10,"select":-17}
const SPACING={"hit":86,"bell":290,"orb":220,"ult":500,
    "volley":450,"nova":650,"chorus":850,"alarm":680,"roll":0}
# Alternate takes on a shared event clock. Do not use the raid RNG here.
const TAKES={"orb":["blade","orb","blade"],"hit":["strike","heavy","strike"],"roll":["dice"]}
const PRIORITY=["parry","counter","alarm","hurt","clear"]
var counts={"orb":0,"hit":0,"roll":0}
var duck=0.
var parry_until=0
var alarm_until=0
var quiet_until=0
var sounds={}
var last_play={}
var track=-1
var scores=[]
var decks=[]
var active=0
var mix=1.
var enabled=true:
    set(value):
        enabled=value
        if not enabled:
            duck=0.
            quiet_until=0
            parry_until=0
            alarm_until=0
            last_play.clear()
            for child in get_children():
                if child is AudioStreamPlayer:
                    child.stop()
                    if child not in decks:
                        child.queue_free()
        elif track>=0 and not decks.is_empty():
            mix=1.
            decks[active].volume_db=MUSIC_GAIN[track]
            decks[active].play()

func select_score(index):
    if track==index or scores.is_empty():
        return
    track=index
    active=1-active
    var player=decks[active]
    player.stop()
    player.stream=scores[index]
    player.set_meta("music_gain",MUSIC_GAIN[index])
    player.volume_db=-65.
    mix=0.
    if enabled:
        player.play()

func _ready():
    var bank=preload("res://audio/combat.res")
    for key in GAIN:
        sounds[key]=bank.get_meta("dice" if key=="alarm" else key)
    for name_key in TRACKS:
        var theme=load("res://audio/%s.wav"%name_key)
        theme.loop_mode=AudioStreamWAV.LOOP_FORWARD
        theme.loop_end=roundi(theme.get_length()*theme.mix_rate)
        scores.append(theme)
    for i in 2:
        var player=AudioStreamPlayer.new()
        add_child(player)
        decks.append(player)
    select_score(2)

func _process(dt):
    if not enabled or track<0:
        return
    var now=Time.get_ticks_msec()
    var target=0.
    if now<parry_until:
        target=6.
    elif now<alarm_until:
        target=3.
    duck=move_toward(duck,target,dt*(95. if duck<target else 21.))
    if mix>=1.:
        decks[active].volume_db=MUSIC_GAIN[track]-duck
        return
    mix=minf(1.,mix+dt/.8)
    decks[active].volume_db=MUSIC_GAIN[track]-duck+linear_to_db(maxf(.001,sin(mix*PI*.5)))
    var previous_gain:float=decks[1-active].get_meta("music_gain",MUSIC_GAIN[track])
    decks[1-active].volume_db=previous_gain-duck+linear_to_db(maxf(.001,cos(mix*PI*.5)))
    if mix>=1.:
        decks[1-active].stop()

func play(key):
    if not enabled or (not sounds.has(key) and not TAKES.has(key)):
        return
    var now=Time.get_ticks_msec()
    if now-last_play.get(key,-1000)<SPACING.get(key,70):
        return
    if key!="roll" and get_child_count()>13 and key not in PRIORITY:
        return
    if key=="parry":
        parry_until=now+290
    elif key=="alarm":
        alarm_until=now+230
    if key in ["parry","alarm"]:
        quiet_until=maxi(quiet_until,now+(210 if key=="parry" else 115))
        for stream in get_children():
            if stream.is_in_group("routine") and stream.playing:
                stream.volume_db=minf(-31.,stream.volume_db)
    elif key in ["hit","orb"] and now<quiet_until:
        return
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
    player.volume_db=GAIN[take]
    player.finished.connect(player.queue_free)
    player.play()

func _exit_tree():
    for player in get_children():
        if player is AudioStreamPlayer:
            player.stop()
            player.stream=null
    scores.clear()
    sounds.clear()
