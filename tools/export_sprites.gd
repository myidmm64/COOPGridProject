extends SceneTree

# Export existing game frames for QA without modifying the original assets.
func _initialize():
    var args=OS.get_cmdline_user_args()
    if args.size()!=1:
        printerr("Pass a new output directory after --")
        quit(1)
        return
    var path=args[0]
    if DirAccess.make_dir_recursive_absolute(path)!=OK:
        quit(1)
        return
    var atlas=preload("res://atlas.gd").new()
    atlas.build()
    var failed=false
    for i in 4:
        var stem=["warrior","archer","mage","support"][i]
        var sheet=Image.create(108,48,false,Image.FORMAT_RGBA8)
        var pixels=[]
        var palette={}
        var feet=[]
        for j in 3:
            var frame=atlas.heroes[i][j].get_image()
            frame.convert(Image.FORMAT_RGBA8)
            if j==0:
                if frame.save_png(path.path_join(stem+"_idle.png"))!=OK:
                    failed=true
            feet.append(frame.get_used_rect().end.y-1)
            sheet.blit_rect(frame,Rect2i(0,0,36,48),Vector2i(j*36,0))
        for y in 48:
            for x in 108:
                var c=sheet.get_pixel(x,y)
                if c.a==0:
                    continue
                var hex="#"+c.to_html(true)
                palette[hex]=true
                pixels.append({"x":x,"y":y,"color":hex})
        if sheet.save_png(path.path_join(stem+".png"))!=OK:
            failed=true
        var file=FileAccess.open(path.path_join(stem+".json"),FileAccess.WRITE)
        if file:
            file.store_string(JSON.stringify({"width":108,"height":48,"pixel_size":1,"background":"#ffffff00","pixels":pixels}))
            file.close()
        else:
            failed=true
        print(stem," palette=",palette.size()," bottom=",feet)
    quit(int(failed))
