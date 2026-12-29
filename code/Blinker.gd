extends RefCounted
# Logische Seite in Fahrzeugkoordinaten, von der Fahrtrichtung unabhängig.
var selection:=0
var active:=0
var changed:=0
var phase:=0.
var steering_seen:=false
var blind:=0
var side_check:=0.
var display_state:=-9
var prev_l:=-1
var prev_r:=-1

func reset():
	selection=0
	active=0
	steering_seen=false
	phase=0.
	blind=0
	side_check=0.

func toggle(side:int):
	selection=0 if selection==side else side
	steering_seen=false
	phase=.0
	side_check=.0

func outside(b)->int:
	# Handblinker erhalten den gemeinsamen Zeittakt im Innen- und Außenraum.
	if not b.driving:return 0
	if active==2:return 4
	return 3*active

func mirror(b):
	var left=0
	var right=0
	var forward=b.forward(b.car_angle)
	for c in b.street_cars:
		if c.stationary or not c.model.visible:continue
		var r=c.pos-b.car_pos
		var x=forward.cross(r)
		var y=forward.dot(r)
		if absf(x)<1.39 or absf(x)>4.69 or y>1.3:continue
		if y< -6.2 and y+maxf(.0,c.axis.dot(forward)*c.speed-b.speed)*1.32< -3.1:continue
		if x<0.:left=1
		else:right=1
	blind=left+right*2
	if left==1 and selection==-1:left=2
	if right==1 and selection==1:right=2
	if left!=prev_l:
		b.k.materials.spiegel_l.set_shader_parameter("toter_winkel",float(left))
		prev_l=left
	if right!=prev_r:
		b.k.materials.spiegel_r.set_shader_parameter("toter_winkel",float(right))
		prev_r=right

func step(b,dt:float):
	if selection!=0 and selection!=2:
		if selection*b.motor.lock>.163 and absf(b.speed)>.44:steering_seen=true
		if steering_seen and selection*b.motor.lock<.052:selection=0
	var requested=2 if b.collision_timer>.0 else selection
	var shown=requested if phase<.352 else 0
	if active!=shown:
		active=shown
		if requested!=0:changed+=1
	phase=fposmod(phase+dt,.731) if requested!=0 else 0.
	if active!=display_state:
		b.k.materials.instrumente.set_shader_parameter("anzeige",float(active))
		display_state=active
	side_check-=dt
	if side_check<=.0:
		side_check=.083
		mirror(b)
