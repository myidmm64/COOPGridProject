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

# Key out the neutral matte trapped between the bow and its string.
# Local scan lines for this specific 112x104 sheet. Never key eyes, highlights or string.
const BOW_GAPS=[
    [0,38,[70,70,69,68,66,65,64,64,63,63,64,64,64,65],
          [70,70,71,71,71,72,72,72,72,72,71,71,70,68]],
    [1,54,[63,63,63,62,62,62,61,62,62,63,63,64,64,65,65,66,67],
          [65,72,71,71,71,72,73,73,73,72,72,71,70,70,69,68,67]],
    [2,25,[68,68,67,67,68,68,69,70,70,70,70,70,69,68,67,67,68,68,67],
          [69,70,71,72,73,74,75,75,76,76,77,77,77,76,75,75,76,77,76]],
    [2,53,[63,62,62,61,61,61,61,61,61,62,63,64,65,66,67],
          [76,75,75,76,76,76,76,76,75,74,73,72,71,69,68]],
    [3,49,[75,74,74,73,72,72,71,71],[76,76,75,75,75,74,73,72]]
]

func bow_alpha(sheet):
    if sheet.get_size()!=Vector2(448,416):
        return sheet
    var pixels=sheet.get_image()
    for gap in BOW_GAPS:
        for row in gap[2].size():
            for col in range(gap[2][row],gap[3][row]+1):
                var x=gap[0]*112+col
                var y=104+gap[1]+row
                var color=pixels.get_pixel(x,y)
                if color.v>.39 and color.s<.27:
                    pixels.set_pixel(x,y,Color.TRANSPARENT)
    return ImageTexture.create_from_image(pixels)

func grid(key, side=4, rows=0):
    if rows==0:
        rows=side
    var sheet=load("res://sprites/%s.png"%key)
    if key=="heroes":
        sheet=bow_alpha(sheet)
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
    monsters=grid("monsters",4,5)
    select=grid("select",2)
    spells=grid("spells")
    bursts=grid("bursts")
    assert(heroes[0].get_size()==flight[0].get_size())
    for i in 5:
        grounds.append(load("res://sprites/court%d.png"%i))
    for i in 2:
        skies.append(load("res://sprites/sky%d.png"%i))

func burst(row,progress):
    return bursts[row*4+clampi(int(progress*4),0,3)]
