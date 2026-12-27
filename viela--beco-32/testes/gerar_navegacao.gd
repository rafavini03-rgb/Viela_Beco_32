extends SceneTree
## Refaz a malha de navegacao de um mapa. Rode depois de mudar o modelo:
##   godot --headless --path viela--beco-32 -s testes/gerar_navegacao.gd


func _initialize() -> void:
	var raiz := Node3D.new()
	root.add_child(raiz)
	raiz.add_child((load("res://mapas/beco/beco.glb") as PackedScene).instantiate())
	for no: Node3D in raiz.get_child(0).get_children():
		if String(no.name).begins_with("Portao_"):
			var g := StaticBody3D.new()
			var c := CollisionShape3D.new()
			c.shape = BoxShape3D.new()
			c.shape.size = Vector3(int(String(no.name).get_slice("_", 3)) / 10.0, 4, 0.16)
			g.add_child(c)
			g.transform = no.transform.translated(Vector3.UP * 2)
			raiz.add_child(g)
	await process_frame
	var m := NavigationMesh.new()
	m.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	m.cell_size = 0.15
	m.cell_height = 0.15
	m.agent_radius = 0.3
	m.agent_height = 1.8
	m.agent_max_climb = 0.3
	m.agent_max_slope = 50
	m.region_min_size = 6
	var f := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(m, f, raiz)
	NavigationServer3D.bake_from_source_geometry_data(m, f)
	print("NAVEGACAO poligonos=", m.get_polygon_count(), " erro=", ResourceSaver.save(m, "res://mapas/beco/navegacao.res"))
	quit()
