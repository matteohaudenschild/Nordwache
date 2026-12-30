extends RefCounted

# Die Stufe in den Einstellungen ist die Obergrenze. Bei großen Fenstern
# zuerst nur die 3D-Auflösung anpassen. Oberfläche und Text bleiben scharf.
# Die manuelle Pixelzahl hat auch bei automatischer Detailstufe Vorrang.
const RATIOS=[1.,.90,5./6.,.75,2./3.,.60,.55,.50]
var enabled:=true
var current:=1
var frames:=0
var seconds:=0.
var slow:=0
var tight:=0
var fast:=0
var recover:=10
var raised:=0
var contacts:=true
var selected:=0
var step:=0
var max_step:=0
var output:=Vector2i.ZERO

func reset(level:int):
	current=level
	contacts=true
	frames=0
	seconds=0.
	slow=0
	tight=0
	fast=0
	recover=10
	raised=0
	step=maxi(0,selected-1)

func size_changed(dims:Vector2i):
	if dims==output:return
	output=dims
	max_step=0
	if selected==0 and enabled:
		# Bei normalen Fenstern höchstens bis etwa 1056 × 594 gehen.
		# Keine Reduzierung auf kleinen Bildschirmen. Ein Pixel Differenz
		# durch die Skalierung des Fensters zulassen.
		for index in range(1,RATIOS.size()):
			if dims.y*RATIOS[index]<593. or dims.x*RATIOS[index]<869.:break
			max_step=index
		step=mini(step,max_step)
	frames=0
	seconds=.0
	tight=0
	fast=0
	slow=0

func set_size(choice:int,dims:Vector2i):
	selected=clampi(choice,0,RATIOS.size())
	output=Vector2i.ZERO
	reset(current)
	size_changed(dims)

func scale()->float:
	return RATIOS[step]

func label()->String:
	return ("Auto · " if selected==0 and enabled else ("Fest · " if selected!=0 else "Auto aus · "))+"%d %%"%roundi(100.*scale())

func sample(dt:float,ceiling:int,limit:int)->bool:
	if not enabled or (ceiling==0 and max_step==0) or dt<=0.:return false
	frames+=1
	seconds+=minf(dt,.1)
	if seconds<1.:return false
	var fps:=float(frames)/seconds
	frames=0
	seconds=0.
	var cap:=float(mini(limit,60)) if limit>0 else 60.
	# Ein selbst gewähltes 30-Hz-Limit darf die Automatik nicht auslösen.
	var low:=minf(cap*.77,45. if current==2 else 36.)
	var high:=minf(cap*.933,55.)
	if raised>0:raised-=1
	slow=slow+1 if fps<low else 0
	tight=tight+1 if fps<cap*.918 else 0
	fast=fast+1 if fps>(high if current<ceiling else cap*.981) else 0
	if selected==0 and step<max_step and tight>=2:
		if raised>0:recover=mini(120,maxi(17,recover)*3)
		# Große Einbrüche mit einem Schritt ausgleichen. Häufige
		# Änderungen der Texturgröße stören beim Fahren besonders.
		var wanted=scale()*pow(clampf(fps/cap,.32,.94),.824)
		step+=1
		while step<max_step and scale()>wanted+.024:step+=1
	elif current==2 and contacts and tight>=2 and fps>=cap*.59:
		# Bei mittlerer Überlast erst die zusätzlichen Schatten abgeben.
		# Auflösung der Spiegel, Bäume und Kantenglättung bleiben erhalten.
		if raised>0:recover=mini(120,maxi(17,recover)*3)
		contacts=false
	elif current>0 and slow>=2:
		if raised>0:recover=mini(90,recover*3)
		current-=1
	elif current<ceiling and fast>=recover:
		current+=1
		raised=9
	elif current==2 and not contacts and fast>=maxi(17,recover):
		contacts=true
		raised=14
	elif selected==0 and step>0 and fast>=maxi(17,recover):
		step-=1
		raised=14
	else:
		return false
	slow=0
	tight=0
	fast=0
	return true
