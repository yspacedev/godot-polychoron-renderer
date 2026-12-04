class_name PolychoronBuilder

class Face:
	var vertices: Array[int] = []

# perhaps change these to packed arrays
class Polychoron4D:
	var originalVertices: Array[Vector4] = []
	var faces: Array[Face] = []
	var edges: Array[int] = []
	var meshVertices: Array[int] = []
	var triangles: Array[int] = []
	
static func extractEdges(faces: Array[Face]) -> Array[int]:
	var edgeSet: Dictionary = {}
	
	for face in faces:
		var n: int = len(face.vertices)
		for i in range(n):
			var a: int = face.vertices[i]
			var b: int = face.vertices[(i+1)%n]
			var edgePair: Vector2i = Vector2i(a,b) if (a<b) else Vector2i(b,a)
			edgeSet[edgePair] = true
		
	var edgeIndices: Array[int] = []
	edgeIndices.resize(edgeSet.size()*2)
	var idx: int = 0
	for edgePair in edgeSet.keys():
		edgeIndices[idx] = edgePair.x
		idx += 1
		edgeIndices[idx] = edgePair.y
		idx += 1
	return edgeIndices

static func triangulate(faces: Array[Face], numTriangles: int) -> Dictionary:
	#Triangulum, entangulum. Veneforis dominus ventium. Veneforis venetisarium
	#from cipher import bill
	var out: Dictionary = {}
	
	var triangles: Array[int] = []
	triangles.resize(numTriangles*3)
	var meshVertices: Array[int] = []
	meshVertices.resize(numTriangles+(2*len(faces)))
	
	var meshVertexIdx: int = 0
	var triangleIdx: int = 0
	
	for face in faces:
		var numVerts: int = len(face.vertices)
		var startVertIdx: int = meshVertexIdx
		
		meshVertices[meshVertexIdx] = face.vertices[0]
		meshVertexIdx += 1
		
		for i in range(1, numVerts-1, 1):
			meshVertices[meshVertexIdx] = face.vertices[i]
			meshVertexIdx+=1
			triangles[triangleIdx] = startVertIdx
			triangleIdx += 1
			triangles[triangleIdx] = startVertIdx + i
			triangleIdx += 1
			triangles[triangleIdx] = startVertIdx + i + 1
			triangleIdx += 1
		meshVertices[meshVertexIdx] = face.vertices[numVerts-1]
		meshVertexIdx+=1
	
	out["triangles"] = triangles
	out["meshVertices"] = meshVertices
	return out

static func parseGeometry(file: FileAccess) -> Polychoron4D:
	var content: String = file.get_as_text()
	var rawLines: PackedStringArray = content.split("\n")
	var lines: Array[String]
	for line: String in rawLines:
		if (len(line)>0 and not (line.begins_with("#") or line.begins_with("\r"))):
			lines.append(line)
	var lineIdx: int = 0
	if(lines[lineIdx] != "4OFF\r"):
		return null
	lineIdx+=1
	var counts = lines[lineIdx].split(" ")
	var vertCount = int(counts[0])
	var faceCount = int(counts[1])
	@warning_ignore("unused_variable")
	var edgeCount = int(counts[2])
	@warning_ignore("unused_variable")
	var cellCount = int(counts[3])
	lineIdx+=1
	
	var polychoron: Polychoron4D = Polychoron4D.new()
	
	polychoron.originalVertices.resize(vertCount)
	polychoron.faces.resize(faceCount)
	
	for i in range(vertCount):
		var comps = lines[lineIdx].split(' ')
		polychoron.originalVertices[i] = Vector4(
			float(comps[0]),
			float(comps[1]),
			float(comps[2]),
			float(comps[3]))
		lineIdx+=1
	var numTriangles: int = 0
	
	for i in range(faceCount):
		var comps := lines[lineIdx].split(' ')
		lineIdx+=1
		var n := int(comps[0])
		numTriangles += n-2
		var face: Face = Face.new()
		face.vertices.resize(n)
		for j in range(n):
			face.vertices[j] = int(comps[j+1])
		polychoron.faces[i] = face
	var triangulated := triangulate(polychoron.faces, numTriangles)
	polychoron.triangles = triangulated["triangles"]
	polychoron.meshVertices = triangulated["meshVertices"]
	polychoron.edges = extractEdges(polychoron.faces)
	
	print("Parsed %d vertices, %d faces" % [vertCount, faceCount])
	print("%d meshVertices, %d triangles" % [polychoron.meshVertices.size(), polychoron.triangles.size()])
	
	return polychoron
