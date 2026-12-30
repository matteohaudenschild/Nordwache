extends RefCounted
# Gleiche Kanten wie in Scheiben.gdshader. Ein Treffer oberhalb der
# abgesenkten Kante kann noch auf die geschlossene Gegenseite treffen.
# Schmale Randdreiecke und kurze Prüfsegmente in Zentimetern schneiden.
const CM=100.
var tree:=TriangleMesh.new()
var vertices:PackedVector3Array
var ids:PackedInt32Array
var kind:PackedVector2Array
var edges:PackedVector2Array

func _init(data:Array):
	vertices=data[Mesh.ARRAY_VERTEX]
	ids=data[Mesh.ARRAY_INDEX]
	kind=data[Mesh.ARRAY_TEX_UV2]
	edges=data[Mesh.ARRAY_TEX_UV]
	var pts=PackedVector3Array()
	pts.resize(ids.size())
	for i in ids.size():pts[i]=vertices[ids[i]]*CM
	tree.create_from_faces(pts)

func field(index:int,p:Vector3)->Vector2:
	var i=ids[index]
	var j=ids[index+1]
	var k=ids[index+2]
	var a=vertices[i]
	var u=vertices[j]-a
	var v=vertices[k]-a
	var axis=u.cross(v)
	var div=maxf(.00000000000001,axis.length_squared())
	var s=(p-a).cross(v).dot(axis)/div
	var t=u.cross(p-a).dot(axis)/div
	return edges[i]*(1.-s-t)+edges[j]*s+edges[k]*t

func probe(tf:Transform3D,from:Vector3,to:Vector3,paint)->Dictionary:
	var inv=tf.affine_inverse()
	var a=inv*from
	var z=inv*to
	var ray=a.direction_to(z)
	for j in 6:
		var q=tree.intersect_segment(a*CM,z*CM)
		if q.is_empty():break
		var point:Vector3=q.position/CM
		var hit={"position":tf*point,"normal":(inv.basis.transposed()*q.normal).normalized()}
		var index:int=q.face_index*3
		if not paint or kind[ids[index]].x!=27.:return hit
		var uv=field(index,point)
		var side=0 if point.x<.0 else 1
		var gap:float=paint.open[side]*uv.y
		if uv.x>=gap:
			hit["heber"]=[paint,side,uv.y,gap,point.y+uv.x-uv.y]
			return hit
		if point.distance_squared_to(z)<.000001:break
		a=point+.00061*ray
	return {}
