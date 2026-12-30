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
const GEAR=3.93

static func stage(turn:float,side:float)->float:
	var start=.675 if turn*side<.0 else 1.314
	return smoothstep(start,start+.655,absf(turn))

static func hold(turn:float,side:float)->float:
	return turn-signf(turn)*stage(turn,side)*1.54
