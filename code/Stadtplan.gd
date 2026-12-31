extends Node2D
# Eine Kartenebene wird einmal aus demselben Straßenraster und den
# Gebäudegrundrissen aufgebaut und zwischen Tablet und Minikarte geteilt.
const F=3.
const ORIGIN=Vector2(256,231)
const SCALE=Vector2(218.,203.83)
const GOLD=Color("ffcc78")
const AUTO=Color("b1dcf7")
const RAND=Color("355565")
var b
var s
var atlas:ImageTexture
var city:Image
var here:=Vector2.ZERO
var zoom:=1.957
var target:Vector2
var last=[]
func rect(x:float,z:float,w:float,d:float,c):
	var p=(Vector2(x,z)+ORIGIN)*F
	var box=Rect2i(Vector2i(p.round()),Vector2i(roundi(w*F),roundi(d*F)))
	city.fill_rect(box,Color(c))
func build(game):
	s=game.s
	b=game.b
	trace_roads()
	city=Image.create_empty(1536,1536,false,Image.FORMAT_RGBA8)
	city.fill(Color("0c202a"))
	rect(-232,-210,464,470,"182e39")
	var road="4a6571"
	for z in b.ZS:rect(-226.,z-6.,452.,12.,road)
	for x in b.XS:
		var south=248. if x in b.BRIDGES else 98.
		var north=-198. if absf(x)>80 else -116.
		rect(x-6,north,12,south-north,road)
		if south==98.:rect(x-6.,174.,12.,74.,road)
	rect(-117,-192,234,70,"18443e")
	for x in [-105.,-62.,0.,62.,105.]:rect(x-1.6,-192,3.2,70,"4b7266")
	for z in [-180.,-157.,-134.]:rect(-114,z-1.418,228,2.836,"4b7266")
	for v in [Vector2(-78,-74),Vector2(78,59),Vector2(-171,211)]:rect(v.x-31,v.y-22,62,44,"244b43")
	rect(-232,104,464,64,"204441")
	rect(-256,119,512,34,"19506a")
	for z in [111.5,160.5]:rect(-231,z,462,2.8,"467270")
	for x in b.BRIDGES:
		rect(x-8.5,104,17,64,"88a1a1")
		rect(x-6,104,12,64,road)
	for x in game.k.obstacles:
		if x.size.x>6. and x.size.y>6. and x not in game.k.circles:
			rect(x.position.x,x.position.y,x.size.x,x.size.y,"344d59")
	rect(-25,-25,50,37,"26746a")
	rect(-24.57,-24.57,49.14,36.14,"173f42")
	rect(-3.54,-17.35,21.1,17.35,"506e78")
	rect(7.5,7.53,5.914,3.98,"87aaaa")
	var circle:Rect2=game.k.rotunda
	var radius=circle.size.x*.5
	var mid=circle.get_center()
	for j in ceili(2.*radius*F):
		var z=(j+.5)/F-radius
		var w=sqrt(maxf(.0,radius*radius-z*z))
		rect(mid.x-w,mid.y+z-.5/F,w*2.,1./F,"506e78")
	for j in [5.5,17.743]:rect(j-1.64,11.44,3.28,.6,"9edacd")
	city.generate_mipmaps()
	atlas=ImageTexture.create_from_image(city)
	city=null
	z_index=0
func pan(t:Vector2):
	var center:Vector2=b.where()
	var step=1.575 if b.driving else 2.163
	var token=[center.snapped(Vector2(.183,.183)),t,b.car_pos if not b.driving else Vector2.ZERO,b.driving,s.duty,s.small_open,s.big_open,s.scans.count(true)]
	if token==last:return
	here=center
	target=t
	zoom=step
	last=token
	queue_redraw()
func dot_goal(p:Vector2,tint:Color,r:float,hollow:bool):
	var d=(p-here)*zoom
	var n=maxf(absf(d.x)/95.,absf(d.y)/87.)
	var u=SCALE*.5+d/maxf(1.,n)
	draw_circle(u,r+2.7,Color("061827cf"),true,-1,true)
	draw_circle(u,r,tint,true,-1,true)
	if hollow:draw_circle(u,r*.47,Color("0d242e"),true,-1,true)
	if n>1.:
		var v=d.normalized()
		draw_line(u+v*(r+1.),u+v*(r+4.),tint,3.)
