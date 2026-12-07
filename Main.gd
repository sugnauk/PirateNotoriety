extends Node3D

const LIMIT = 440.0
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
var islands: Array = []
var harbours: Array = []
var reefs: Array = []
var fogs: Array = []
var storms: Array = []
var wind_angle = 0.8
var weather: Environment
var world_sun: DirectionalLight3D
var chart: Control
var chart_open = true
var key_latch: Dictionary = {}
var ammo_chain = false
var sail_health = 100.0
var disguised = false
var surrender_time = 0.0
var surrender_used = false
var class_id = 0
var reputation = 0
var ram_cooldown = 0.0
var patrol_timer = 0.0
var fort_cool = 0.0
var rain_nodes: Array = []
var last_terrain = ""
var ship_label_timer = 0.0
var ship_classes = [
	{"name":"Sloop","speed":19.0,"turn":1.5,"hull":85.0,"draft":0,"guns":2,"capacity":200,"scale":0.85},
	{"name":"Brig","speed":17.5,"turn":1.15,"hull":110.0,"draft":1,"guns":3,"capacity":350,"scale":1.0},
	{"name":"Frigate","speed":16.0,"turn":0.85,"hull":155.0,"draft":2,"guns":4,"capacity":500,"scale":1.2},
	{"name":"Galleon","speed":13.5,"turn":0.65,"hull":210.0,"draft":3,"guns":5,"capacity":800,"scale":1.42}
]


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
	make_chart()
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
	weather = env
	world.add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25,-45,0)
	sun.light_color = Color("ffd0a2")
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	world.add_child(sun)
	world_sun = sun
	var plane = PlaneMesh.new()
	plane.size = Vector2(1800,1800)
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
	build_archipelago()
	build_rain()
	cam = Camera3D.new()
	cam.fov = 66
	cam.far = 1000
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
		var canvas = block(body,Vector3(0,2.65,z-.12),Vector3(2.25,1.9,.15),sail)
		canvas.add_to_group("rigging")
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
	class_id = 0
	player = make_ship("player",Vector3(0,0,-16))
	configure_class_visual(player,class_id)
	hull = ship_classes[class_id].hull
	sail_health = 100.0
	disguised = false
	surrender_time = 0.0
	surrender_used = false
	ammo_chain = false
	reputation = 0
	ram_cooldown = 0.0
	patrol_timer = 0.0
	fort_cool = 0.0
	last_terrain = ""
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
	for i in range(10):
		spawn_ship("merchant",random_sea_point())
	for i in range(3):
		spawn_ship("patrol",random_sea_point(),2)
	for i in range(3):
		spawn_ship("pirate",random_sea_point(),2)
	spawn_ship("treasure",Vector3(-240,0,-100),3)
	announce("Raid merchants. Use the chart to plan an escape.")

