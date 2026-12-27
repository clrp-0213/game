extends Node3D
const SPEED := 5.0
var player: CharacterBody3D
var camera: Camera3D
var enemies: Array[CharacterBody3D] = []
var hp := 100
var ammo := 30
var score := 0
var hud: Label
var look_id := -1
var move_id := -1
var move_origin := Vector2.ZERO
var move_vec := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0

func _ready() -> void:
    _make_box(Vector3(0,-0.3,0), Vector3(42,0.6,42), Color(0.22,0.25,0.24))
    _make_box(Vector3(0,2,-20), Vector3(42,4,0.5), Color(0.45,0.43,0.38))
    _make_box(Vector3(-8,2,-11), Vector3(8,4,7), Color(0.48,0.43,0.34))
    _make_box(Vector3(10,2,-9), Vector3(9,4,8), Color(0.42,0.45,0.43))
    _make_box(Vector3(8,1,5), Vector3(5,2,3), Color(0.28,0.34,0.34))
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45,-25,0)
    add_child(sun)
    player = CharacterBody3D.new()
    player.position = Vector3(0,1,12)
    add_child(player)
    var pc := CollisionShape3D.new()
    var ps := CapsuleShape3D.new()
    ps.height = 1.8
    pc.shape = ps
    player.add_child(pc)
    camera = Camera3D.new()
    camera.position.y = 0.55
    camera.current = true
    player.add_child(camera)
    for i in range(5):
        var e := CharacterBody3D.new()
        e.position = Vector3(-12 + i*6,1,-8 - (i%2)*5)
        e.set_meta("hp",100)
        var em := MeshInstance3D.new()
        var cm := CapsuleMesh.new()
        cm.radius = 0.4
        cm.height = 1.7
        em.mesh = cm
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.55,0.12,0.1)
        em.material_override = mat
        e.add_child(em)
        var ec := CollisionShape3D.new()
        var es := CapsuleShape3D.new()
        ec.shape = es
        e.add_child(ec)
        add_child(e)
        enemies.append(e)
    var ui := CanvasLayer.new()
    add_child(ui)
    hud = Label.new()
    hud.position = Vector2(20,20)
    hud.add_theme_font_size_override("font_size",24)
    ui.add_child(hud)
    var fire := Button.new()
    fire.text = "开火"
    fire.position = Vector2(1050,540)
    fire.size = Vector2(180,100)
    fire.pressed.connect(_shoot)
    ui.add_child(fire)
    var reload := Button.new()
    reload.text = "换弹"
    reload.position = Vector2(1080,440)
    reload.size = Vector2(140,70)
    reload.pressed.connect(_reload)
    ui.add_child(reload)
    var hint := Label.new()
    hint.text = "左侧拖动移动，右侧拖动转向；WASD也可移动"
    hint.position = Vector2(20,680)
    ui.add_child(hint)
    _update_hud()

func _make_box(pos: Vector3, size: Vector3, color: Color) -> void:
    var b := StaticBody3D.new()
    b.position = pos
    var m := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    m.mesh = bm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    m.material_override = mat
    b.add_child(m)
    var c := CollisionShape3D.new()
    var s := BoxShape3D.new()
    s.size = size
    c.shape = s
    b.add_child(c)
    add_child(b)

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x >= 600:
                if look_id == -1:
                    look_id = event.index
            else:
                if move_id == -1:
                    move_id = event.index
                    move_origin = event.position
        else:
            if event.index == move_id:
                move_id = -1
                move_vec = Vector2.ZERO
            if event.index == look_id:
                look_id = -1
    elif event is InputEventScreenDrag:
        if event.index == move_id:
            move_vec = (event.position-move_origin).limit_length(90)/90.0
        elif event.index == look_id:
            _look(event.relative)
    elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(event.relative)

func _look(d: Vector2) -> void:
    yaw -= d.x*0.003
    pitch = clampf(pitch-d.y*0.003,-1.2,1.2)
    player.rotation.y = yaw
    camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
    if not is_instance_valid(player): return
    var v := move_vec
    if Input.is_key_pressed(KEY_W): v.y -= 1
    if Input.is_key_pressed(KEY_S): v.y += 1
    if Input.is_key_pressed(KEY_A): v.x -= 1
    if Input.is_key_pressed(KEY_D): v.x += 1
    v = v.limit_length(1)
    var dir := player.transform.basis * Vector3(v.x,0,v.y)
    player.velocity.x = dir.x*SPEED
    player.velocity.z = dir.z*SPEED
    if not player.is_on_floor(): player.velocity.y -= 22*delta
    else: player.velocity.y = -0.2
    player.move_and_slide()
    for e in enemies:
        if not is_instance_valid(e): continue
        var to_p := player.global_position-e.global_position
        if to_p.length()>5:
            e.velocity.x = to_p.normalized().x*1.2
            e.velocity.z = to_p.normalized().z*1.2
            e.move_and_slide()
    _update_hud()

func _shoot() -> void:
    if ammo == 0: return
    ammo-=1
    var q := PhysicsRayQueryParameters3D.create(camera.global_position,camera.global_position-camera.global_transform.basis.z*65)
    var hit := get_world_3d().direct_space_state.intersect_ray(q)
    if not hit.is_empty():
        var obj = hit.collider
        for e in enemies:
            if is_instance_valid(e) and obj==e:
                var ehp = int(e.get_meta("hp"))-50
                if ehp == 0:
                    enemies.erase(e)
                    e.queue_free()
                    score+=1
                else: e.set_meta("hp",ehp)
                break
    _update_hud()

func _reload() -> void:
    ammo=30
    _update_hud()

func _update_hud() -> void:
    if is_instance_valid(hud):
        hud.text = "行动：破门   生命 %d   弹药 %d/90   击倒 %d/%d" % [hp,ammo,score,5]
