extends RefCounted
# In der Cockpitansicht schaut jede Seite von einem eigenen Punkt entlang
# der Karosserie. Die sparsame Stufe verwendet weiterhin das Panorama im Heck.
const LAYER=256
const ASPECT=[.506,.506,.506,.506,.66,1.053]
var views:Array[SubViewport]=[]
var lenses:Array[Camera3D]=[]
var sides:Array[ShaderMaterial]=[]
var shell:MeshInstance3D
var delay:=PackedFloat32Array([0.,0.])
var enabled:=false
var model:=""
var detail:=-1

func build(b):
	shell=MeshInstance3D.new()
	shell.layers=LAYER
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.visible=false
	b.body_shell.add_child(shell)
	for key in ["spiegel_l","spiegel_r"]:
		var view=SubViewport.new()
		view.size=Vector2i(204,104)
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
		b.add_child(view)
		views.append(view)
		var cam=Camera3D.new()
		view.add_child(cam)
		cam.current=true
		cam.keep_aspect=Camera3D.KEEP_WIDTH
		cam.fov=61.4
		cam.near=.232
		cam.far=56.
		cam.cull_mask=b.rear_cam.cull_mask|LAYER
		lenses.append(cam)
		sides.append(b.k.materials[key])

func configure(b):
	enabled=b.cabin_quality>0
	model=b.car_key
	detail=b.cabin_quality
	shell.mesh=b.body.mesh
	shell.set_surface_override_material(0,b.body.get_surface_override_material(0))
	shell.visible=enabled
	var index=0 if model=="dienst" else int(model)+1
	var width=288 if detail==2 else 196
	for i in 2:
		var view=views[i]
		var cam=lenses[i]
		if enabled:
			view.size=Vector2i(width,roundi(width*ASPECT[index]))
			cam.fov=57.8 if model=="4" else 61.4
			cam.far=61. if detail==2 else 48.
		sides[i].set_shader_parameter("eigene_kamera",enabled)
		sides[i].set_shader_parameter("spiegelbild",view.get_texture() if enabled else b.mirrors.get_texture())
		delay[i]=0.

func refresh(b,dt:float):
	if model!=b.car_key or detail!=b.cabin_quality or dt==0. or (enabled and not shell.visible):configure(b)
	if not enabled:return
	var bus=model=="4"
	var high=model=="3"
	var height=1.414 if bus else (1.212 if high else 1.034)
	var pitch=-.297 if bus else (-.17 if high else -.129)
	var side=b.motor.half_width+(.14 if bus else .122)
	var z=-1.25 if bus else -.428
	for i in 2:
		delay[i]-=dt
		if dt>0. and delay[i]>0.:continue
		var sign_x=-1. if i==0 else 1.
		# Ein abgewandter Spiegel braucht kein neues Bild. Beim erneuten
		# Hinsehen ist das Ziel bereits fällig und wird sofort aktualisiert.
		var glass=Vector3(sign_x*(.961 if bus else .883),1.013 if bus else .988,-.548 if bus else -.594)
		if dt>0. and not b.camera.is_position_in_frustum(b.seats.to_global(glass)):
			delay[i]=0.
			continue
		var cam=lenses[i]
		cam.global_position=b.car.to_global(Vector3(sign_x*side,height,z))
		cam.global_rotation=Vector3(pitch,b.car.rotation.y+PI+sign_x*(.318 if bus else .358),0.)
		views[i].render_target_update_mode=SubViewport.UPDATE_ONCE
		var period=(.046 if detail==2 else .081) if b.motor.gear>=0 else (.036 if detail==2 else .055)
		delay[i]=period+minf(0.,maxf(-.009,delay[i]))
		if dt==0.:delay[i]*=.34 if i==0 else .7

func hide():
	if shell:shell.visible=false
