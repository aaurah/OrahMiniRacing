extends Node3D
var cars: Array[CharacterBody3D] = []
var speeds: Array[float] = []
var targets: Array[int] = []
var laps: Array[int] = []
var points: Array[Vector3] = [Vector3(-18,0, -12),Vector3(18,0,-12),Vector3(18,0,12),Vector3(-18,0,12)]
var pickups: Array[Node3D] = []
var camera: Camera3D
var hud: Label
var boost := 0.0
var finished := false
var elapsed := 0.0
var restart_requested := false

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	mesh.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)
	mesh.position = pos
	if solid:
		var body := StaticBody3D.new()
		mesh.add_child(body)
		var collider := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = dimensions
		collider.shape = bounds
		body.add_child(collider)
	return mesh

func _ready() -> void:
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-55,-35,0)
	light.shadow_enabled = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22,0.28,0.36)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	box(self,Vector3(0,-0.5,0),Vector3(52,1,40),Color(0.35,0.39,0.43),true)
	box(self,Vector3(0,1,0),Vector3(25,2,12),Color(0.15,0.22,0.28),true)
	for i in range(8):
		box(self,Vector3(-10+i*3,3,0),Vector3(2,2,5),Color.from_hsv(i/8.0,0.65,0.9),true)
	for x in [-25,25]:
		box(self,Vector3(x,0.7,0),Vector3(1,1.4,40),Color.ORANGE,true)
	for z in [-19,19]:
		box(self,Vector3(0,0.7,z),Vector3(50,1.4,1),Color.ORANGE,true)
	for i in range(4):
		var a := points[i]
		var b := points[(i+1)%4]
		for j in range(12):
			var p := a.lerp(b,j/12.0)
			box(self,p+Vector3(0,0.015,0),Vector3(0.6,0.03,0.6),Color.WHITE)
		var pickup := box(self,a.lerp(b,0.5)+Vector3(0,0.5,0),Vector3(0.8,0.8,0.8),Color.AQUAMARINE)
		pickups.append(pickup)
	for i in range(6):
		var car := CharacterBody3D.new()
		add_child(car)
		car.position = Vector3(-18+(i%2)*2,0.5,-12+floori(i/2.0)*2)
		car.rotation.y = -PI/2
		var collision := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = Vector3(1.1,0.8,1.8)
		collision.shape = bounds
		car.add_child(collision)
		box(car,Vector3.ZERO,Vector3(1.1,0.55,1.8),Color.LIME_GREEN if i==0 else Color.from_hsv(i/6.0,0.8,0.9))
		box(car,Vector3(0,0.4,0.15),Vector3(0.7,0.35,0.8),Color(0.08,0.12,0.17))
		for x in [-0.6,0.6]:
			for z in [-0.6,0.6]:
				box(car,Vector3(x,-0.15,z),Vector3(0.3,0.5,0.5),Color.BLACK)
		cars.append(car)
		speeds.append(0.0)
		targets.append(1)
		laps.append(0)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.position = cars[0].position+Vector3(-6,5,0)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	layer.add_child(hud)
	hud.position = Vector2(20,20)
	hud.add_theme_font_size_override("font_size",24)
	add_touch_controls(layer)

func _physics_process(delta: float) -> void:
	if restart_requested or Input.is_physical_key_pressed(KEY_R):
		get_tree().reload_current_scene()
		return
	if not finished:
		elapsed += delta
	boost = maxf(0.0,boost-delta)
	for i in range(cars.size()):
		var car := cars[i]
		var throttle := 1.0
		var steer := 0.0
		if i==0:
			throttle = float(Input.is_action_pressed("ui_up"))-float(Input.is_action_pressed("ui_down"))
			steer = float(Input.is_action_pressed("ui_left"))-float(Input.is_action_pressed("ui_right"))
			if finished:
				throttle = 0.0
		else:
			var direction := points[targets[i]]-car.position
			var angle := atan2(-direction.x,-direction.z)
			steer = clampf(wrapf(angle-car.rotation.y,-PI,PI)*2.0,-1.0,1.0)
			throttle = 0.45 if absf(steer)>0.6 else 1.0
		var cap := (19.0 if boost>0.0 else 12.0) if i==0 else 9.0+i*0.35
		speeds[i] = move_toward(speeds[i],throttle*cap,delta*8.0)
		car.rotation.y += steer*delta*2.4*clampf(absf(speeds[i])/3.0,0.0,1.0)*(1.0 if speeds[i]>=0 else -1.0)
		var forward := -car.transform.basis.z
		car.velocity = Vector3(forward.x*speeds[i],-2,forward.z*speeds[i])
		car.move_and_slide()
		if car.get_slide_collision_count()>1:
			speeds[i] *= 0.9
		if car.position.distance_to(points[targets[i]])<4.0:
			targets[i]=(targets[i]+1)%4
			if targets[i]==1:
				laps[i]+=1
				if i==0 and laps[i]>=3:
					finished=true
	for pickup in pickups:
		if pickup.visible and pickup.position.distance_to(cars[0].position)<1.5:
			pickup.hide()
			boost=4.0
		pickup.rotate_y(delta*2)
	var player := cars[0]
	var desired := player.position+player.transform.basis.z*6+Vector3.UP*4
	camera.position = camera.position.lerp(desired,minf(delta*5,1))
	camera.look_at(player.position+Vector3.UP)
	var rank := 1
	var progress := laps[0]*4+(targets[0]+3)%4
	for i in range(1,cars.size()):
		var other := laps[i]*4+(targets[i]+3)%4
		if other>progress or (other==progress and cars[i].position.distance_to(points[targets[i]])<player.position.distance_to(points[targets[0]])):
			rank+=1
	hud.text = "ORAH MINI RACING | Lap %d/3 | Position %d/6 | %.1fs\nArrows or touch: drive | Cyan cubes: turbo" % [mini(laps[0]+1,3),rank,elapsed]
	if boost>0:
		hud.text += "\nTURBO %.1fs" % boost
	if finished:
		hud.text += "\nFINISHED! Restart to race again."

func add_touch_controls(layer: CanvasLayer) -> void:
	var root := Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for spec in [["ui_left","LEFT",Vector2(0,1),Vector2(24,-110)],["ui_right","RIGHT",Vector2(0,1),Vector2(144,-110)],["ui_down","BRAKE",Vector2(1,1),Vector2(-264,-110)],["ui_up","GO",Vector2(1,1),Vector2(-144,-110)]]:
		var anchor: Vector2 = spec[2]
		var offset: Vector2 = spec[3]
		var holder := Control.new()
		root.add_child(holder)
		holder.anchor_left = anchor.x
		holder.anchor_right = anchor.x
		holder.anchor_top = anchor.y
		holder.anchor_bottom = anchor.y
		holder.position += offset
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var touch := TouchScreenButton.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(108,86)
		touch.shape = shape
		touch.shape_centered = false
		touch.action = spec[0]
		holder.add_child(touch)
		var panel := ColorRect.new()
		panel.color = Color(0.05,0.15,0.12,0.8)
		panel.size = Vector2(108,86)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		touch.add_child(panel)
		var label := Label.new()
		label.text = spec[1]
		label.size = panel.size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
	var restart := Button.new()
	root.add_child(restart)
	restart.anchor_left = 1
	restart.anchor_right = 1
	restart.offset_left = -140
	restart.offset_right = -20
	restart.offset_top = 20
	restart.offset_bottom = 64
	restart.text = "Restart"
	restart.pressed.connect(func(): restart_requested = true)
