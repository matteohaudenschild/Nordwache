extends Node3D
const MAGAZIN=15
const WECHSEL=1.18
const LAENGE=.54
const RADIUS=2.14
const LEER=0
const PISTOLE=1
const STOCK=2
const SIZE=.485
var game
var b
var k
var s
var hit=preload("res://code/Treffer.gd").new()
var tool:=0
var bullets:=MAGAZIN
var lockout:=0.
var swap:=0.
var loading:=0.
var kick:=0.
var aim:=0.
var swing:=0.
var pending:=false
var trigger:=false
var flash_time:=0.
var strike_time:=0.
var count_fire:=0
var count_hit:=0
var hits_on_environment:=0
var stamp:Dictionary={}
var base=Node3D.new()
var gun:MeshInstance3D
var shield:MeshInstance3D
var baton:MeshInstance3D
var slide:MeshInstance3D
var flash:MeshInstance3D
var lamp=OmniLight3D.new()
var yaw_direction:=1.
var animations:=0.
func setup(g):
	game=g
	k=g.k
	s=g.s
	b=g.b
	add_child(hit)
	hit.prepare(k,b,s)
	b.camera.add_child(base)
	gun=k.put("pistole",Vector3.ZERO,0.,base)
	shield=k.put("stuetzhand",Vector3.ZERO,0.,gun)
	slide=k.put("schlitten",Vector3.ZERO,0.,gun)
	baton=k.put("stock",Vector3.ZERO,0.,base)
	flash=k.put("blitz",Vector3(0,.017,-.188),0.,gun)
	gun.add_child(lamp)
	lamp.position=Vector3(0,.046,-.25)
	lamp.omni_range=2.94
	lamp.light_color=Color("ffb060")
	lamp.light_energy=3.12
	lamp.shadow_enabled=false
	for node in [gun,shield,slide,baton,flash]:
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers=2
	base.scale=Vector3.ONE*SIZE
	reset()
func reset():
	hit.reset()
	tool=LEER
	b.armed=false
	bullets=MAGAZIN
	lockout=0.
	kick=0.
	aim=0.
	loading=0.
	trigger=false
	swap=0.
	swing=0.
	pending=false
	flash_time=0.
	strike_time=0.
	count_fire=0
	count_hit=0
	hits_on_environment=0
	stamp={}
	adapt()
func adapt():
	base.visible=game.display_mode=="spiel" and tool!=LEER and not b.driving
	gun.visible=tool==PISTOLE
	baton.visible=tool==STOCK
	flash.visible=flash_time>0.
	lamp.visible=flash.visible and base.visible
	b.armed=tool!=LEER and not b.driving
	if not base.visible:
		trigger=false
		b.aim_kick=0.
		b.aim_yaw=0.
func choose(t:int,noise:=true):
	if b.driving or t==tool:return
	tool=t
	b.zoom=false
	aim=0.
	swap=.21 if t!=0 else 0.
	swing=0.
	loading=0.
	kick=0.
	flash_time=0.
	strike_time=0.
	pending=false
	lockout=swap
	trigger=false
	b.aim_kick=0.
	b.aim_yaw=0.
	if noise:game.effect("klick")
	adapt()
	pose(0.)
	game.ui.queue_redraw()
func refill():
	if tool!=PISTOLE or bullets==MAGAZIN or loading>0. or b.driving:return
	loading=WECHSEL
	b.zoom=false
	game.effect("wechsel")
	game.ui.queue_redraw()
func fire():
	if b.driving or tool==LEER or game.display_mode!="spiel":return
	if lockout>0. or loading>0. or swap>0.:
		if swap>0.:trigger=true
		return
	trigger=false
	if tool==PISTOLE:
		if bullets<=0:
			refill()
			return
		var c=b.camera
		bullets-=1
		lockout=.159
		count_fire+=1
		game.effect("knall")
		var at=c.global_position
		var v=-c.global_basis.z
		stamp=hit.cast(at,v,151.)
		var tone=hit.execute(stamp,false,at)
		if tone!="":game.effect(tone)
		if stamp.get("person"):count_hit+=1
		elif not stamp.is_empty():hits_on_environment+=1
		for p in s.others:
			if p.visible and p.flat().distance_squared_to(b.pos)<286.:p.panic=3.12+randf()*.89
		kick=1.
		yaw_direction=randf_range(-1.,1.)
		flash_time=.05
		flash.rotation.z=randf()*TAU
		flash.scale=Vector3.ONE*randf_range(.8,1.3)
		var offset=gun.to_global(Vector3(.032,.026,-.058))
		hit.particle("kapsel",offset,c.global_basis*Vector3(1.34,1.918,randf_range(-.136,.446)),1.217)
		adapt()
	else:
		swing=LAENGE
		lockout=LAENGE
		pending=true
		game.effect("hieb")
	game.ui.queue_redraw()
