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
        var sheet=Image.create(112*4,104*2,false,Image.FORMAT_RGBA8)
        for row in 2:
            for col in 4:
                var tile=(atlas.heroes if row==0 else atlas.flight)[i*4+col]
                var frame=tile.atlas.get_image().get_region(Rect2i(tile.region))
                frame.convert(Image.FORMAT_RGBA8)
                var box=frame.get_used_rect()
                if box.size.x<45 or box.size.y<48 or not Rect2i(1,1,110,102).encloses(box):
                    failed=true
                sheet.blit_rect(frame,Rect2i(0,0,112,104),Vector2i(col*112,row*104))
        if sheet.save_png(path.path_join(stem+".png"))!=OK:
            failed=true
        print(stem," poses = 8")
    quit(int(failed))
