extends Node

const TRACKS=["forge","moon","home"]
const GAIN={"blade":-18,"arrow":-14,"orb":-22,"bell":-18,"hit":-22,"counter":-6,
    "roll":-9,"hurt":-11,"alarm":-15,"ult":-12,"volley":-8,"nova":-8,"chorus":-12,
    "clear":-8,"select":-11}
const SPACING={"hit":130,"bell":290,"orb":240,"arrow":155,"blade":190,"ult":500,
    "volley":450,"nova":650,"chorus":850,"alarm":850,"roll":700}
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
            for child in get_children():
                if child is AudioStreamPlayer:
                    child.stop()
                    if child not in decks:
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

func _ready():
    for key in GAIN:
        sounds[key]=load("res://audio/%s.wav"%key)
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
    if not enabled or track<0 or mix>=1.:
        return
    mix=minf(1.,mix+dt/.8)
    decks[active].volume_db=-10.+linear_to_db(maxf(.001,sin(mix*PI*.5)))
    decks[1-active].volume_db=-10.+linear_to_db(maxf(.001,cos(mix*PI*.5)))
    if mix>=1.:
        decks[1-active].stop()

func play(key):
    if not enabled or not sounds.has(key):
        return
    var now=Time.get_ticks_msec()
    if now-last_play.get(key,-1000)<SPACING.get(key,70):
        return
    if get_child_count()>17 and key not in ["alarm","counter","hurt","clear"]:
        return
    last_play[key]=now
    var player=AudioStreamPlayer.new()
    add_child(player)
    player.stream=sounds[key]
    player.volume_db=GAIN[key]
    player.finished.connect(player.queue_free)
    player.play()

func _exit_tree():
    for player in get_children():
        if player is AudioStreamPlayer:
            player.stop()
            player.stream=null
    scores.clear()
    sounds.clear()