func spawn_ship(kind: String,p: Vector3,tier: int = 1):
	if not sea_clear(p,4):
		p = random_sea_point()
	var visual = "navy" if kind in ["navy","patrol"] else ("player" if kind=="pirate" else "merchant")
	var n = make_ship(visual,p)
	var cls = clampi(tier-1,0,3) if kind in ["navy","patrol","treasure"] else rng.randi_range(0,1)
	configure_class_visual(n,cls)
	n.rotation.y = rng.randf_range(0,TAU)
	var destination = harbours[rng.randi_range(0,harbours.size()-1)].pos
	var hp = 48.0 if kind=="merchant" else (145.0 if kind=="treasure" else 50.0+10*tier)
	if kind=="treasure":
		block(n,Vector3(0,1.7,2.3),Vector3(1.8,.7,1.3),Color("e2bd4d"))
	var label = Label3D.new()
	n.add_child(label)
	label.position = Vector3(0,5.8,0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .024
	label.font_size = 46
	label.outline_size = 9
	label.modulate = Color("f8ddaa")
	label.text = kind.capitalize()+" | "+ship_classes[cls].name
	ships.append({"label":label,"node":n,"kind":kind,"tier":tier,"class_id":cls,"hp":hp,"max_hp":hp,"sails":100.0,"cool":rng.randf_range(1.0,3.0),"dest":destination,"alert":false,"memory":0.0,"last_seen":p,"target":null,"distress":false,"surrendered":false})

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
	shots.append({"node":b,"dir":dir,"hostile":hostile,"life":1.7,"chain":ammo_chain and n==player,"source":n,"faction": "player" if n==player else ("navy" if hostile else "neutral"),"target":null})
	burst(p,Color("f4c06c"),3)

func broadside(index: int):
	if reload[index] > 0:
		return
	var side = -1.0 if index == 0 else 1.0
	var dir = player.global_transform.basis.x.normalized()*side
	var guns = int(ship_classes[class_id].guns)
	for i in range(guns):
		var z = lerpf(-1.2,1.2,float(i)/maxf(1,guns-1))
		fire(player,dir.rotated(Vector3.UP,rng.randf_range(-.045,.045)),false,forward(player)*z)
	reload[index] = 1.6+class_id*.25
	disguised = false
	surrender_time = 0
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
	update_weather(dt)
	handle_tactics(dt)
	update_fort(dt)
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
	var spec = ship_classes[class_id]
	var wind = Vector3(sin(wind_angle),0,cos(wind_angle))
	var wind_factor = .77+.23*forward(player).dot(wind)
	var cargo_factor = 1.0-.20*clampf(float(cargo)/spec.capacity,0,1)
	var target_speed = throttle*spec.speed*wind_factor*cargo_factor*(.4+.6*sail_health/100.0)
	if in_zone(player.position,storms):
		target_speed *= .78
	player.rotation.y += steer*dt*spec.turn*(.25+.8*(1.0-throttle*.55))*(.35+.65*clampf(speed/4,0,1))
	speed = move_toward(speed,target_speed,dt*(4.5 if target_speed>speed else 6.0))
	var previous = player.position
	player.position += forward(player)*speed*dt
	if player.position.length()>LIMIT:
		player.position = player.position.normalized()*LIMIT
		speed *= .8
	if not sea_clear(player.position,2.2):
		player.position = previous
		hull -= speed*.12*dt
		speed *= .55
	if in_zone(player.position,reefs):
		if spec.draft>0:
			hull -= dt*(1.0+spec.draft*1.5)*maxf(.2,throttle)
			speed *= 1.0-dt*.45
		else:
			speed *= 1.0-dt*.12
	handle_rams(dt)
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
		var port = nearest_harbour(player.position)
		if player.position.distance_to(port.pos)<12 and speed<4 and (quiet>5 or heat<=0) and (port.kind!="navy" or heat<=0):
			bank += cargo
			record = maxi(record,bank)
			cargo = 0
			hull = ship_classes[class_id].hull
			sail_health = 100
			show_rig_damage(player,sail_health)
			heat = 0
			disguised = false
			surrender_used = false
			announce(port.name+" — banked, repaired. 1–4 change ship class")
			sound("coin")
		else:
			announce("Dock at a gold ring at low speed, away from pursuers.")
	old_dock = dock
	shake = move_toward(shake,0,dt*1.4)
	var desired = player.position-forward(player)*19+Vector3(0,11,0)
	cam.position = cam.position.lerp(desired,1-exp(-dt*6))
	cam.look_at(player.position+forward(player)*5+Vector3(0,1.4+sin(clock*70)*shake,0))
	var port = nearest_harbour(player.position)
	var to_port = port.pos-player.position
	var angle = wrapf(rad_to_deg(atan2(-to_port.x,-to_port.z)-player.rotation.y),-180,180)
	var direction = "AHEAD" if absf(angle)<25 else ("BEHIND" if absf(angle)>145 else ("LEFT" if angle>0 else "RIGHT"))
	var stars = ""
	for i in range(6):
		stars += "*" if i<ceili(heat) else "-"
	var terrain = "Open water"
	if in_zone(player.position,reefs):
		terrain = "SHALLOWS"
	elif in_zone(player.position,fogs):
		terrain = "FOG — concealed"
	elif in_zone(player.position,storms):
		terrain = "STORM — reduced visibility"
	var status = "CLEAR" if heat<=0 else ("SEARCHING" if quiet>0 else "PURSUIT")
	if disguised:
		status = "FALSE COLOURS"
	if surrender_time>0:
		status = "FALSE SURRENDER"
	hud.text = "PIRATE NOTORIETY | %s\nHull %d/%d  Rig %d%%  Sail %d%%\nCargo %dg/%dg  Bank %dg  Fame %d\nWanted %s  %s\n%s | %s %dm %s\nWind %s  Ammo %s\nQ %s   E %s" % [spec.name,maxi(0,int(hull)),int(spec.hull),int(sail_health),int(throttle*100),cargo,int(spec.capacity),bank,reputation,stars,status,terrain,port.name,int(to_port.length()),direction,wind_bearing(),"CHAIN" if ammo_chain else "ROUND","READY" if reload[0]<=0 else "%.1fs"%reload[0],"READY" if reload[1]<=0 else "%.1fs"%reload[1]]
	help.text = "W/S sails · A/D steer · Q/E fire · X ammo · G jettison · C false colours · V surrender · B board · F dock\nM chart · 1–4 ship class (safe port) · R restart"
	if chart_open:
		chart.queue_redraw()

	if hull<=0:
		dead = true
		notice.text = "SUNK — %dg banked / %dg lost\nPress R for a new voyage" % [bank,cargo]
		help.text = "Session record: %dg banked" % record

func update_ships(dt: float):
	for s in ships:
		var n: Node3D = s.node
		var toward = player.position-n.position
		var dist = toward.length()
		var naval = s.kind in ["navy","patrol"]
		var hostile = naval and heat>0
		var visible = dist<95 and can_see(n.position,player.position)
		s.label.visible = dist<95
		s.label.text = "%s | %s\n%d%% hull%s" % [s.kind.capitalize(),ship_classes[s.class_id].name,int(100*s.hp/s.max_hp)," | SURRENDERED" if s.surrendered else ""]
		if s.surrendered:
			s.label.modulate = Color("f5efc5")
		elif naval:
			s.label.modulate = Color("f17b68") if s.alert else Color("b9d5f4")
		elif s.kind=="treasure":
			s.label.modulate = Color("ffd454")
		if disguised and dist>20:
			visible = false
		var dest: Vector3 = s.dest
		var velocity = 7.0
		if hostile and visible and surrender_time<=0:
			s.alert = true
			s.memory = 9.0
			s.last_seen = player.position
		else:
			s.memory = maxf(0,s.memory-dt)
			if s.memory<=0 or heat<=0:
				s.alert = false
		if s.alert and hostile:
			dest = player.position if visible else s.last_seen
			velocity = 11.5+s.tier*.8
			if dist<12 and visible:
				velocity = 4.0
			s.cool -= dt
			if visible and dist<39 and s.cool<=0 and surrender_time<=0:
				fire(n,(toward+forward(player)*speed*.3).normalized(),true)
				s.cool = maxf(1.4,3.7-s.tier*.28)
				if s.tier>=4 and rng.randf()<.25:
					shots.back().chain = true
		elif s.kind in ["merchant","treasure"] and (s.hp<s.max_hp or (reputation>=30 and dist<24 and not disguised)):
			dest = n.position-toward.normalized()*65
			velocity = 11.0
			if not s.distress:
				s.distress = true
				heat = minf(6,heat+.45)
				announce("Distress signal — naval patrols alerted")
			if s.hp<s.max_hp*.30 or s.sails<20 or (s.kind=="merchant" and reputation>=30 and dist<24):
				s.surrendered = true
				velocity = 1.0
		else:
			var victim = faction_target(s)
			if victim!=null:
				dest = victim.node.position
				velocity = 10.0
				s.cool -= dt
				if n.position.distance_to(dest)<34 and s.cool<=0 and can_see(n.position,dest):
					fire(n,(dest-n.position).normalized(),false)
					shots.back().faction = "npc"
					shots.back().target = victim.node
					shots.back().chain = false
					s.cool = 3.0
			elif n.position.distance_to(dest)<16:
				s.dest = harbours[rng.randi_range(0,harbours.size()-1)].pos if s.kind in ["merchant","treasure"] else random_sea_point()
				dest = s.dest
		if s.kind=="patrol" and not s.alert:
			for escort in ships:
				if escort.kind=="treasure" and escort.node.position.distance_to(n.position)<100:
					dest = escort.node.position+Vector3(9,0,9)
					break
		if s.surrendered:
			velocity = 1.0
		velocity *= .35+.65*s.sails/100.0
		var wind = Vector3(sin(wind_angle),0,cos(wind_angle))
		velocity *= .84+.16*forward(n).dot(wind)
		if in_zone(n.position,storms):
			velocity *= .75
		var draft = int(ship_classes[s.class_id].draft)
		var heading = safe_heading(n.position,dest,n.rotation.y,draft)
		n.rotation.y = lerp_angle(n.rotation.y,heading,minf(1,dt*(1.6-.2*s.class_id)))
		var next = n.position+forward(n)*velocity*dt
		if sea_clear(next,2.3) and (draft==0 or not in_zone(next,reefs)):
			n.position = next
		if n.position.length()>LIMIT:
			n.position = n.position.normalized()*LIMIT
			s.dest = random_sea_point()
		for other in ships:
			if other.node==n:
				continue
			var d = n.position-other.node.position
			if d.length()<4 and d.length()>.01:
				var push = n.position+d.normalized()*dt*3
				if sea_clear(push,2.2):
					n.position = push

func update_shots(dt: float):
	for i in range(shots.size()-1,-1,-1):
		var b = shots[i]
		b.life -= dt
		b.node.position += b.dir*42.0*dt
		var hit = not sea_clear(b.node.position,0)
		if not hit and b.hostile:
			if b.node.position.distance_to(player.position+Vector3(0,.9,0))<2.15*ship_classes[class_id].scale:
				hull -= 4 if b.chain else 9
				if b.chain:
					sail_health = maxf(15,sail_health-13)
					show_rig_damage(player,sail_health)
				shake = .35
				hit = true
		elif not hit:
			for j in range(ships.size()-1,-1,-1):
				var s = ships[j]
				if s.node==b.source:
					continue
				if b.faction=="npc" and s.node!=b.target:
					continue
				if b.node.position.distance_to(s.node.position+Vector3(0,.9,0))<2.25*ship_classes[s.class_id].scale:
					s.hp -= 8 if b.chain else 24
					if b.chain:
						s.sails = maxf(10,s.sails-28)
						show_rig_damage(s.node,s.sails)
					if b.faction=="player":
						heat = minf(6,heat+.35)
						quiet = 0
						reputation += 1
					hit = true
					if s.hp<=0:
						sink_ship(j,b.faction=="player")
					break
		if hit:
			sound("hit")
			burst(b.node.position,Color("e3b879"),8)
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
		var take = c.node.position.distance_to(player.position)<4.5 and cargo<ship_classes[class_id].capacity
		if take:
			var collected = mini(c.value,int(ship_classes[class_id].capacity)-cargo)
			cargo += collected
			c.value -= collected
			announce("+%dg cargo — bank it at harbour" % collected)
			sound("coin")
		if c.value<=0 or c.life<=0:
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
	var pirates = 0
	var patrols = 0
	var treasures = 0
	for s in ships:
		match s.kind:
			"navy":
				navy += 1
			"patrol":
				patrols += 1
			"pirate":
				pirates += 1
			"treasure":
				treasures += 1
			"merchant":
				merchants += 1
		if s.kind in ["navy","patrol"] and s.alert and can_see(s.node.position,player.position) and s.node.position.distance_to(player.position)<95 and not disguised:
			pursuing += 1
	if pursuing>0 and surrender_time<=0:
		quiet = 0
	else:
		quiet += dt
		if quiet>5:
			heat = maxf(0,heat-dt*(.44 if in_zone(player.position,fogs) else .22))
	spawn_timer += dt
	patrol_timer += dt
	if spawn_timer<4:
		return
	spawn_timer = 0
	if merchants<10:
		spawn_ship("merchant",random_sea_point())
	if pirates<3:
		spawn_ship("pirate",random_sea_point(),2)
	if patrols<3:
		spawn_ship("patrol",random_sea_point(),2)
	if treasures==0 and patrol_timer>75:
		spawn_ship("treasure",random_sea_point(),3)
		patrol_timer = 0
		announce("Rumour: a treasure galleon has entered the archipelago")
	if heat<=0:
		for i in range(ships.size()-1,-1,-1):
			if ships[i].kind=="navy":
				ships[i].node.queue_free()
				ships.remove_at(i)
		return
	if navy<ceili(heat) and quiet<7:
		var a = rng.randf_range(0,TAU)
		var p = player.position+Vector3(cos(a)*75,0,sin(a)*75)
		if p.length()>LIMIT-10:
			p = p.normalized()*(LIMIT-10)
		spawn_ship("navy",p,ceili(heat))
		announce("Royal Navy reinforcements — wanted %d/6" % ceili(heat))


func build_archipelago():
	islands.append({"pos":Vector3(0,0,23),"r":12.0})
	harbours.append({"pos":Vector3.ZERO,"name":"Freeport","kind":"trade"})
	add_island(Vector3(-145,0,-100),35.0,"Smuggler's Cove","cove",Vector3(-101,0,-100))
	add_island(Vector3(110,0,-120),39.0,"Royal Fortress","navy",Vector3(110,0,-72))
	add_island(Vector3(190,0,105),43.0,"Blackflag Haven","pirate",Vector3(137,0,105))
	add_island(Vector3(-190,0,140),37.0,"East India Port","trade",Vector3(-145,0,140))
	add_island(Vector3(-45,0,-210),25.0,"Needle Island","",Vector3.ZERO)
	add_island(Vector3(23,0,-218),29.0,"Twin Rock","",Vector3.ZERO)
	add_island(Vector3(53,0,145),24.0,"Crow Island","",Vector3.ZERO)
	add_island(Vector3(90,0,197),23.0,"Skull Island","",Vector3.ZERO)
	add_island(Vector3(-260,0,-190),28.0,"West Rock","",Vector3.ZERO)
	add_island(Vector3(280,0,-65),35.0,"Windward Isle","",Vector3.ZERO)
	add_zone(reefs,Vector3(-11,0,-214),17.0,Color(.25,.83,.74,.45),"Needle Strait")
	add_zone(reefs,Vector3(74,0,171),20.0,Color(.25,.83,.74,.45),"Skull Passage")
	add_zone(reefs,Vector3(-245,0,80),32.0,Color(.25,.83,.74,.45),"Coral Bank")
	add_zone(fogs,Vector3(-80,0,70),47.0,Color(.74,.83,.85,.26),"Grey Mist")
	add_zone(fogs,Vector3(195,0,-225),53.0,Color(.74,.83,.85,.26),"Ghost Waters")
	add_zone(storms,Vector3(70,0,285),65.0,Color(.26,.34,.48,.32),"Squall")
	add_zone(storms,Vector3(-270,0,-40),54.0,Color(.26,.34,.48,.32),"Tempest")
	for i in range(8):
		var a = TAU*i/8.0
		var p = Vector3(110+cos(a)*22,5,-120+sin(a)*22)
		block(world,p,Vector3(5,6,5),Color("958476"))
		block(world,p+Vector3(0,3.3,0),Vector3(6,1.2,6),Color("aa5847"))

func add_island(p: Vector3,r: float,title: String,kind: String,dock: Vector3):
	islands.append({"pos":p,"r":r})
	pole(world,p+Vector3(0,-1.6,0),r*.93,r*1.05,4.0,Color("c6a87b"))
	pole(world,p+Vector3(0,1.0,0),r*.70,r*.89,2.5,Color("667b52"))
	for i in range(13):
		var a = rng.randf_range(0,TAU)
		var spot = p+Vector3(cos(a),0,sin(a))*rng.randf_range(3,r*.65)
		var h = rng.randf_range(2.5,5.0)
		pole(world,spot+Vector3(0,2.0+h*.5,0),.24,.37,h,Color("705037"))
		pole(world,spot+Vector3(0,2+h,0),.15,2.2,2.4,Color("446a43"))
	if kind!="":
		harbours.append({"pos":dock,"name":title,"kind":kind})
		var heading = (dock-p).normalized()
		var pier = block(world,p+heading*(r-2)+Vector3(0,.6,0),Vector3(5,.7,15),Color("976d45"))
		pier.rotation.y = atan2(heading.x,heading.z)
		for i in range(24):
			var a = TAU*i/24.0
			block(world,dock+Vector3(cos(a)*11,.2,sin(a)*11),Vector3(1,.16,1),Color("e9cb71"))
		for i in range(4):
			var q = p+heading*(r*.60)+Vector3(-heading.z,0,heading.x)*(i-1.5)*6
			block(world,q+Vector3(0,3,0),Vector3(4.5,4.5,5),Color("dbbf8c"))
			block(world,q+Vector3(0,5.6,0),Vector3(5.2,.7,5.6),Color("a65338"))
	var sign = Label3D.new()
	world.add_child(sign)
	sign.position = p+Vector3(0,10,0)
	sign.text = title
	sign.font_size = 64
	sign.pixel_size = .035
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color("fff0cd")
	sign.outline_size = 12

func add_zone(group: Array,p: Vector3,r: float,col: Color,title: String):
	var mesh = CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = .06
	mesh.radial_segments = 32
	var n = mesh_at(world,mesh,p+Vector3(0,.25,0),col)
	var mat = n.material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.append({"pos":p,"base":p,"r":r,"node":n,"name":title})
	if group==reefs:
		for i in range(9):
			var a = TAU*i/9.0
			var rock = p+Vector3(cos(a),0,sin(a))*r*.84
			pole(world,rock,.2,1.4,1.8,Color("a7b6a3"))

func sea_clear(p: Vector3,margin: float) -> bool:
	for island in islands:
		var center: Vector3 = island.pos
		if Vector2(p.x-center.x,p.z-center.z).length()<island.r+margin:
			return false
	return true

func in_zone(p: Vector3,zones: Array) -> bool:
	for zone in zones:
		if Vector2(p.x-zone.pos.x,p.z-zone.pos.z).length()<zone.r:
			return true
	return false

func can_see(a: Vector3,b: Vector3) -> bool:
	var distance = a.distance_to(b)
	if (in_zone(a,fogs) or in_zone(b,fogs)) and distance>16:
		return false
	if (in_zone(a,storms) or in_zone(b,storms)) and distance>35:
		return false
	for island in islands:
		var p = Vector2(island.pos.x,island.pos.z)
		var aa = Vector2(a.x,a.z)
		var bb = Vector2(b.x,b.z)
		var closest = Geometry2D.get_closest_point_to_segment(p,aa,bb)
		if closest.distance_to(p)<island.r:
			return false
	return true

func random_sea_point() -> Vector3:
	for i in range(80):
		var a = rng.randf_range(0,TAU)
		var p = Vector3(cos(a),0,sin(a))*rng.randf_range(45,LIMIT-20)
		if sea_clear(p,6) and not in_zone(p,reefs):
			return p
	return Vector3(0,0,-45)

func nearest_harbour(p: Vector3) -> Dictionary:
	var best: Dictionary = harbours[0]
	for port in harbours:
		if p.distance_to(port.pos)<p.distance_to(best.pos):
			best = port
	return best

func safe_heading(p: Vector3,dest: Vector3,current: float,draft: int) -> float:
	var delta = dest-p
	if delta.length()<1:
		return current
	var desired = atan2(-delta.x,-delta.z)
	var best = current
	var score = -INF
	for offset in [0.0,.35,-.35,.7,-.7,1.1,-1.1,1.57,-1.57,2.2,-2.2,PI]:
		var a = desired+offset
		var dir = Vector3(-sin(a),0,-cos(a))
		var clearance = 0.0
		for length in [3.0,8.0,14.0,22.0,32.0]:
			var q = p+dir*length
			if not sea_clear(q,3.0) or q.length()>LIMIT-3 or (draft>0 and in_zone(q,reefs)):
				break
			clearance = length
		var value = clearance-absf(offset)*6.0-absf(wrapf(a-current,-PI,PI))*2.0
		if value>score:
			score = value
			best = a
	return best

func faction_target(s: Dictionary):
	if s.kind not in ["pirate","patrol"]:
		return null
	var best = null
	var dist = 65.0
	for other in ships:
		if other.node==s.node:
			continue
		var enemy = other.kind in ["merchant","treasure"] if s.kind=="pirate" else other.kind=="pirate"
		var d = other.node.position.distance_to(s.node.position)
		if enemy and d<dist and can_see(s.node.position,other.node.position):
			best = other
			dist = d
	return best

func sink_ship(index: int,by_player: bool):
	var s = ships[index]
	var p: Vector3 = s.node.position
	burst(p,Color("b98a50"),18)
	var value = rng.randi_range(45,90)
	if s.kind=="treasure":
		value = rng.randi_range(350,650)
	elif s.kind in ["navy","patrol","pirate"]:
		value = rng.randi_range(90,150)
	drop_crate(p,value)
	if by_player:
		heat = minf(6,heat+1)
		reputation += 5
		quiet = 0
		announce("Ship sunk — collect the floating cargo!")
	s.node.queue_free()
	ships.remove_at(index)

func just_pressed(k: Key) -> bool:
	var down = pressed(k)
	var previous = key_latch.get(k,false)
	key_latch[k] = down
	return down and not previous

func handle_tactics(dt: float):
	if just_pressed(KEY_X):
		ammo_chain = not ammo_chain
		announce("Chain shot — damage rigging" if ammo_chain else "Round shot — damage hulls")
	if just_pressed(KEY_G) and cargo>0:
		var amount = mini(cargo,75)
		cargo -= amount
		drop_crate(player.position-forward(player)*8,amount)
		announce("Jettisoned %dg to lighten your ship" % amount)
	if just_pressed(KEY_C):
		if disguised:
			disguised = false
		elif quiet>6 and heat<=2:
			disguised = true
			announce("False colours raised — avoid close inspection")
		else:
			announce("Break pursuit before raising false colours")
	if disguised:
		for s in ships:
			if s.kind in ["navy","patrol"] and s.node.position.distance_to(player.position)<20 and can_see(s.node.position,player.position):
				disguised = false
				heat = maxf(1,heat)
				quiet = 0
				announce("False colours exposed!")
				break
	if just_pressed(KEY_V):
		if heat>0 and not surrender_used and throttle<.3:
			surrender_time = 5
			surrender_used = true
			announce("False surrender — five seconds before they resume pursuit")
		else:
			announce("Reduce sails first. Surrender works once per harbour visit.")
	if surrender_time>0:
		surrender_time = maxf(0,surrender_time-dt)
		if throttle>.45:
			surrender_time = 0
			heat = minf(6,heat+.5)
			quiet = 0
	if just_pressed(KEY_B):
		var boarded = false
		for i in range(ships.size()-1,-1,-1):
			var s = ships[i]
			if s.node.position.distance_to(player.position)<7 and s.surrendered and speed<5:
				var value = 300 if s.kind=="treasure" else 90
				var space = int(ship_classes[class_id].capacity)-cargo
				var take = mini(value,space)
				cargo += take
				if value>take:
					drop_crate(s.node.position,value-take)
				s.node.queue_free()
				ships.remove_at(i)
				heat = minf(6,heat+1.1)
				quiet = 0
				reputation += 7
				announce("Captured cargo: +%dg" % take)
				sound("coin")
				boarded = true
				break
		if not boarded:
			announce("Slow down beside a surrendered vessel to board")
	if just_pressed(KEY_M):
		chart_open = not chart_open
		chart.visible = chart_open
	for i in range(4):
		if just_pressed([KEY_1,KEY_2,KEY_3,KEY_4][i]):
			var port = nearest_harbour(player.position)
			if player.position.distance_to(port.pos)<12 and speed<4 and heat<=0 and cargo==0:
				class_id = i
				var old_heading = player.rotation.y
				var position_before = player.position
				player.queue_free()
				player = make_ship("player",position_before)
				player.rotation.y = old_heading
				configure_class_visual(player,i)
				hull = ship_classes[i].hull
				sail_health = 100
				show_rig_damage(player,sail_health)
				announce("Commanding a "+ship_classes[i].name)
			else:
				announce("Change class at a safe harbour with empty cargo")

func handle_rams(dt: float):
	ram_cooldown = maxf(0,ram_cooldown-dt)
	if ram_cooldown>0 or speed<5:
		return
	for i in range(ships.size()-1,-1,-1):
		var s = ships[i]
		var d = s.node.position-player.position
		if d.length()<3.5 and forward(player).dot(d.normalized())>.45:
			s.hp -= speed*2.3
			hull -= speed*.65
			heat = minf(6,heat+.6)
			quiet = 0
			ram_cooldown = 2.0
			shake = .5
			speed *= .45
			sound("hit")
			burst(s.node.position,Color("b98a50"),12)
			if s.hp<=0:
				sink_ship(i,true)
			else:
				announce("Ram impact — both hulls damaged")
			break

func update_weather(dt: float):
	wind_angle = fposmod(wind_angle+dt*.013,TAU)
	for i in range(fogs.size()):
		var z = fogs[i]
		z.pos = z.base+Vector3(sin(clock*.025+i)*24,0,cos(clock*.021+i)*21)
		z.node.position = z.pos+Vector3(0,.25,0)
	for i in range(storms.size()):
		var z = storms[i]
		z.pos = z.base+Vector3(sin(clock*.014+i)*37,0,cos(clock*.017+i)*30)
		z.node.position = z.pos+Vector3(0,.25,0)
	var dark = in_zone(player.position,storms)
	var mist = in_zone(player.position,fogs)
	weather.background_color = weather.background_color.lerp(Color("52667c") if dark else (Color("a4b4be") if mist else Color("e2bba0")),dt*.8)
	world_sun.light_energy = lerpf(world_sun.light_energy,.55 if dark else (0.85 if mist else 1.45),dt*.8)
	weather.fog_density = lerpf(weather.fog_density,.035 if mist else (.015 if dark else .0025),dt*.8)
	weather.fog_light_color = weather.background_color
	for drop in rain_nodes:
		drop.visible = dark
		if dark:
			drop.position += Vector3(-dt*5,-dt*26,dt*2)
			var offset = drop.position-player.position
			if offset.y<0 or absf(offset.x)>22 or absf(offset.z)>22:
				drop.position = player.position+Vector3(rng.randf_range(-19,19),rng.randf_range(10,18),rng.randf_range(-19,19))
	var terrain = "storm" if dark else ("fog" if mist else ("reef" if in_zone(player.position,reefs) else "open"))
	if terrain!=last_terrain:
		last_terrain = terrain
		if terrain=="storm":
			announce("Squall — reduced visibility and sailing speed")
		elif terrain=="fog":
			announce("Fog bank — conceal yourself from the Navy")
		elif terrain=="reef":
			announce("Shallow waters — deep-draught vessels risk damage")

func wind_bearing() -> String:
	return ["S","SW","W","NW","N","NE","E","SE"][posmod(int(round(wind_angle/(PI/4))),8)]

func make_chart():
	var layer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	chart = Control.new()
	layer.add_child(chart)
	chart.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	chart.offset_left = -265
	chart.offset_right = -15
	chart.offset_top = 16
	chart.offset_bottom = 266
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.draw.connect(draw_chart)

func map_point(p: Vector3) -> Vector2:
	return Vector2(125,125)+Vector2(p.x,p.z)*(112.0/LIMIT)

func draw_chart():
	chart.draw_rect(Rect2(0,0,250,250),Color(.04,.11,.16,.88))
	chart.draw_arc(Vector2(125,125),112,0,TAU,64,Color("a9c2bb"),1,true)
	for z in reefs:
		chart.draw_circle(map_point(z.pos),z.r*112/LIMIT,Color("54a99b"))
	for z in fogs:
		chart.draw_circle(map_point(z.pos),z.r*112/LIMIT,Color(.65,.75,.8,.5))
	for z in storms:
		chart.draw_circle(map_point(z.pos),z.r*112/LIMIT,Color(.36,.43,.62,.8))
	for island in islands:
		chart.draw_circle(map_point(island.pos),island.r*112/LIMIT,Color("b9a577"))
	for port in harbours:
		chart.draw_circle(map_point(port.pos),3.5,Color("f7d36a"))
	for s in ships:
		var color = Color("eee0b4")
		if s.kind in ["navy","patrol"]:
			color = Color("f06959") if s.alert else Color("7ba6e0")
		elif s.kind=="pirate":
			color = Color("c58de2")
		elif s.kind=="treasure":
			color = Color("ffcf43")
		chart.draw_circle(map_point(s.node.position),2.6,color)
	if is_instance_valid(player):
		var p = map_point(player.position)
		var dir = forward(player)
		chart.draw_circle(p,4,Color.WHITE)
		chart.draw_line(p,p+Vector2(dir.x,dir.z)*10,Color.WHITE,2,true)
	chart.draw_string(ThemeDB.fallback_font,Vector2(7,13),"CHART / M",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
	chart.draw_string(ThemeDB.fallback_font,Vector2(7,244),"Gold: ports  Red: pursuit  Purple: pirates",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)

func show_rig_damage(n: Node3D,health: float):
	for item in n.get_child(0).get_children():
		if item.is_in_group("rigging"):
			item.scale.y = maxf(.12,health/100.0)

func configure_class_visual(n: Node3D,cls: int):
	n.scale = Vector3.ONE*ship_classes[cls].scale
	var body = n.get_child(0)
	if cls==0:
		body.scale.z = .85
	elif cls>=2:
		body.scale.z = 1.15
		var mast = pole(body,Vector3(0,2.4,2.35),.10,.15,4.0,Color("65462e"))
		var sail = block(body,Vector3(0,2.55,2.24),Vector3(2.0,1.7,.13),Color("d3c6a7"))
		sail.add_to_group("rigging")
		for side in [-1,1]:
			for z in [-1.55,1.55]:
				var cannon = pole(body,Vector3(side*1.25,.88,z),.13,.17,.75,Color("32383a"))
				cannon.rotation.z = PI/2
	if cls==3:
		block(body,Vector3(0,1.7,2.05),Vector3(2.15,1.2,1.7),Color("9d7952"))
		block(body,Vector3(0,2.35,2.05),Vector3(2.4,.22,1.9),Color("644432"))

func build_rain():
	for i in range(90):
		var n = block(world,Vector3(0,-10,0),Vector3(.035,.85,.035),Color("b2c7d8"))
		n.rotation.z = -.2
		n.visible = false
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rain_nodes.append(n)

func update_fort(dt: float):
	fort_cool = maxf(0,fort_cool-dt)
	var fort = Vector3(110,0,-120)
	if player.position.distance_to(fort)<85 and heat>=1 and not disguised and fort_cool<=0:
		var launch = fort+(player.position-fort).normalized()*42+Vector3(0,1.1,0)
		var aim = (player.position+forward(player)*speed*.35+Vector3(0,.9,0)-launch).normalized()
		var m = SphereMesh.new()
		m.radius = .25
		m.height = .5
		var b = mesh_at(world,m,launch,Color("ff9860"))
		shots.append({"node":b,"dir":aim,"hostile":true,"life":1.7,"chain":false,"source":null,"faction":"navy","target":null})
		burst(launch,Color("f4c06c"),5)
		fort_cool = 4.5
		announce("Royal Fortress firing — leave the coastal battery's range")
