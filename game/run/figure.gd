extends SubViewportContainer

# Simple painted white pieces, isolated from the battle camera.
func setup(rank:int, variant:int):
	custom_minimum_size = Vector2(180,138)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var world := SubViewport.new()
	world.transparent_bg = true
	world.msaa_3d = Viewport.MSAA_4X
	world.own_world_3d = true
	world.render_target_update_mode = SubViewport.UPDATE_ONCE
	world.gui_disable_input = true
	add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.75
	camera.position = Vector3(0,1.7,6)
	camera.rotation.x = -0.06
	world.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-32,0)
	light.light_energy = 1.5
	world.add_child(light)
	var piece := Node3D.new()
	world.add_child(piece)
	if rank < 0:
		piece.rotation = Vector3(0.18,-0.38,0)
		_facility(piece,variant)
		return
	piece.rotation.y = (variant%3-1)*0.27
	_part(piece,0,0.10,0,1.85,0.2,1.0)
	_part(piece,0,0.88,0,1.42,1.45,0.52)
	_part(piece,0,1.62,0,1.25,0.23,0.8)
	_part(piece,0,1.98,0,0.95,0.68,0.93)
	for sign_x in [-1,1]:
		_part(piece,sign_x*0.19,1.99,0.44,0.09,0.16,1.0,true)
		if rank > 0:
			_part(piece,sign_x*0.42,2.59,0,0.26,0.74,0.0).rotation.z = -sign_x*0.31
	_part(piece,0,2.47,0,[1.85,1.15,1.56][variant%3],0.46,0.15 if rank==0 else 0.76)
	if rank == 2: _part(piece,0,2.92,0,0.32,0.62,0.0)
	if variant==1:
		_part(piece,0.85,1.1,0,0.08,2.1,1.0)
		_part(piece,0.85,1.78,0,0.44,0.55,1.0)
	elif variant==2:
		for side in [-1,1]:
			_part(piece,side*0.76,1.24,0,0.37,1.32,0.2).rotation.z = -side*0.85

func _facility(piece:Node3D, variant:int):
	match variant:
		0:
			_block(piece,Vector3(0,0.62,0),Vector3(2.45,1.14,1.15))
			for side in [-1,1]:
				_block(piece,Vector3(side,1.76,0),Vector3(0.13,1.44,0.13))
				_block(piece,Vector3(0,2.65,side*0.5),Vector3(2.95,0.18,1.23)).rotation.x = side*0.45
			for i in 4:
				_block(piece,Vector3(i*0.7-1.05,2.18,0.99),Vector3(0.65,0.39,0.08))
		1:
			_part(piece,0,0.5,0,1.64,0.9,0.82)
			_block(piece,Vector3(0,1.05,0),Vector3(1.8,0.22,1))
			_block(piece,Vector3(0,1.38,0),Vector3(1.1,0.55,0.8))
			_block(piece,Vector3(0,1.74,0),Vector3(2.45,0.36,1.05))
			_block(piece,Vector3(-0.45,2.24,0),Vector3(0.56,0.64,0.58))
			_block(piece,Vector3(0.49,2.24,0),Vector3(1.4,0.15,0.15))
		2:
			_part(piece,0,0.83,0,1.3,0.86,1.7)
			_part(piece,0,1.31,0,2.4,0.22,1.0)
			_part(piece,0,1.43,0,1.95,0.03,1.0,true)
			for i in [-1,0,1]:
				_part(piece,i*0.42,2.08,0,0.063,1.6,1.0).rotation.z = -i*0.3
				_part(piece,i*0.55,0.26,0.35 if i else -0.54,0.27,0.49,1.0)

func _block(parent:Node, pos:Vector3, dimensions:Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.position = pos
	parent.add_child(part)
	return part

func _part(parent:Node,x:float,y:float,z:float,width:float,height:float,taper:float,dark:=false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = width*0.5
	mesh.top_radius = width*0.5*taper
	mesh.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("293131") if dark else Color("f3ecdd")
	mesh.material = mat
	part.mesh = mesh
	part.position = Vector3(x,y,z)
	parent.add_child(part)
	return part
