extends Node
var sounds={}
var track=-1
var scores=[]

func select_score(index):
    if track==index or scores.is_empty():
        return
    track=index
    music.stream=scores[index]
    music.stream_paused=not enabled
var music=AudioStreamPlayer.new()
var enabled=true:
    set(value):
        enabled=value
        music.stream_paused=not value

func _ready():
    var specs={
        "hit":[370,53,.114,.47],"cast":[440,1100,.24,.06],
        "counter":[1568,680,.41,.04],"roll":[300,72,.17,.36],
        "hurt":[182,48,.25,.4],"alarm":[390,310,.39,.13],
        "swing":[430,140,.085,.24],"ult":[120,1200,.49,.19],
        "clear":[660,1320,.51,.03],"dodge":[780,1230,.22,.06]
    }
    for k in specs:
        var a=specs[k]
        sounds[k]=wave(a[0],a[1],a[2],a[3])
    for i in 4:
        var theme=AudioStreamWAV.load_from_file("res://Score%d.wav"%i)
        theme.loop_mode=AudioStreamWAV.LOOP_FORWARD
        theme.loop_end=theme.data.size()/2
        scores.append(theme)
    music.volume_db=-9
    add_child(music)
    select_score(0)
    # Start only after the first frame, when the scene has applied mute settings.

func _process(_dt):
    if enabled and not music.playing:
        music.play()

func wave(start,end,duration,noise):
    var wav=AudioStreamWAV.new()
    wav.mix_rate=22050
    wav.format=AudioStreamWAV.FORMAT_16_BITS
    var total=int(wav.mix_rate*duration)
    var data=PackedByteArray()
    data.resize(total*2)
    var phase=0.0
    for i in total:
        var t=float(i)/total
        phase+=TAU*lerpf(start,end,t)/wav.mix_rate
        var h=sin(phase)+sin(phase*2)*.24+sin(phase*3)*.1+randf_range(-noise,noise)
        data.encode_s16(i*2,int(h*13500*minf(1,t*54)*pow(1-t,2)))
    wav.data=data
    return wav

func play(key):
    if not enabled or not sounds.has(key) or get_child_count()>22:
        return
    var player=AudioStreamPlayer.new()
    add_child(player)
    player.stream=sounds[key]
    player.volume_db=-15 if key in ["swing","hit"] else -7
    player.finished.connect(player.queue_free)
    player.play()

func _exit_tree():
    for player in get_children():
        if player is AudioStreamPlayer:
            player.stream_paused=false
            player.stop()
            player.stream=null
    scores.clear()
