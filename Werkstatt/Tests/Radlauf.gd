extends SceneTree
const ROAD=preload("res://code/Fahrgrund.gd")
var g
var b
var s
var fails:int=0
var passes:int=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:passes+=1
	else:
		print("FEHLER ",msg)
		fails+=1
var t
var k
func go():
	g=load("res://code/Spiel.gd").new()
	g.test_only=true
	root.add_child(g)
	seed(78)
	b=g.b
	s=g.s
	t=s.traffic
	k=g.k
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	k.detail_level=1
	# Der Kastenwagen fährt regulär auf den Routen und steht hier probeweise am Rand.
	var van=t.park_car(k.put("parknah4"),null,"4")
	van.align(Vector2(394.,195.),0.)
	t.rebuild()
	wheel("dienst","rad",.0015)
	for key in ["0","1","2","3","4"]:
		wheel(key,"rad"+key,.0015)
		wheel(key,"rollen"+key,.006)
		traffic(key)
		parked(key)
	print("Radlauf ",passes," bestanden · ",fails," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails==0 else 1)

# Prüft den gebauten Reifen in jedem Winkel und nicht nur am Messpunkt der Radnabe.
func wheel(key:String,name:String,tolerance:float):
	var mesh=k.meshes[name]
	var arrays=mesh.surface_get_arrays(0)
	var vert:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var kind:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var ring:=PackedVector2Array()
	var foil=0
	for i in vert.size():
		if roundi(kind[i].x)==21:foil+=1
		if roundi(kind[i].x) in [3,21]:ring.push_back(Vector2(vert[i].y,vert[i].z))
	check(foil>60 and ring.size()>140,name+" Flanke und Profil")
	var low=100.
	var high=0.
	for i in 360:
		var axis=Vector2.from_angle(deg_to_rad(i))
		var radius=0.
		for point in ring:radius=maxf(radius,point.dot(axis))
		low=minf(low,radius)
		high=maxf(high,radius)
	var nominal=k.flotte.hubs[key][2].y-.006
	print(name," Abrollabweichung %.2f mm · Soll/Rad %.2f mm" % [(high-low)*1000.,(nominal-high)*1000.])
	check(high-low<tolerance,name+" Rundheit bei voller Umdrehung")
	check(absf(high-nominal)<.002,name+" Bodenkontakt")

func traffic(key:String):
	var car=t.cars.filter(func(c):return c.key==key)[0]
	for transition in [[3.,"verkehr","rad"],[10.,"verkehr","rad"],[18.,"kolonne","rollen"],[39.,"parkauto",""],[100.,"profil",""],[18.,"kolonne","rollen"],[3.,"verkehr","rad"]]:
		var d=transition[0]
		t.detail_for(car,d*d,.016)
		var stage=transition[1]
		var tire=transition[2]
		check(car.model.mesh==k.meshes[stage+key],stage+" Aufbau "+key)
		var ok=car.wheels.size()==4
		for m in car.wheels:
			if tire=="":ok=ok and not m.visible
			else:ok=ok and m.visible and m.mesh==k.meshes[tire+key]
		check(ok,stage+" vier Räder "+key)

func parked(key:String):
	var item=t.lots.filter(func(c):return c.key==key and c!=t.active)[0]
	var far=Vector2(450.,450.)
	t.refresh(item.pos,true)
	check(item in t.close_lots and item.model.mesh==k.meshes["verkehr"+key],"Parken "+key)
	if not item in t.close_lots:return
	var rims=t.close_lots[item]
	var ok=rims.size()==4
	for j in rims.size():
		var wheel=rims[j]
		ok=ok and wheel.get_parent()==item.model and wheel.visible and wheel.mesh==k.meshes["rad"+key]
		var hub:Vector3=k.flotte.hubs[key][j]
		var p=item.pos+b.right(item.yaw)*hub.x-item.axis*hub.z
		var q=ROAD.contact(p,b.motor.ground_height(b,p,b.right(item.yaw),item.axis))
		ok=ok and wheel.global_position.distance_to(b.xyz(p,hub.y+q))<.00012
	check(ok,"Radpositionen "+key)
	t.refresh(item.pos+Vector2(8.42,0.),true)
	check(item in t.close_lots and t.close_lots[item]==rims,"Kein Flackern an Schaltgrenze "+key)
	t.refresh(far,true)
	ok=item not in t.close_lots and item.model.mesh==k.meshes["parknah"+key]
	for m in rims:ok=ok and not m.visible
	check(ok,"Ausgeblendete Räder "+key)
	var count=t.spare_wheels.size()
	t.refresh(item.pos,true)
	t.refresh(far,true)
	check(t.spare_wheels.size()==count,"Wiederverwendung "+key)
