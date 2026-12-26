extends CanvasLayer

const Defaults=preload("res://tuning_defaults.gd")
const SETTINGS_PATH="user://developer-overrides.cfg"
const AI_NOTE="멀티플레이 이동은 방장의 설정을 사용합니다. 음량과 경고음은 내 기기에만 적용됩니다."
const MOVEMENT=[
    ["step", "칸 이동 간격", .08, .45, .005],
    ["glide", "칸 이동 보간 시간", .03, .45, .005],
    ["buffer", "선입력 칸 수", 0., 6., 1.],
]
const ALARMS=["없음","1번 · 목탁","2번 · 금속성","3번 · 저음형","4번 · 유리 균열",
    "5번 · 전자 펄스","6번 · 짧은 북소리","7번 · 마법 룬 충전","8번 · 돌판 마찰"]
const HURT_SOUNDS=["기본 · 기존 피격음","1번 · 둔탁한 충격","2번 · 갑옷 충돌","3번 · 결정 파열"]
const CHORUS_SOUNDS=["기존 · 새벽의 합창","1번 · 축복의 종","2번 · 온기의 파동","3번 · 수정의 울림"]
const CHANNELS=[
    ["master","전체 음량"],["bgm","BGM 전체"],["sfx","효과음 전체"],
    ["forge","BGM · 용광로"],["moon","BGM · 달빛"],["home","BGM · 메뉴"],
    ["alarm","위험 구역 경고"],["dice","주사위 굴림"],
    ["blade","평타 발사 A"],["orb","평타 발사 B"],["strike","평타 적중 A"],["heavy","평타 적중 B"],
    ["parry","카운터 성공"],["counter","기믹 성공"],["hurt","피격"],["bell","구조"],
    ["ult","전사 궁극기"],["volley","궁수 궁극기"],["nova","마법사 궁극기"],
    ["chorus","서포터 궁극기"],["clear","보스 클리어"],["select","메뉴 선택"]
]

var file_path=SETTINGS_PATH
var game
var config=ConfigFile.new()
var tabs:TabContainer
var panel:PanelContainer
var save_timer:Timer
var status:Label

func setup(owner_game):
    game=owner_game
    config.load(file_path)
    apply_movement()
    apply_audio()

func _ready():
    layer=30
    save_timer=Timer.new()
    save_timer.one_shot=true
    save_timer.wait_time=.35
    save_timer.timeout.connect(save_overrides)
    add_child(save_timer)
    build_panel()
    panel.hide()

func open():
    return is_instance_valid(panel) and panel.visible

func toggle():
    panel.visible=not panel.visible
    if panel.visible:
        tabs.get_tab_bar().grab_focus()
    else:
        game.sound.stop_preview()
        save_overrides()

func switch_tab():
    tabs.current_tab=1-tabs.current_tab
    tabs.get_tab_bar().grab_focus()

func save_overrides():
    if is_instance_valid(save_timer):
        save_timer.stop()
    var error=config.save(file_path)
    if is_instance_valid(status):
        status.text="개인 설정 저장됨" if error==OK else "개인 설정 저장 실패 (%d)"%error
    return error

func changed():
    status.text="실시간 적용 · 저장 중"
    save_timer.start()

func apply_movement():
    var r=game.raid
    r.step_interval=clampf(float(config.get_value("movement","step",Defaults.MOVEMENT["step"])),.08,.45)
    r.glide_duration=clampf(float(config.get_value("movement","glide",Defaults.MOVEMENT["glide"])),.03,.45)
    r.buffer_slots=clampi(int(config.get_value("movement","buffer",Defaults.MOVEMENT["buffer"])),0,r.MAX_INPUT_BUFFER)
    r.motion_curve=clampi(int(config.get_value("movement","curve",Defaults.MOVEMENT["curve"])),0,2)

func apply_audio():
    for pair in CHANNELS:
        var key=pair[0]
        game.sound.set_volume_override(key,clampi(int(config.get_value("volume",key,Defaults.VOLUME.get(key,100))),0,150))
    game.sound.set_alarm_choice(clampi(int(config.get_value("audio","alarm",Defaults.ALARM)),0,ALARMS.size()-1))
    game.sound.set_hurt_choice(clampi(int(config.get_value("audio","hurt",Defaults.HURT)),0,HURT_SOUNDS.size()-1))
    game.sound.set_chorus_choice(clampi(int(config.get_value("audio","chorus",Defaults.CHORUS)),0,CHORUS_SOUNDS.size()-1))

func text_label(text_value,size=16):
    var node=Label.new()
    node.text=text_value
    node.add_theme_font_size_override("font_size",size)
    return node

func make_button(text_value,action):
    var button=Button.new()
    button.text=text_value
    button.focus_mode=Control.FOCUS_ALL
    button.pressed.connect(action)
    return button

func make_list(tabs, tab_title):
    var scroll=ScrollContainer.new()
    scroll.follow_focus=true
    scroll.name=tab_title
    scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
    tabs.add_child(scroll)
    var list=VBoxContainer.new()
    list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation",9)
    scroll.add_child(list)
    return list

