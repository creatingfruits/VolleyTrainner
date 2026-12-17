## Ajudante para montar malhas low-poly com SurfaceTool (caixas, cilindros, quads) com cor por vértice.
## Junta muitos objetos numa malha só = poucas chamadas de desenho (draw calls).
class_name MalhaCenario
extends RefCounted

var st := SurfaceTool.new()
var _vazia := true


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Quad com cantos p0..p3 em volta (qualquer sentido); a face fica virada para `normal`.
## uv0..uv3 opcionais (padrão: cantos 0..1). `cor.a` pode ser usado como dado extra pelos shaders.
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3, cor: Color,
		uvs: PackedVector2Array = PackedVector2Array()) -> void:
	if uvs.is_empty():
		uvs = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var pts := [p0, p1, p2, p3]
	var ordem := [0, 1, 2, 0, 2, 3]
	# Godot desenha a frente com giro horário visto da câmera: inverte se precisar.
	if (p1 - p0).cross(p2 - p0).dot(normal) > 0.0:
		ordem = [0, 2, 1, 0, 3, 2]
	for i: int in ordem:
		st.set_color(cor)
		st.set_normal(normal)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])
	_vazia = false


## Caixa de tamanho `tam` centrada na origem de `t` (a transformação gira e posiciona).
## Com `uv_metros`, os UVs das faces são em metros (para shaders de janelas etc.).
func caixa(t: Transform3D, tam: Vector3, cor: Color, sem_base := true, uv_metros := false) -> void:
	var h := tam * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP, tam.z, tam.y],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP, tam.z, tam.y],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP, tam.x, tam.y],
		[Vector3.FORWARD, Vector3.RIGHT, Vector3.UP, tam.x, tam.y],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, tam.x, tam.z],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, tam.x, tam.z],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		if sem_base and n == Vector3.DOWN:
			continue
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := n * absf(n.dot(h))
		var du := u * absf(u.dot(h))
		var dv := v * absf(v.dot(h))
		var uvs := PackedVector2Array()
		if uv_metros:
			var w: float = f[3]
			var a: float = f[4]
			uvs = PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, a), Vector2(0, a)])
		var nb := t.basis.orthonormalized()
		quad(t * (c - du - dv), t * (c + du - dv), t * (c + du + dv), t * (c - du + dv),
			(nb * n).normalized(), cor, uvs)


## Cilindro de `lados` faces ao longo do eixo Y local de `t`, da base (y=0) até `altura`.
func cilindro(t: Transform3D, raio: float, altura: float, cor: Color, lados := 6, tampa := true) -> void:
	var nb := t.basis.orthonormalized()
	for i in lados:
		var a0 := TAU * i / lados
		var a1 := TAU * (i + 1) / lados
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var n := (nb * ((d0 + d1) * 0.5)).normalized()
		quad(t * (d0 * raio), t * (d1 * raio), t * (d1 * raio + Vector3.UP * altura),
			t * (d0 * raio + Vector3.UP * altura), n, cor)
		if tampa:
			var topo := t * (Vector3.UP * altura)
			var p0 := t * (d0 * raio + Vector3.UP * altura)
			var p1 := t * (d1 * raio + Vector3.UP * altura)
			quad(topo, p0, p1, topo, (nb * Vector3.UP).normalized(), cor)


func vazia() -> bool:
	return _vazia


func gerar() -> ArrayMesh:
	return st.commit()
