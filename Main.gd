extends Node3D

const LIMIT = 240.0
const PORT = Vector3.ZERO
var rng = RandomNumberGenerator.new()
var world: Node3D
var player: Node3D
var cam: Camera3D
var hud: Label
var notice: Label
var help: Label
var ships: Array = []
var shots: Array = []
var crates: Array = []
var sparks: Array = []
var sounds: Dictionary = {}
var throttle = 0.5
var speed = 0.0
var hull = 100.0
var heat = 0.0
var quiet = 0.0
var cargo = 0
var bank = 0
var record = 0
var reload = [0.0, 0.0]
var clock = 0.0
var spawn_timer = 0.0
var message_timer = 0.0
var shake = 0.0
var dead = false
var old_dock = false
var old_restart = false

func _ready():
	rng.randomize()
	var holder = SubViewportContainer.new()
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	holder.stretch_shrink = 2
	holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport = SubViewport.new()
	viewport.size = Vector2i(640,360)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	build_world()
	make_hud()
	sounds["fire"] = make_sound(0.42,90.0,0.8)
	sounds["hit"] = make_sound(0.19,140.0,0.55)
	sounds["coin"] = make_sound(0.22,740.0,0.05)
	reset()

func material(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m

func mesh_at(parent: Node3D, mesh: Mesh, p: Vector3, color: Color) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material(color)
	parent.add_child(n)
	n.position = p
	return n

func block(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var m = BoxMesh.new()
	m.size = size
	return mesh_at(parent,m,p,color)

func pole(parent: Node3D,p: Vector3,r1: float,r2: float,h: float,color: Color) -> MeshInstance3D:
	var m = CylinderMesh.new()
	m.top_radius = r1
	m.bottom_radius = r2
	m.height = h
	m.radial_segments = 8
	return mesh_at(parent,m,p,color)

func build_world():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e2bba0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bdcfe0")
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color("e2bba0")
	env.fog_density = 0.0025
	var we = WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25,-45,0)
	sun.light_color = Color("ffd0a2")
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	world.add_child(sun)
	var plane = PlaneMesh.new()
	plane.size = Vector2(1400,1400)
	plane.subdivide_width = 140
	plane.subdivide_depth = 140
	var ocean = MeshInstance3D.new()
	ocean.mesh = plane
	var sm = ShaderMaterial.new()
	sm.shader = preload("res://ocean.gdshader")
	ocean.material_override = sm
	world.add_child(ocean)
	pole(world,Vector3(0,-0.7,22),10,14,2.8,Color("ba9568"))
	pole(world,Vector3(0,0.65,23),8,10,0.7,Color("607851"))
	block(world,Vector3(0,0.35,12),Vector3(4,0.65,15),Color("92623c"))
	block(world,Vector3(0,2,23),Vector3(5,3,5),Color("d1b58a"))
	block(world,Vector3(0,4,23),Vector3(6,0.6,6),Color("9b4e38"))
	pole(world,Vector3(6,3,24),0.7,1.25,5.8,Color("dfd4b9"))
	pole(world,Vector3(6,6.3,24),0.15,1.15,1.2,Color("a43c31"))
	for i in range(32):
		var a = TAU*i/32.0
		block(world,Vector3(cos(a)*9,0.12,sin(a)*9),Vector3(.85,.16,.85),Color("e9cb71"))
	cam = Camera3D.new()
	cam.fov = 66
	cam.far = 650
	world.add_child(cam)
	cam.current = true

func make_ship(kind: String,p: Vector3) -> Node3D:
	var n = Node3D.new()
	world.add_child(n)
	n.position = p
	var body = Node3D.new()
	n.add_child(body)
	var wood = Color("58382c") if kind == "player" else Color("876044")
	if kind == "navy":
		wood = Color("394e62")
	var verts = [Vector3(0,.75,-3.6),Vector3(-1.35,.75,-1.6),Vector3(-1.35,.75,2.2),Vector3(-.8,.75,3.0),Vector3(.8,.75,3.0),Vector3(1.35,.75,2.2),Vector3(1.35,.75,-1.6)]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(verts.size()):
		var a: Vector3 = verts[i]
		var b: Vector3 = verts[(i+1)%verts.size()]
		var aa = Vector3(a.x*.7,-.55,a.z*.85)
		var bb = Vector3(b.x*.7,-.55,b.z*.85)
		for v in [a,b,bb,a,bb,aa,Vector3(0,.76,0),b,a]:
			st.add_vertex(v)
	st.generate_normals()
	var ship_mesh = MeshInstance3D.new()
	ship_mesh.mesh = st.commit()
	var hm = material(wood)
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ship_mesh.material_override = hm
	body.add_child(ship_mesh)
	block(body,Vector3(0,0.83,0.1),Vector3(2.25,.16,4.6),Color("bc925a"))
	block(body,Vector3(0,1.05,2),Vector3(1.8,.55,1.45),wood)
	var sail = Color("e5d9bd")
	if kind == "player":
		sail = Color("343640")
	elif kind == "navy":
		sail = Color("b5c9df")
	for z in [-1.2,1.0]:
		pole(body,Vector3(0,2.5,z),.11,.15,4.3,Color("5d412d"))
		block(body,Vector3(0,3.05,z),Vector3(2.6,.12,.16),Color("62462e"))
		block(body,Vector3(0,2.65,z-.12),Vector3(2.25,1.9,.15),sail)
	block(body,Vector3(.45,4.65,1),Vector3(.9,.45,.1),Color("a94738") if kind=="navy" else Color("25282d"))
	for side in [-1,1]:
		for z in [-.7,.7]:
			var cannon = pole(body,Vector3(side*1.25,.88,z),.13,.17,.75,Color("32383a"))
			cannon.rotation.z = PI/2
	return n

func label_at(parent: Node, p: Vector2, font_size: int) -> Label:
	var l = Label.new()
	parent.add_child(l)
	l.position = p
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",Color("fff0cf"))
	l.add_theme_color_override("font_shadow_color",Color("10212a"))
	l.add_theme_constant_override("shadow_offset_x",2)
	l.add_theme_constant_override("shadow_offset_y",2)
	return l

func make_hud():
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = label_at(layer,Vector2(22,18),23)
	notice = label_at(layer,Vector2.ZERO,27)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.offset_left = -500
	notice.offset_right = 500
	notice.offset_top = 18
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help = label_at(layer,Vector2.ZERO,18)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_top = -65
	help.offset_bottom = -8
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.text = "W/S sails  |  A/D helm  |  Q/E broadsides  |  F harbour  |  R restart"

func announce(message: String):
	notice.text = message
	message_timer = 3.2

func reset():
	for group in [ships,shots,crates,sparks]:
		for item in group:
			if is_instance_valid(item.node):
				item.node.queue_free()
		group.clear()
	if is_instance_valid(player):
		player.queue_free()
	player = make_ship("player",Vector3(0,0,-16))
	hull = 100.0
	throttle = .5
	speed = 0.0
	heat = 0.0
	quiet = 0.0
	cargo = 0
	bank = 0
	reload = [0.0,0.0]
	dead = false
	spawn_timer = 0.0
	cam.position = player.position + Vector3(0,11,19)
	cam.look_at(player.position+Vector3(0,1,-5))
	spawn_ship("merchant",Vector3(-18,0,-35))
	spawn_ship("merchant",Vector3(23,0,-55))
	for i in range(7):
		spawn_ship("merchant",Vector3(rng.randf_range(-140,140),0,rng.randf_range(-185,-65)))
	announce("Raid merchants. Collect cargo. Lose the Navy.")

func spawn_ship(kind: String,p: Vector3,tier: int = 1):
	var n = make_ship(kind,p)
	n.rotation.y = rng.randf_range(0,TAU)
	if kind == "navy":
		n.scale = Vector3.ONE*(1.0+0.07*(tier-1))
	ships.append({"node":n,"kind":kind,"tier":tier,"hp":48.0 if kind=="merchant" else 50.0+10*tier,"cool":rng.randf_range(1.0,3.0),"wander":n.rotation.y,"alert":false})

func pressed(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func forward(n: Node3D) -> Vector3:
	return -n.global_transform.basis.z.normalized()

func make_sound(duration: float,frequency: float,noise: float) -> AudioStreamWAV:
	var bytes = PackedByteArray()
	var count = int(22050*duration)
	bytes.resize(count*2)
	for i in range(count):
		var t = float(i)/22050.0
		var decay = pow(1.0-t/duration,2.0)
		var value = (sin(TAU*frequency*t*(1.0-.3*t/duration))*(1.0-noise)+rng.randf_range(-1,1)*noise)*decay
		bytes.encode_s16(i*2,int(value*26000.0))
	var a = AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = 22050
	a.data = bytes
	return a

func sound(which: String):
	var a = AudioStreamPlayer.new()
	add_child(a)
	a.stream = sounds[which]
	a.volume_db = -12
	a.finished.connect(a.queue_free)
	a.play()

func burst(p: Vector3,color: Color,count: int):
	for i in range(count):
		var n = block(world,p,Vector3.ONE*rng.randf_range(.12,.32),color)
		sparks.append({"node":n,"vel":Vector3(rng.randf_range(-5,5),rng.randf_range(1,6),rng.randf_range(-5,5)),"life":rng.randf_range(.2,.65)})

func fire(n: Node3D,dir: Vector3,hostile: bool,offset: Vector3 = Vector3.ZERO):
	var p = n.position+dir*1.9+Vector3(0,.9,0)+offset
	var m = SphereMesh.new()
	m.radius = .19
	m.height = .38
	m.radial_segments = 6
	m.rings = 3
	var b = mesh_at(world,m,p,Color("ff9860") if hostile else Color("fff1ad"))
	shots.append({"node":b,"dir":dir,"hostile":hostile,"life":1.7})
	burst(p,Color("f4c06c"),3)

func broadside(index: int):
	if reload[index] > 0:
		return
	var side = -1.0 if index == 0 else 1.0
	var dir = player.global_transform.basis.x.normalized()*side
	for z in [-.8,.8]:
		fire(player,dir.rotated(Vector3.UP,rng.randf_range(-.045,.045)),false,forward(player)*z)
	reload[index] = 1.35
	shake = .18
	sound("fire")

func _physics_process(dt: float):
	if not is_instance_valid(player):
		return
	var restart = pressed(KEY_R)
	if restart and not old_restart:
		reset()
	old_restart = restart
	if dead:
		return
	clock += dt
	message_timer -= dt
	if message_timer <= 0:
		notice.text = ""
	for i in range(2):
		reload[i] = maxf(0,reload[i]-dt)
	if pressed(KEY_W) or pressed(KEY_UP):
		throttle = minf(1,throttle+dt*.85)
	if pressed(KEY_S) or pressed(KEY_DOWN):
		throttle = maxf(0,throttle-dt*1.2)
	var steer = (1.0 if pressed(KEY_A) or pressed(KEY_LEFT) else 0.0)-(1.0 if pressed(KEY_D) or pressed(KEY_RIGHT) else 0.0)
	player.rotation.y += steer*dt*(.28+.95*clampf(speed/15.0,0,1))
	speed = move_toward(speed,throttle*(18.0-minf(3.0,cargo/150.0)),dt*(5.5 if throttle*18>speed else 7.0))
	player.position += forward(player)*speed*dt
	if player.position.length()>LIMIT:
		player.position = player.position.normalized()*LIMIT
		speed *= .8
	var island = Vector3(0,0,23)
	if player.position.distance_to(island)<12:
		player.position = island+(player.position-island).normalized()*12
		speed *= .5
	player.get_child(0).rotation.z = lerpf(player.get_child(0).rotation.z,-steer*.12+sin(clock*1.5)*.025,dt*5)
	if pressed(KEY_Q):
		broadside(0)
	if pressed(KEY_E):
		broadside(1)
	update_ships(dt)
	update_shots(dt)
	update_crates(dt)
	update_heat(dt)
	update_sparks(dt)
	var dock = pressed(KEY_F)
	if dock and not old_dock:
		if player.position.distance_to(PORT)<9 and speed<4 and quiet>5:
			bank += cargo
			record = maxi(record,bank)
			cargo = 0
			hull = 100
			heat = 0
			announce("Safe harbour — treasure banked, hull repaired")
			sound("coin")
		else:
			announce("Dock inside the gold ring at low speed, away from pursuers.")
	old_dock = dock
	shake = move_toward(shake,0,dt*1.4)
	var desired = player.position-forward(player)*19+Vector3(0,11,0)
	cam.position = cam.position.lerp(desired,1-exp(-dt*6))
	cam.look_at(player.position+forward(player)*5+Vector3(0,1.4+sin(clock*70)*shake,0))
	var to_port = PORT-player.position
	var angle = wrapf(rad_to_deg(atan2(-to_port.x,-to_port.z)-player.rotation.y),-180,180)
	var direction = "AHEAD" if absf(angle)<25 else ("BEHIND" if absf(angle)>145 else ("LEFT" if angle>0 else "RIGHT"))
	var stars = ""
	for i in range(6):
		stars += "*" if i<ceili(heat) else "-"
	hud.text = "PIRATE NOTORIETY\nHull %d%%   Sail %d%%\nCargo %dg   Bank %dg\nWanted %s   %s\nPort %dm %s\nQ %s   E %s" % [maxi(0,int(hull)),int(throttle*100),cargo,bank,stars,"EVADING" if heat>0 and quiet>0 else ("PURSUIT" if heat>0 else "CLEAR"),int(to_port.length()),direction,"READY" if reload[0]<=0 else "%.1fs"%reload[0],"READY" if reload[1]<=0 else "%.1fs"%reload[1]]
	help.text = "W/S sails  |  A/D helm  |  Q/E broadsides  |  F dock  |  R restart\nLoot wrecks, keep moving, break pursuit and bank your cargo."
	if hull<=0:
		dead = true
		notice.text = "SUNK — %dg banked / %dg lost\nPress R for a new voyage" % [bank,cargo]
		help.text = "Session record: %dg banked" % record

func update_ships(dt: float):
	for s in ships:
		var n: Node3D = s.node
		var toward = player.position-n.position
		var dist = toward.length()
		var target = s.wander
		var velocity = 6.2
		if s.kind=="navy":
			if heat>0 and dist<105:
				s.alert = true
			if dist>120 or heat<=0:
				s.alert = false
			if s.alert:
				target = atan2(-toward.x,-toward.z)
				velocity = 10.0+s.tier*.85
				if dist<13:
					velocity = 5.0
				s.cool -= dt
				if dist<35 and s.cool<=0:
					var aim = (toward+forward(player)*speed*.32).normalized()
					fire(n,aim,true)
					s.cool = maxf(1.5,3.7-s.tier*.28)
		elif s.hp<48:
			target = atan2(toward.x,toward.z)
			velocity = 9.5
		if n.position.length()>LIMIT-12:
			target = atan2(n.position.x,n.position.z)
			s.wander = target
		if n.position.distance_to(Vector3(0,0,23))<15:
			var away = n.position-Vector3(0,0,23)
			target = atan2(-away.x,-away.z)
			s.wander = target
		n.rotation.y = lerp_angle(n.rotation.y,target,minf(1,dt*1.25))
		n.position += forward(n)*velocity*dt
		for other in ships:
			if other.node==n:
				continue
			var d = n.position-other.node.position
			if d.length()<4 and d.length()>.01:
				n.position += d.normalized()*dt*4

func update_shots(dt: float):
	for i in range(shots.size()-1,-1,-1):
		var b = shots[i]
		b.life -= dt
		b.node.position += b.dir*42.0*dt
		var hit = false
		if b.hostile:
			if b.node.position.distance_to(player.position+Vector3(0,.9,0))<2.15:
				hull -= 9
				shake = .35
				hit = true
				sound("hit")
				burst(b.node.position,Color("f8c18b"),8)
		else:
			for j in range(ships.size()-1,-1,-1):
				var s = ships[j]
				if b.node.position.distance_to(s.node.position+Vector3(0,.9,0))<2.25:
					s.hp -= 24
					heat = minf(6,heat+.35)
					quiet = 0
					hit = true
					sound("hit")
					burst(b.node.position,Color("e3b879"),8)
					if s.hp<=0:
						var p: Vector3 = s.node.position
						burst(p,Color("b98a50"),18)
						drop_crate(p,rng.randi_range(45,90) if s.kind=="merchant" else rng.randi_range(90,150))
						heat = minf(6,heat+1.0)
						s.node.queue_free()
						ships.remove_at(j)
						announce("Ship sunk — sail over the floating cargo!")
					break
		if hit or b.life<=0:
			b.node.queue_free()
			shots.remove_at(i)

func drop_crate(p: Vector3,value: int):
	var n = Node3D.new()
	world.add_child(n)
	n.position = p
	block(n,Vector3(0,.25,0),Vector3(1.2,.65,1.0),Color("96643c"))
	block(n,Vector3(0,.6,0),Vector3(1.3,.2,1.1),Color("edc64a"))
	crates.append({"node":n,"value":value,"life":70.0})

func update_crates(dt: float):
	for i in range(crates.size()-1,-1,-1):
		var c = crates[i]
		c.life -= dt
		c.node.rotation.y += dt
		c.node.position.y = sin(clock*2)*.15
		var take = c.node.position.distance_to(player.position)<4.5
		if take:
			cargo += c.value
			announce("+%dg cargo — bank it at harbour" % c.value)
			sound("coin")
		if take or c.life<=0:
			c.node.queue_free()
			crates.remove_at(i)

func update_sparks(dt: float):
	for i in range(sparks.size()-1,-1,-1):
		var s = sparks[i]
		s.life -= dt
		s.vel.y -= 9*dt
		s.node.position += s.vel*dt
		if s.life<=0:
			s.node.queue_free()
			sparks.remove_at(i)

func update_heat(dt: float):
	var pursuing = 0
	var navy = 0
	var merchants = 0
	for s in ships:
		if s.kind=="navy":
			navy += 1
			if s.alert and s.node.position.distance_to(player.position)<75:
				pursuing += 1
		else:
			merchants += 1
	if pursuing>0:
		quiet = 0
	else:
		quiet += dt
		if quiet>7:
			heat = maxf(0,heat-dt*.28)
	spawn_timer += dt
	if spawn_timer<4:
		return
	spawn_timer = 0
	if merchants<9:
		var a = rng.randf_range(0,TAU)
		spawn_ship("merchant",Vector3(cos(a)*145,0,sin(a)*145))
	if heat<=0:
		for i in range(ships.size()-1,-1,-1):
			if ships[i].kind=="navy":
				ships[i].node.queue_free()
				ships.remove_at(i)
		return
	if navy<ceili(heat) and quiet<7:
		var a = rng.randf_range(0,TAU)
		var p = player.position+Vector3(cos(a)*68,0,sin(a)*68)
		if p.length()>LIMIT-10:
			p = p.normalized()*(LIMIT-10)
		spawn_ship("navy",p,ceili(heat))
		announce("Royal Navy reinforcements — wanted %d/6" % ceili(heat))
