extends RefCounted

# Die Stufe in den Einstellungen ist immer die Obergrenze. In der 3D-Ansicht
# bleiben Auflösung und UI unverändert. Nur längere Einbrüche zählen.
var enabled:=true
var current:=1
var frames:=0
var seconds:=0.
var slow:=0
var fast:=0
var recover:=10
var raised:=0

func reset(level:int):
	current=level
	frames=0
	seconds=0.
	slow=0
	fast=0
	recover=10
	raised=0

func sample(dt:float,ceiling:int,limit:int)->bool:
	if not enabled or ceiling==0 or dt<=0.:return false
	frames+=1
	seconds+=minf(dt,.1)
	if seconds<1.:return false
	var fps:=float(frames)/seconds
	frames=0
	seconds=0.
	var cap:=float(mini(limit,60)) if limit>0 else 60.
	# Ein selbst gewähltes 30-Hz-Limit darf die Automatik nicht auslösen.
	var low:=minf(cap*.77,36.)
	var high:=minf(cap*.933,55.)
	if raised>0:raised-=1
	slow=slow+1 if fps<low else 0
	fast=fast+1 if fps>high else 0
	if current>0 and slow>=2:
		# Bei wechselnder Last nicht alle paar Sekunden hin und her schalten.
		if raised>0:recover=mini(90,recover*3)
		current-=1
	elif current<ceiling and fast>=recover:
		current+=1
		raised=9
	else:
		return false
	slow=0
	fast=0
	return true
