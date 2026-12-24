extends RefCounted

# Every atlas uses equal, padded cells. The same regions serve the menu and raid.
var heroes=[]
var flight=[]
var monsters=[]
var select=[]
var grounds=[]
var skies=[]
var spells=[]
var bursts=[]

func grid(key, side=4, rows=0):
    if rows==0:
        rows=side
    var sheet=load("res://sprites/%s.png"%key)
    var cell=sheet.get_size()/Vector2(side,rows)
    var frames=[]
    for y in rows:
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
    monsters=grid("monsters",4,2)
    select=grid("select",2)
    spells=grid("spells")
    bursts=grid("bursts")
    assert(heroes[0].get_size()==flight[0].get_size())
    for i in 2:
        grounds.append(load("res://sprites/court%d.png"%i))
        skies.append(load("res://sprites/sky%d.png"%i))

func burst(row,progress):
    return bursts[row*4+clampi(int(progress*4),0,3)]