func _draw():
	if not atlas:return
	var center=SCALE*.5
	var rect=Rect2(Vector2(6,6),SCALE-Vector2(12,12))
	var region=Rect2((here+ORIGIN-(rect.size*.5)/zoom)*F,rect.size/zoom*F)
	draw_texture_rect_region(atlas,rect,region)
	draw_route(rect,center)
	if s.duty==4 or s.free_mode:
		for i in 4:
			var p=center+(s.PATROL[i]-here)*zoom
			if rect.grow(-6).has_point(p):draw_circle(p,3.63,Color("69dfc8" if s.scans[i] else "9fb4b9"))
	for i in 2:
		var p=center+([s.ADDRESS,s.TRUCK_GATE][i]-here)*zoom
		if rect.grow(-10).has_point(p):
			var h=Vector2((i+1.55)*zoom,0.)
			draw_line(p-h,p+h,Color("61e4cf" if [s.small_open,s.big_open][i] else "f3786d"),3.)
	if not b.driving:dot_goal(b.car_pos,AUTO,4.4,false)
	if target!=s.HIDE:dot_goal(target,GOLD,6.1,true)
	draw_string(preload("res://fonts/IBMPlexMono-Medium.ttf"),Vector2(187,24),"N",HORIZONTAL_ALIGNMENT_CENTER,15,15,Color("e7ebe3"))

# Die Navigation verbindet Fahrbahnen über ihre Kreuzungen. Ein Klick in einen
# Park erhält einen letzten Fußweg. Die Strecke wechselt am Kanal zur Brücke.
var roads=AStar2D.new()
var links=[]
var poly=PackedVector2Array()
var start_prev=Vector2.INF
var dest_prev=Vector2.INF
func trace_roads():
	for j in b.ZS.size():
		for i in b.XS.size():
			var n=j*10+i
			var p=Vector2(b.XS[i],b.ZS[j])
			roads.add_point(n,p)
			for offset in [1,10]:
				var id=n-offset
				if not roads.has_point(id):continue
				var a=roads.get_point_position(id)
				if b.road(p.lerp(a,.5),.99):
					links.append([id,n,a,p])
					roads.connect_points(id,n)

func road_projection(p:Vector2):
	var best=INF
	var closest=[]
	for span in links:
		var v=Geometry2D.get_closest_point_to_segment(p,span[2],span[3])
		var d=v.distance_squared_to(p)
		if d<best:
			best=d
			closest=[v,span[0],span[1]]
	return closest

func navigation(here_now:Vector2,dest:Vector2)->PackedVector2Array:
	if dest==s.HIDE or not b.driving or (not s.free_mode and s.duty!=6):return PackedVector2Array()
	if dest_prev==dest and start_prev.distance_squared_to(here_now)<3.:return poly
	dest_prev=dest
	start_prev=here_now
	var a=road_projection(here_now)
	var z=road_projection(dest)
	poly=PackedVector2Array()
	if a.is_empty() or z.is_empty():return poly
	if a[1]==z[1] and a[2]==z[2]:
		poly=PackedVector2Array([a[0],z[0]])
		return poly
	var score=INF
	for i in [a[1],a[2]]:
		for j in [z[1],z[2]]:
			var mid=roads.get_point_path(i,j)
			if mid.is_empty():continue
			var route=PackedVector2Array([a[0]])
			route.append_array(mid)
			route.append(z[0])
			var cost=0.
			for t in range(1,route.size()):cost+=route[t-1].distance_to(route[t])
			if cost<score:
				score=cost
				poly=route
	return poly

func draw_route(rect,center):
	var points=navigation(here,target)
	if points.size()<2:return
	var pts=PackedVector2Array()
	for p in points:pts.append(center+(p-here)*zoom)
	pts.append(center+(target-here)*zoom)
	var corner=rect.position
	var box=PackedVector2Array([corner,Vector2(rect.end.x,corner.y),rect.end,Vector2(corner.x,rect.end.y)])
	for arr in Geometry2D.intersect_polyline_with_polygon(pts,box):
		if arr.size()>1:
			draw_polyline(arr,Color("112532a2"),6.,true)
			draw_polyline(arr,GOLD,3.3,true)
