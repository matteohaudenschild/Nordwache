extends SceneTree
var g
var b
var s
var t
var errors=[]
var score=0
func _initialize():
	call_deferred("go")
func check(v:bool,msg:String):
	if v:score+=1
	else:
		print("FEHLER ", msg)
		errors.append(msg)
func update(n:int):
	for j in n:g._physics_process(1./60.)
func go():
	var scr=load("res://code/Spiel.gd")
	if scr==null or not scr.can_instantiate():
		quit(1)
		return
	g=scr.new()
	g.test_only=true
	root.add_child(g)
	seed(9473)
	b=g.b
	s=g.s
	t=s.traffic
	b.test_commands=true
	b.commands=Vector2.ZERO
	g.start(true)
	update(1)
	test_lots()
	test_delivery()
	test_traffic(false)
	g.start(true)
	update(1)
	test_traffic(true)
	print("Stadtverkehr ",score," bestanden · ",errors.size()," Fehler")
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if errors.is_empty() else 1)

func test_lots():
	var successful:=0
	var switched:=0
	var previous=t.active
	for item in t.lots:
		if item==previous:continue
		var accessible=false
		for side in [1.,-1.]:
			for offset in [.17,.75,-.53,1.3,-1.3]:
				b.pos=item.pos+item.axis*offset+b.right(item.yaw)*1.48*side
				t.refresh(b.pos,true)
				if b.space(b.pos,.282) and t.nearby_car()==item:
					accessible=true
					break
			if accessible:break
		if accessible:
			successful+=1
			if t.switch_to(item):
				b.enter()
				var response=b.leave()
				if response=="":switched+=1
				else:print("Türproblem ",item.serial," ",item.pos," ",response)
		else:print("Wegproblem ",item.serial," ",item.pos)
	print("Plätze ",successful," zugänglich, ",switched," ein- und ausgestiegen von ",t.lots.size()-1)
	check(switched==t.lots.size()-1,"Alle Straßentüren")
	g.start(true)
	update(1)

func test_delivery():
	g.start()
	update(2)
	s.duty=5
	s.phase="check"
	s.van_z=16.48
	s.sync_models()
	b.pos=Vector2(16.1,16.63)
	update(2)
	var truck=t.delivery
	check(truck.model.visible and truck.driver.visible and truck in b.street_cars,"Lieferfahrer sichtbar")
	check(t.nearby_car()==truck and s.prompt()[0]=="car","Lieferwagen ansprechbar")
	g.key_press(KEY_E)
	check(b.driving and b.car_key=="4" and t.active==truck and g.s.free_mode,"Lieferwagen übernommen")
	b.handbrake=true
	update(3)
	g.key_press(KEY_E)
	check(not b.driving,"Lieferwagen verlassen")
	g.start(true)
	update(3)
	check(not truck.model.visible and truck!=t.active,"Lieferwagen zurückgesetzt")

func test_traffic(wet:bool):
	g.k.wetter.regen=wet
	var lights=t.lights
	var red=0
	var amber=0
	var pass_on_green=0
	var halted={}
	var events=[]
	var path_count=0
	for route in lights.stops:path_count+=lights.stops[route].size()
	print("Ampelfahrten auf ",path_count," Zufahrten · ","nass" if wet else "trocken")
	check(path_count>=8,"Haltelinien")
	var overlaps={}
	var stops={}
	var previous={}
	var near_lots=0
	var crashes=0
	var people=0
	var trips=0
	var on_crossing=0
	var last={}
	for tick in 2160:
		lights.tick(tick/12.)
		s.sidewalk(.08333333)
		if s.crossings.size()>on_crossing:trips+=1
		on_crossing=s.crossings.size()
		for v in t.cars:
			var d2=b.pos.distance_squared_to(v.pos)
			var initial=v.at
			t.simulate(v,d2,.08333333)
			for stop in lights.stops[v.route]:
				var state=lights.state(stop[1])
				var left=fposmod(stop[0]-initial,v.length)-v.extent
				var now=fposmod(stop[0]-v.at,v.length)-v.extent
				if left>=0. and now<0.:
					if state in [lights.ROT,lights.ROTGELB]:
						red+=1
						if events.size()<4:events.append([tick/12.,v.serial,left,v.speed])
					elif state==lights.GELB:amber+=1
					else:pass_on_green+=1
				if state==lights.ROT and now<1.6 and now>=0. and v.speed<.015:halted[v.serial]=true
			for p in s.crossings:
				if p.distance_squared_to(v.pos)<10. and v.distance(p)<.24:people+=1
		if tick%3!=0:continue
		for car in t.cars:
			var p=car.pos
			var right=b.right(car.yaw)
			var block=Vector2i((p/t.CELL).floor())
			var others=[]
			for x in range(block.x-1,block.x+2):
				for y in range(block.y-1,block.y+2):
					others.append_array(t.bins.get(Vector2i(x,y),[]))
			others.append_array(t.cars)
			for other in others:
				if other.serial<=car.serial or p.distance_squared_to(other.pos)>24.:continue
				if not t.contact.touches(p,car.axis,right,car.width-.017,car.extent-.03,other):continue
				if other.stationary:near_lots+=1
				else:crashes+=1
				var key=Vector2i(car.serial,other.serial)
				if not overlaps.has(key):overlaps[key]=[tick/12.,p.round(),other.pos.round()]
	print("Grün ",pass_on_green," Gelb ",amber," Rot ",red," Wartende ",halted.size()," ",events)
	check(pass_on_green>12 and halted.size()>5,"Ampelfreigabe")
	check(red==0,"Rotlicht")
	print("3 min · Überschneidungen fahrend ",crashes," parkend ",near_lots," Paare ",overlaps.size())
	for i in mini(9,overlaps.size()):
		var pair=overlaps.keys()[i]
		print("Paar ",pair," ",overlaps[pair])
	check(near_lots==0,"Parkstände")
	check(crashes==0,"Vorfahrt")
	print("Zebrastreifen ",trips," Kontakte ",people)
	check(people==0 and trips>24,"Fußgängervorrang")