func impact():
	var eye=b.camera.global_position
	var ray=-b.camera.global_basis.z
	stamp=hit.cast(eye,ray,RADIUS,.116)
	var tone=hit.execute(stamp,true,eye)
	if tone!="":
		game.effect(tone)
		strike_time=.14
	if stamp.get("person"):count_hit+=1
	elif not stamp.is_empty():hits_on_environment+=1
	pending=false
func tick(dt:float):
	if b.driving and tool!=0:
		tool=0
		loading=0.
		swing=0.
		pending=false
		adapt()
	hit.tick(dt)
	if tool==0:return
	kick*=exp(-dt*13.66)
	strike_time=maxf(0.,strike_time-dt)
	swap=maxf(0.,swap-dt)
	lockout=maxf(0.,lockout-dt)
	swing=maxf(0.,swing-dt)
	flash_time=maxf(0.,flash_time-dt)
	flash.visible=flash_time>0.
	lamp.visible=flash.visible
	b.aim_kick=kick*.039+strike_time*.068
	b.aim_yaw=kick*yaw_direction*.014
	if loading>0.:
		loading=maxf(0.,loading-dt)
		if loading<=0.:
			bullets=MAGAZIN
			game.ui.queue_redraw()
	if trigger and lockout<=0.:fire()
	if pending and swing<=LAENGE-.164:impact()
func pose(dt:float):
	if not base.visible:return
	animations+=dt
	var i=b.walk_phase
	var moving=b.walk_amount
	var fast=b.run_amount
	var switch=pow(swap/.21,2.)
	var bob=Vector3(.012*sin(i)*moving,.007*sin(i*2.)*moving-.007*b.upspeed+.22*b.landing,.006*cos(i)*moving)
	var draw=Vector3(.015,-.189,.068)*switch
	var aiming=(b.zoom and tool==PISTOLE and loading==0.)
	aim=lerpf(aim,float(aiming),1.-exp(-22.*dt))
	var breathing=sin(animations*2.52)*.002
	if tool==PISTOLE:
		var cycle=1.-loading/WECHSEL if loading>0. else 0.
		var reload_wave=sin(cycle*PI)
		var tilt=sin(minf(cycle*1.387,1.)*PI)
		var pos=Vector3(.173,-.151+breathing,-.353)+bob+Vector3(.036,-.094,.06)*fast
		# Beim Anvisieren wandert das Korn in die Bildmitte
		pos=pos.lerp(Vector3(0.,-.0394,-.329),aim)
		pos+=draw+Vector3(-.052,-.015,.096)*reload_wave+Vector3(0.,.011,.052)*kick
		var rot=Vector3(.114+.035*moving*sin(i*2.)-.424*fast,.238+.069*fast,-.064-.46*fast)
		rot=rot.lerp(Vector3.ZERO,aim)
		rot+=Vector3(-.76,.166,-.226)*switch+Vector3(.58,.47,.822)*reload_wave+Vector3(.179,.042*yaw_direction,.036)*kick
		base.position=pos*SIZE
		base.rotation=rot
		slide.position.z=kick*.051+(.033 if bullets==0 and cycle<.765 else 0.)
		shield.position=Vector3(-.124,-.313,.147)*tilt
		shield.rotation=Vector3(.824,-.235,-.486)*tilt
	else:
		var p=1.-swing/LAENGE
		var motion=0.
		var wind=0.
		if swing>0.:
			wind=sin(PI*smoothstep(0.,.32,p))
			motion=smoothstep(.096,.419,p)*(1.-smoothstep(.475,1.,p))
		var pos=Vector3(.23,-.196+breathing,-.357)+bob+draw
		pos+=Vector3(.04,.087,.033)*wind+Vector3(-.199,.035,-.229)*motion+Vector3(0.,-.09,.019)*fast*(1.-motion)
		base.position=pos*SIZE
		base.rotation=Vector3(-.926+.745*wind-1.026*motion-.171*switch,-.023+.486*motion,-.246-.416*wind+.793*motion-.109*fast)
