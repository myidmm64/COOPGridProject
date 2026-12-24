extends Node

const TRACKS=["forge","moon","winter","clock"]
const GAIN={"blade":-16,"arrow":-17,"orb":-18,"bell":-19,"hit":-16,"counter":-4,
    "roll":-12,"hurt":-8,"alarm":-10,"ult":-13,"clear":-6,"select":-12}
const SPACING={"hit":85,"bell":185,"orb":126,"arrow":100,"blade":105,"ult":850,"alarm":380}
var sounds={}
var last_play={}
var track=-1
var scores=[]
var music=AudioStreamPlayer.new()
var enabled=true:
    set(value):
        enabled=value
        if not value:
            music.stop()
            for child in get_children():
                if child!=music:
                    child.stop()
                    child.queue_free()

func select_score(index):
    if track==index or scores.is_empty():
        return
    track=index
    music.stop()
    music.stream=scores[index]

func _ready():
    for key in GAIN:
        sounds[key]=load("res://audio/%s.wav"%key)
    for name_key in TRACKS:
        var theme=load("res://audio/%s.wav"%name_key)
        theme.loop_mode=AudioStreamWAV.LOOP_FORWARD
        theme.loop_end=roundi(theme.get_length()*theme.mix_rate)
        scores.append(theme)
    music.volume_db=-10
    add_child(music)
    select_score(0)

func _process(_dt):
    if enabled and not music.playing:
        music.play()

func play(key):
    key={"dodge":"clear","cast":"orb","swing":"blade"}.get(key,key)
    if not enabled or not sounds.has(key) or get_child_count()>22:
        return
    var now=Time.get_ticks_msec()
    if now-last_play.get(key,-1000)<SPACING.get(key,55):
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
