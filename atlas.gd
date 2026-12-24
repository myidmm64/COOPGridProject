extends RefCounted

# Every atlas uses equal, padded cells. The same regions serve the menu and raid.
var heroes=[]
var flight=[]
var monsters=[]
var select=[]
var grounds=[]
var skies=[]
var icons=[]
var spells=[]
var bursts=[]
var props=[]

func grid(key, side=4):
    var sheet=load("res://sprites/%s.png"%key)
    var cell=sheet.get_size()/side
    var frames=[]
    for y in side:
        for x in side:
            var frame=AtlasTexture.new()
            frame.atlas=sheet
            frame.region=Rect2(Vector2(x,y)*cell,cell)
            frame.filter_clip=true
            frames.append(frame)
    return frames

func build():
    heroes=grid("heroes")
    flight=grid("flight")
    monsters=grid("monsters")
    select=grid("select",2)
    icons=grid("icons")
    spells=grid("spells")
    bursts=grid("bursts")
    props=grid("props")
    assert(heroes[0].get_size()==flight[0].get_size())
    for i in 4:
        grounds.append(load("res://sprites/court%d.png"%i))
        skies.append(load("res://sprites/sky%d.png"%i))

func burst(row,progress):
    return bursts[row*4+clampi(int(progress*4),0,3)]
