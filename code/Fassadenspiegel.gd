extends RefCounted
# Vertikale Spiegelfläche. Ein außermittiger Sichtkegel folgt den vier
# Ecken der Fensterfront. Im Bild liegen nur die Objekte vor der Scheibe.
var view:=SubViewport.new()
var rear:=Camera3D.new()
var center:=Vector3.ZERO
var size:=Vector2.ZERO
var guard:=.0
var refresh:=.0
var last:=Vector3.INF
var strength:=.0
var weather:=Vector2(-1.,-1.)
var material:ShaderMaterial
var quality:=0
var shots:=0
var moving:=false
func setup(k,label:String,point:Vector3,extent:Vector2,resolution:Vector2i,margin:float,dynamic:bool):
	center=point
	size=extent
	guard=margin
	moving=dynamic
	material=k.materials[label]
	view.size=resolution
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	k.add_child(view)
	view.add_child(rear)
	rear.current=true
	rear.cull_mask=(228|256) if moving else 100
	rear.rotation=Vector3(0.,PI,0.)
	rear.keep_aspect=Camera3D.KEEP_HEIGHT
	material.set_shader_parameter("frontbild",view.get_texture())
	material.set_shader_parameter("frontmitte",center)
	material.set_shader_parameter("frontmass",size)
func hide():
	if strength>0.:material.set_shader_parameter("spiegelung",.0)
	strength=.0
	refresh=.0
	last=Vector3.INF
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
func visible(cam:Camera3D)->bool:
	for plane in cam.get_frustum():
		var n=plane.normal.abs()
		if plane.distance_to(center)>.5*(size.x*n.x+size.y*n.y)+.11:return false
	return true
func update(k,cam:Camera3D,dt:float,busy:=false):
	if k.detail_level==0:
		if strength>0.:hide()
		return
	var eye=cam.global_position
	var dist=eye.z-center.z
	var length=eye.distance_squared_to(center)
	var limit=32. if moving else 64.
	if dist<.61 or length>=limit*limit or not visible(cam):
		if strength>0.:hide()
		return
	var light=Vector2(k.night,float(k.wetter.regen))
	var amount=smoothstep(.61,2.4,dist)*(1.-smoothstep(limit*.61,limit,sqrt(length)))
	if absf(amount-strength)>.004 or (strength==.0 and amount>.0):
		strength=amount
		material.set_shader_parameter("spiegelung",amount)
	refresh-=dt
	var changed=weather!=light or quality!=k.detail_level
	if not changed:
		if refresh>.0:return
		if not moving and eye.distance_squared_to(last)<.00063 and refresh>-.239:return
		# Die Fenster können die vorige Aufnahme noch kurz weiterverwenden.
		if busy and refresh>-.046 and last.is_finite():return
	last=eye
	quality=k.detail_level
	weather=light
	refresh=(.099 if quality==1 else .043) if moving else (.12 if quality==1 else .052)
	material.set_shader_parameter("aufnahmepunkt",eye)
	var a=(dist+guard)/dist
	rear.global_position=Vector3(eye.x,eye.y,2.*center.z-eye.z)
	# Beim Blick nach +Z entspricht die rechte Bildseite der negativen X-Achse.
	rear.set_frustum(size.y*a,Vector2(eye.x-center.x,center.y-eye.y)*a,dist*a,dist+111.)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	shots+=1
