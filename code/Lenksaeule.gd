extends RefCounted

# Mittelpunkt, Griffweite und Achsneigung nach der Skalierung in Blender.
# Die Hände und die sichtbaren Speichen drehen sich um dieselbe Welle.
const COLUMN={
	"dienst":[Vector3(-.370,.930142,-.116412),.174,.342020],
	"0":[Vector3(-.370,.930142,-.116412),.174,.342020],
	"1":[Vector3(-.352240,.904098,-.116678),.165,.326364],
	"2":[Vector3(-.352240,.881020,.016483),.165,.315903],
	"3":[Vector3(-.3478,1.000775,-.149467),.165,.336126],
	"4":[Vector3(-.429750,1.184608,-1.150076),.185,.567410]}
# Übersetzung der Lenksäule je Fahrzeug. Mit den jeweiligen Anschlägen
# ergibt sich ein Lenkradweg von 2,37 bis 2,75 Umdrehungen.
const RATIOS={"dienst":12.45,"0":12.4,"1":13.7,"2":12.3,"3":14.22,"4":15.82}
# Abflachung am unteren Segment wie in cpp/Innenraum.hpp.
const FLAT={"dienst":.257,"0":.418,"1":.123,"2":.166,"3":.34,"4":.014}
const STROKE=1.78
const RELEASE=.494
const RAMP=.15

# Beim Umgreifen führt die andere Hand das Rad weiter. Je halbem
# Abstand folgt ein Handwechsel, auch wenn mitten im Zug gegengelenkt
# wird. Wir rechnen mit dem vollen Winkel, nicht modulo einer Umdrehung.
static func phase(turn:float,side:float)->float:
	var start=.356 if turn*side<.0 else .356+.5*STROKE
	return maxf(.0,absf(turn)-start)/STROKE

static func travel(u:float)->float:
	var t=minf(1.,u/RELEASE)
	if t<RAMP:return .5*t*t/(RAMP*(1.-RAMP))
	if t>1.-RAMP:return 1.-.5*(1.-t)*(1.-t)/(RAMP*(1.-RAMP))
	return (t-.5*RAMP)/(1.-RAMP)

static func stage(turn:float,side:float)->float:
	var p=phase(turn,side)
	return travel(p-floorf(p))

static func hold(turn:float,side:float)->float:
	var p=phase(turn,side)
	var count=floorf(p)
	return turn-signf(turn)*STROKE*(count+travel(p-count))
