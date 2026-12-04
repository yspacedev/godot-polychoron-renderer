extends MeshInstance3D

@export var surfaceColor: Color = Color(0.89, 0.0, 0.89, 0.439)
func _ready() -> void:
	var faceMat := StandardMaterial3D.new()
	faceMat.albedo_color = surfaceColor
	faceMat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	faceMat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	faceMat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = faceMat
