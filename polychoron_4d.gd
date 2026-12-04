extends Node3D
#need to find a good way to add rotation with 2 quaternions

var poly: PolychoronBuilder.Polychoron4D

@export var transformation: Projection
@export var geometry_file: String
@export var preferredMagnitude: float = 2.0
@export var edgeColor: Color = Color(0,0,0, 1)
@export var surfaceColor: Color = Color(0.841, 0.396, 0.9, 0.404)

#can probably do this in a vertex shader
#takes in non-duplicated (original) vertices and transforms them. Also works with duplicated map, but there's no reason to
func ProjectTo3D(vertices: Array[Vector4], m: Projection, offset: Vector4, cameraMepth: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.resize(vertices.size())
	for i in vertices.size():
		var v: Vector4 = m * vertices[i] + offset
		var w: float = 1/(cameraMepth - v.w)
		out[i] = Vector3(v.x * w, v.y * w, v.z * w)
	return out
	
func GetMeshVertices(vertices: Array[Vector3], vertexIndices: Array[int]) -> Array[Vector3]:
	#vertices contains the coordinates for each point in the 3D mesh that is a projection of the 4D object
	#to make normals work properly, vertices have to be duplicated according to vertexIndices
	#since vertices retains the same order as when the polychoron was parsed, the indices in vertexIndices
	#still refer to the same points
	var out: Array[Vector3] = []
	out.resize(vertexIndices.size())
	for i in vertexIndices.size():
		out[i] = vertices[vertexIndices[i]]
	return out
	
func GetMeshVertices4D(vertices: Array[Vector4], vertexIndices: Array[int]) -> Array[Vector4]:
	#vertices contains the coordinates for each point in the 3D mesh that is a projection of the 4D object
	#to make normals work properly, vertices have to be duplicated according to vertexIndices
	#since vertices retains the same order as when the polychoron was parsed, the indices in vertexIndices
	#still refer to the same points
	var out: Array[Vector4] = []
	out.resize(vertexIndices.size())
	for i in vertexIndices.size():
		out[i] = vertices[vertexIndices[i]]
	return out

func calculateNormals(triangles: Array[int], vertices: Array[Vector3]) -> Array[Vector3]:
	#here, vertices includes the duplicates since triangles contains indices
	var normals: Array[Vector3] = []
	normals.resize(vertices.size())
	
	for i in range(0, triangles.size(), 3):
		var v1: Vector3 = vertices[triangles[i]] - vertices[triangles[i+1]]
		var v2: Vector3 = vertices[triangles[i+1]] - vertices[triangles[i+2]]
		var norm: Vector3 = v1.cross(v2).normalized()
		normals[triangles[i]] = norm
		normals[triangles[i+1]] = norm
		normals[triangles[i+2]] = norm
	#take cross product of first two vectors in triangle, normalize, and apply as normal for all faces
	#slightly more efficient if normal calculation is done per-face, but that would require moving the triangulation code
	return normals

func calculateUVs(triangles: Array[int], vertices: Array[Vector3]) -> Array[Vector2]:
	var uvs: Array[Vector2] = []
	uvs.resize(vertices.size())
	
	for i in range(0, triangles.size(), 3):
		uvs[triangles[i]] = Vector2(0,0)
		uvs[triangles[i+1]] = Vector2(0,1)
		uvs[triangles[i+2]] = Vector2(1,1)
	#just give every triangle the same UVs
	#a slghtly better way would be to give every face the same UVs and account for scale,
	#but I'm not going to put anything more complicated than a solid texture on the mesh
	return uvs
	
func constructFaceMesh(verts: Array[Vector3], uvs: Array[Vector2], triangles: Array[int]) -> ArrayMesh:
	var face_mesh = ArrayMesh.new()
	var surface_array: Array = []
	surface_array.resize(Mesh.ARRAY_MAX)
	
	surface_array[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
	surface_array[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uvs)
	#surface_array[Mesh.ARRAY_NORMAL] = PackedVector3Array(norms)
	surface_array[Mesh.ARRAY_INDEX] = PackedInt32Array(triangles)
	
	face_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface_array)
	return face_mesh
	
func constructEdgeMesh(edgeIndices: Array[int], vertices: Array[Vector3]) -> ArrayMesh:
	#vertices is the original non-duplicated vertices
	var edge_mesh = ArrayMesh.new()
	var edge_array: Array = []
	edge_array.resize(Mesh.ARRAY_MAX)
	
	var edge_verts: Array[Vector3] = []
	edge_verts.resize(edgeIndices.size())
	
	for i in edgeIndices.size():
		edge_verts[i] = vertices[edgeIndices[i]]
	
	edge_array[Mesh.ARRAY_VERTEX] = PackedVector3Array(edge_verts)
	
	edge_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, edge_array)
	return edge_mesh
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#actually, this should be a node with 2 child meshes - one for the faces and the other for the wireframe
	var file = FileAccess.open(geometry_file, FileAccess.READ)
	# parse polychoron mesh
	poly = PolychoronBuilder.parseGeometry(file)
	
	var maxMag: float = 0
	for v in poly.originalVertices:
		if v.length_squared() > maxMag:
			maxMag = v.length_squared()
	
	var cameraMepth: float = (1+(1/preferredMagnitude)) * maxMag #need to implement autoMepth algorithm
	# to do vertex shader transformations, the parser should figure out everything with the duplicated vertices
	# and their indices
	# then all we need to do is to 
	
	var projected_verts: Array[Vector3] = ProjectTo3D(poly.originalVertices, transformation, Vector4(0,0,0,0), cameraMepth)
	var mesh_verts: Array[Vector3] = GetMeshVertices(projected_verts, poly.meshVertices) #do the funny duplicate mapping
	# these functions take the same input and do fundamentally the same loop, so they could be combined to reduce the number of loops
	var uvs: Array[Vector2] = calculateUVs(poly.triangles, mesh_verts)
	var face_mesh = constructFaceMesh(mesh_verts, uvs, poly.triangles)
	var edge_mesh = constructEdgeMesh(poly.edges, projected_verts)
	
	var faceMat := StandardMaterial3D.new()
	faceMat.albedo_color = surfaceColor
	faceMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faceMat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	faceMat.cull_mode = BaseMaterial3D.CULL_DISABLED
	faceMat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	faceMat.roughness = 0
	faceMat.metallic_specular = 1
	%FaceMesh.material_override = faceMat
	%FaceMesh.mesh = face_mesh
	
	var edgeMat := StandardMaterial3D.new()
	edgeMat.albedo_color = edgeColor
	%EdgeMesh.material_override = edgeMat
	%EdgeMesh.mesh = edge_mesh

	return


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
