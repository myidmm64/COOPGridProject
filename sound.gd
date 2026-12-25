extends Node

const TRACKS=["forge","moon","home"]
const GAIN={"parry":-2,"strike":-13,"heavy":-15,"dice":-6,"vstar":-4,"vsong":-5,
    "blade":-23,"orb":-26,"bell":-13,"counter":-7,"hurt":-9,"alarm":-19,
    "ult":-7,"volley":-11,"nova":-16,"chorus":-18,"clear":-9,"select":-17}
const SPACING={"hit":86,"bell":290,"orb":220,"ult":500,
    "volley":450,"nova":650,"chorus":850,"alarm":680,"roll":240}
# Alternate takes on a shared event clock. Do not use the raid RNG here.
const TAKES={"orb":["blade","orb","blade"],"hit":["strike","heavy","strike"],"roll":["dice"]}
const PRIORITY=["parry","counter","alarm","hurt","clear"]
var counts={"orb":0,"hit":0,"roll":0}
const LINES={2:"vstar",3:"vsong"}
var line_queue=[]
var speaking=false
var voice:AudioStreamPlayer
var duck=0.
var parry_until=0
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
            line_queue.clear()
            speaking=false
            duck=0.
            quiet_until=0
            parry_until=0
            last_play.clear()
            for child in get_children():
                if child is AudioStreamPlayer:
                    child.stop()
                    if child not in decks and child!=voice:
                        child.queue_free()
        elif track>=0 and not decks.is_empty():
            mix=1.
            decks[active].volume_db=-10.
            decks[active].play()

func select_score(index):
    if track==index or scores.is_empty():
        return
    track=index
    active=1-active
    var player=decks[active]
    player.stop()
    player.stream=scores[index]
    player.volume_db=-65.
    mix=0.
    if enabled:
        player.play()

func callout(role):
    if enabled and role in LINES:
        line_queue.append(LINES[role])
        _next_line()

func _next_line():
    if speaking or not enabled or line_queue.is_empty() or Time.get_ticks_msec()<parry_until:
        return
    var key=line_queue.pop_front()
    voice.stream=sounds[key]
    voice.volume_db=GAIN[key]
    speaking=true
    voice.play()

func _voice_finished():
    speaking=false
    _next_line()

func _ready():
    voice=AudioStreamPlayer.new()
    add_child(voice)
    voice.finished.connect(_voice_finished)
    var bank=preload("res://audio/combat.res")
    for key in GAIN:
        sounds[key]=bank.get_meta(key) if bank.has_meta(key) else load("res://audio/%s.wav"%key)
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
    _next_line()
    var target=7. if speaking or Time.get_ticks_msec()<parry_until else 0.
    duck=move_toward(duck,target,dt*(95. if duck<target else 21.))
    if mix>=1.:
        decks[active].volume_db=-10.-duck
        return
    mix=minf(1.,mix+dt/.8)
    decks[active].volume_db=-10.-duck+linear_to_db(maxf(.001,sin(mix*PI*.5)))
    decks[1-active].volume_db=-10.-duck+linear_to_db(maxf(.001,cos(mix*PI*.5)))
    if mix>=1.:
        decks[1-active].stop()

func play(key):
    if not enabled or (not sounds.has(key) and not TAKES.has(key)):
        return
    var now=Time.get_ticks_msec()
    if now-last_play.get(key,-1000)<SPACING.get(key,70):
        return
    if get_child_count()>13 and key not in PRIORITY:
        return
    if key=="parry":
        parry_until=now+390
    if key in PRIORITY:
        quiet_until=maxi(quiet_until,now+(395 if key=="parry" else 190))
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
        player.add_to_group("routine")
        player.pitch_scale=[1.,.96,1.025,.935,1.01][counts[key]%5]
    player.stream=sounds[take]
    player.volume_db=GAIN[take]
    if speaking and key not in PRIORITY:
        player.volume_db-=5.
    if key=="roll" and now<parry_until:
        player.volume_db-=5.
    player.finished.connect(player.queue_free)
    player.play()

func _exit_tree():
    for player in get_children():
        if player is AudioStreamPlayer:
            player.stop()
            player.stream=null
    scores.clear()
    sounds.clear()
