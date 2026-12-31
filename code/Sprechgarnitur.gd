extends RefCounted

# Ansteckmikrofon in Millimetern am rechten Revers. Das Gehäuse,
# die Gummierung der Sprechtaste und das Spiralkabel teilen eine
# Oberfläche. Das Kabel endet hinter der Knopfleiste.
static var shared:ArrayMesh
const CASE=Vector3(-105.,179.,185.4)
const STATUS=3.
var mesh=SurfaceTool.new()
var paint=Color.WHITE
var type:=.0
var zone:=.0
var frame:Transform3D=Transform3D.IDENTITY

static func add(joint:BoneAttachment3D):
	if not shared:
		var builder=load("res://code/Sprechgarnitur.gd").new()
		shared=builder.build()
	var item=MeshInstance3D.new()
	item.name="Schultermikrofon"
	item.mesh=shared
	item.layers=2|128
	item.visibility_range_end=9.
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=shared.surface_get_material(0).duplicate()
	item.material_override=material
	joint.add_child(item)
	return material

func vertex(p:Vector3,n:Vector3):
	mesh.set_normal((frame.basis*n).normalized())
	mesh.set_color(paint)
	mesh.set_uv(Vector2((p.x+.212)/23.2+.5,-(p.y+22.96)/10.3+.5))
	mesh.set_uv2(Vector2(type,zone))
	mesh.add_vertex((frame*p)*.001)

func tri(p:Vector3,q:Vector3,r:Vector3,a:Vector3,b:Vector3,c:Vector3):
	if (q-p).cross(r-p).dot(a+b+c)>.0:
		vertex(p,a)
		vertex(r,c)
		vertex(q,b)
	else:
		vertex(p,a)
		vertex(q,b)
		vertex(r,c)

func join(a,b,c,d):
	tri(a[0],b[0],c[0],a[1],b[1],c[1])
	tri(a[0],c[0],d[0],a[1],c[1],d[1])

func link(a:Array,b:Array):
	for i in a.size():
		var j=(i+1)%a.size()
		join(a[i],a[j],b[j],b[i])

func capsule(x:float,y:float,w:float,h:float,r:float,z0:float,z1:float,hex:String,edge:float,kind:=.0,parts:=4):
	paint=Color(hex)
	type=kind
	var prev=[]
	var s=minf(minf((w-.01)*.5,(h-.01)*.5),r)
	var near=Vector3.BACK
	for band in 4:
		var gap=[edge,.0,.0,edge][band]
		var height=[z0,z0+edge,z1-edge,z1][band]
		var norm=[-1.,-.176,.176,1.][band]
		var next=[]
		for group in 4:
			var corner=Vector3(x+(w*.5-s)*(1. if group==0 or group==3 else -1.),y+(h*.5-s)*(1. if group<2 else -1.),height)
			for i in parts+1:
				var angle=(group+float(i)/parts)*PI*.5
				var outer=Vector3(cos(angle),sin(angle),0.)
				var n=outer*sqrt(maxf(.0,1.-norm*norm))+near*norm
				next.append([corner+outer*(s-gap),n])
		if band in [0,3]:
			var n=near*norm
			for i in next.size():
				var j=(i+1)%next.size()
				tri(Vector3(x,y,height),next[i][0],next[j][0],n,n,n)
		if band>0:link(prev,next)
		prev=next

func cable(points:PackedVector3Array,radii:PackedFloat32Array,sides:int=8):
	var around=Vector3.RIGHT
	var prev=[]
	for i in points.size():
		var ahead=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var up=ahead.cross(around).normalized()
		around=up.cross(ahead).normalized()
		var next=[]
		for j in sides:
			var a=TAU*j/sides
			var n=around*cos(a)+up*sin(a)
			next.append([points[i]+n*radii[i],n])
		if i>0:link(prev,next)
		prev=next