func build_panel():
    panel=PanelContainer.new()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
    panel.offset_left=-555
    panel.offset_right=-18
    panel.offset_top=20
    panel.offset_bottom=-20
    var skin=StyleBoxFlat.new()
    skin.bg_color=Color("111b2cf5")
    skin.border_color=Color("6d8d9d")
    skin.set_border_width_all(1)
    skin.content_margin_left=18
    skin.content_margin_right=18
    skin.content_margin_top=15
    skin.content_margin_bottom=14
    panel.add_theme_stylebox_override("panel",skin)
    var layout=VBoxContainer.new()
    layout.add_theme_constant_override("separation",10)
    panel.add_child(layout)
    var title=HBoxContainer.new()
    layout.add_child(title)
    var heading=text_label("개발자 도구",22)
    heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    title.add_child(heading)
    title.add_child(make_button("닫기 · F10",toggle))
    var description=text_label("Ctrl+Tab 탭 전환   ·   Tab 이동   ·   ← → 조절\n"+AI_NOTE,14)
    description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(description)
    tabs=TabContainer.new()
    tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL
    tabs.custom_minimum_size.y=380
    layout.add_child(tabs)
    var motion=make_list(tabs,"이동")
    for spec in MOVEMENT:
        var id=spec[0]
        var default_value=Defaults.MOVEMENT[id]
        add_slider(motion,spec[1],spec[2],spec[3],spec[4],config.get_value("movement",id,default_value), "칸" if id=="buffer" else "초",set_motion.bind(id))
    var curve=OptionButton.new()
    curve.focus_mode=Control.FOCUS_ALL
    for title_value in ["일정한 속도","출발·도착 완만","끝에서 감속"]:
        curve.add_item(title_value)
    motion.add_child(text_label("이동 보간 곡선"))
    motion.add_child(curve)
    curve.select(clampi(int(config.get_value("movement","curve",Defaults.MOVEMENT["curve"])),0,2))
    curve.item_selected.connect(set_motion.bind("curve"))
    var audio=make_list(tabs,"사운드")
    add_sound_choice(audio,"패턴 경고음",ALARMS,game.sound.alarm_choice,set_alarm,"alarm")
    add_sound_choice(audio,"캐릭터 피격음",HURT_SOUNDS,game.sound.hurt_choice,set_hurt,"hurt")
    add_sound_choice(audio,"서포터 궁극기",CHORUS_SOUNDS,game.sound.chorus_choice,set_chorus,"chorus")
    for pair in CHANNELS:
        var key=pair[0]
        var listen=Callable() if key in ["master","bgm","sfx"] else game.sound.preview.bind(key)
        add_slider(audio,pair[1],0.,150.,1.,config.get_value("volume",key,Defaults.VOLUME.get(key,100)),"%",set_volume.bind(key),listen)
    status=text_label("개인 조정값은 자동 저장됩니다",14)
    layout.add_child(status)

func add_sound_choice(parent,label,items,index,on_select,key):
    var row=HBoxContainer.new()
    parent.add_child(row)
    var title=text_label(label,15)
    title.custom_minimum_size.x=110
    row.add_child(title)
    var selector=OptionButton.new()
    selector.focus_mode=Control.FOCUS_ALL
    selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    row.add_child(selector)
    for item in items:
        selector.add_item(item)
    selector.select(index)
    selector.item_selected.connect(on_select)
    row.add_child(make_button("듣기",game.sound.preview.bind(key)))

func add_slider(parent,title_text,minimum,maximum,step,current,unit,callback,listen=Callable()):
    var line=HBoxContainer.new()
    var label=text_label(title_text)
    label.custom_minimum_size.x=148
    line.add_child(label)
    var slider=HSlider.new()
    slider.min_value=minimum
    slider.max_value=maximum
    slider.step=step
    slider.value=float(current)
    slider.focus_mode=Control.FOCUS_ALL
    slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    line.add_child(slider)
    var value_label=text_label("",15)
    value_label.custom_minimum_size.x=65
    value_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
    var format="%.3f %s" if unit=="초" else "%.0f %s"
    value_label.text=format%[slider.value,unit]
    line.add_child(value_label)
    if listen.is_valid():
        line.add_child(make_button("듣기",listen))
    slider.value_changed.connect(func(value):
        value_label.text=format%[value,unit]
        callback.call(value))
    parent.add_child(line)

func set_motion(value,key):
    config.set_value("movement",key,value)
    apply_movement()
    changed()

func set_volume(value,key):
    config.set_value("volume",key,int(value))
    game.sound.set_volume_override(key,int(value))
    changed()

func set_alarm(index):
    config.set_value("audio","alarm",index)
    game.sound.set_alarm_choice(index)
    game.sound.preview("alarm")
    changed()

func set_hurt(index):
    config.set_value("audio","hurt",index)
    game.sound.set_hurt_choice(index)
    game.sound.preview("hurt")
    changed()

func set_chorus(index):
    config.set_value("audio","chorus",index)
    game.sound.set_chorus_choice(index)
    game.sound.preview("chorus")
    changed()

