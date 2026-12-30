extends RefCounted

# Haltzeichen am Fahrbahnrand. Erst Reaktionszeit, dann weicher Aufbau des
# Bremsdrucks, konstante Verzögerung und sanftes Lösen vor dem Stillstand.
var initial:=.0
var peak:=.0
var rise:=.0
var lag:=.0
var span:=.0
var elapsed:=.0

func begin(car,observer:Vector2,wet:bool):
	initial=car.speed
	elapsed=.0
	var ahead:float=(observer-car.pos).dot(car.axis)
	var desired=clampf(ahead,.0,15.2)
	var response=.192 if wet else .158
	var maximum=5.19 if wet else 6.01
	var ramp=.396 if wet else .341
	var minimal=2.69 if wet else 2.97
	var space=desired-initial*(response+.5*ramp)
	peak=clampf(initial*initial/(2.*maxf(space,.001)),minimal,maximum)
	rise=minf(ramp,initial/peak)
	span=initial/peak+rise
	# Bei viel Vorlauf bis zur Person rollen. Ein Hindernis, eine Kurve
	# oder eine rote Ampel kann diese Obergrenze jederzeit weiter senken.
	lag=clampf(desired/maxf(.25,initial)-.5*span,response,1.33)

func sample(dt:float)->float:
	var x=elapsed+.5*dt-lag
	elapsed+=dt
	if x<=0.:return initial
	if x>=span:return 0.
	if x<rise:return initial-.5*peak*x*x/rise
	if x>span-rise:
		var rest=span-x
		return .5*peak*rest*rest/rise
	return initial-peak*(x-.5*rise)