func cord():
	zone=2.
	var from=frame*Vector3(-5.,-40.,9.1)
	var stem=frame*Vector3(-5.,-63.,9.1)
	var z=frame.basis.y
	frame=Transform3D.IDENTITY
	type=.0
	paint=Color("20242a")
	cable(PackedVector3Array([from+z*2.,from,from-z*3.1,from-z*4.1,from-z*5.2,from-z*6.6,from-z*7.9,from-z*9.1,from-z*10.4,from-z*12.7,from-z*14.8]),PackedFloat32Array([6.7,6.8,6.8,4.2,5.3,4.2,4.9,3.8,4.2,4.,2.8]),12)
	var points=PackedVector3Array([from-z*11.,from-z*15.,stem])
	var radii=PackedFloat32Array([2.4,2.4,2.09])
	var end=Vector3(-42.,19.,209.8)
	var control=Vector3(-3.5,-21.,177.)
	var tangent=Vector3(-102.,29.,207.)
	for j in range(1,182):
		var u=j/181.
		var path=stem.bezier_interpolate(Vector3(-107.,92.,214.),tangent,end,u)
		var prev=stem.bezier_interpolate(Vector3(-107.,92.,214.),tangent,end,u-.001)
		var along=(path-prev).normalized()
		var right=along.cross(Vector3.BACK).normalized()
		var t=u*TAU*14.
		var r=6.01*smoothstep(.0,.11,u)*(1.-smoothstep(.824,1.,u))
		points.append(path+r*(right*cos(t)+along.cross(right)*sin(t)))
		radii.append(1.875)
	for j in range(1,13):
		var u=j/12.
		points.append(end.bezier_interpolate(Vector3(-12.,15.,212.),Vector3(-4.,-3.,221.4),control,u))
		radii.append(1.965)
	zone=3.
	paint=Color("242831")
	cable(points,radii)

func build()->ArrayMesh:
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x=Vector3(1.,.0,.278).normalized()
	var n=Vector3(-.278,.234,1.).normalized()
	frame=Transform3D(Basis(x,n.cross(x),n)*Basis(Vector3.BACK,.096),CASE)
	# Federklemme hinter der Schale.
	zone=1.
	capsule(.0,2.,23.,57.,5.,-21.1,.92,"292b30",1.24,1.)
	zone=.0
	capsule(.0,.0,53.,77.,10.,-.4,12.42,"252830",2.57)
	capsule(.0,.0,53.7,75.2,10.,11.9,15.2,"13171c",.91)
	capsule(.0,.0,52.4,74.6,10.,14.7,21.5,"353944",2.13)
	capsule(.0,-3.1,45.4,61.6,7.2,20.7,22.58,"191e27",.77)
	# Seitliche gummierte Sprechtaste und geriffelte Grifffläche.
	capsule(-26.,6.,7.1,32.,3.2,4.7,17.1,"15181c",1.21)
	capsule(-27.6,6.,5.53,26.67,2.4,6.4,15.6,"393d44",1.07)
	for i in 6:capsule(-30.1,-3.9+i*3.9,1.386,1.52,.62,8.,14.2,"23262a",.264,.0,2)
	capsule(12.1,38.,14.9,6.15,2.3,6.68,15.2,"242a30",.89)
	capsule(12.1,40.5,12.6,3.64,1.72,7.52,14.4,"d76b32",.82)
	capsule(-13.1,31.9,8.52,3.875,1.89,20.91,22.284,"11141b",.48)
	capsule(-13.1,31.9,6.39,1.959,.954,22.,22.87,"3c5a5b",.27,STATUS)
	capsule(13.,31.9,2.49,2.49,1.2,21.47,22.13,"0a0c12",.228)
	for i in 7:
		var w=[24.,32.,36.,37.,36.,33.,27.][i]
		var y=19.5-5.31*i
		capsule(.0,y,w,3.71,1.79,22.,23.578,"3b3f49",.76,.0,3)
		capsule(.0,y+.151,w-2.65,1.891,.874,23.445,23.871,"090c11",.174,.0,3)
	capsule(-.212,-22.96,26.,12.32,2.74,22.,23.479,"111821",.482,2.)
	for side in [-1,1]:
		capsule(17.48*side,-26.4,2.75,2.75,1.37,22.22,22.95,"676b71",.22,1.)
		capsule(17.48*side,-26.4,1.57,.571,.251,22.86,23.16,"151a1e",.117)
	cord()
	var m=ShaderMaterial.new()
	m.shader=preload("res://code/Mikrofon.gdshader")
	m.set_shader_parameter("marke",preload("res://art/logo.png"))
	mesh.set_material(m)
	mesh.index()
	return mesh.commit()
