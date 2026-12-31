extends RefCounted

# Höhen in Metern, Bilinearfilter über das vom C++-Bauer geschriebene
# Straßenraster. Die obere linke Ecke der ersten Zelle liegt bei -256 / -231.
const SIDE=4096
const ZERO=128
const SCALE=8.
const MOUNT=.006
# Der unbelastete Reifen drückt sich im Stand am Kontaktfleck ein.
const STATIC=.0082
const DROP=MOUNT+STATIC
static var cells:PackedByteArray
static var film:PackedByteArray

static func prepare()->bool:
	if cells.is_empty():cells=FileAccess.get_file_as_bytes("res://art/fahrgrund.nord")
	if film.is_empty():film=FileAccess.get_file_as_bytes("res://art/wasserfilm.nord")
	return cells.size()==SIDE*SIDE and film.size()==2048*2048

# Dasselbe Höhen- und Abriebprofil wie in der Regenreflexion, über das
# Reifenprofil gefiltert und zwischen den Viertelmeterzellen interpoliert.
static func pool(p:Vector2)->float:
	var x=(p.x+256.)*4.-.5
	var z=(p.y+231.)*4.-.5
	var col=floori(x)
	var row=floori(z)
	if col<0 or col>=2047 or row<0 or row>=2047 or film.is_empty():return .0
	var at=row*2048+col
	var a=lerpf(film[at],film[at+1],x-col)
	var b=lerpf(film[at+2048],film[at+2049],x-col)
	return lerpf(a,b,z-row)/255.

static func traction(depth:float,speed:float)->float:
	return .777-depth*(.042+.091*smoothstep(7.,23.,speed))

static func level(p:Vector2)->float:
	var x=(p.x+256.)*SCALE-.5
	var z=(p.y+231.)*SCALE-.5
	var col=floori(x)
	var row=floori(z)
	if col<0 or col>=SIDE-1 or row<0 or row>=SIDE-1 or cells.is_empty():return .0
	var at=row*SIDE+col
	var a=lerpf(cells[at],cells[at+1],x-col)
	var b=lerpf(cells[at+SIDE],cells[at+SIDE+1],x-col)
	return .001*(lerpf(a,b,z-row)-ZERO)

static func contact(p:Vector2,curb:=.0)->float:
	var road=level(p)
	# Der Reifen trifft mit seiner Vorderkante auf den Rand. Steht die
	# Nabe schon über dem Gehweg, den Anstieg nicht ein zweites Mal addieren.
	return road+minf(curb,maxf(.0,.021-road))-DROP

static func seats(values:PackedFloat32Array,base:float,width:float)->Vector3:
	var tilt=(values[0]+values[2]-values[1]-values[3])/(base*2.)
	var lean=(values[2]+values[3]-values[0]-values[1])/(width*2.)
	return Vector3(tilt,(values[0]+values[1]+values[2]+values[3])*.25,lean)

# Die Aufstandsfläche folgt der Last am jeweiligen Rad. Alle Fahrzeuge
# verwenden dasselbe Material, auch bei unterschiedlich belasteten Achsen.
static func axis(i:int,delta:=.0)->Vector4:
	return Vector4(-1. if i<2 else 1.,clampf(STATIC+delta,.001,.052),float(i%2),.0)

# Laufflächenbreite aus den sechs Originalrädern in Radsatz.py.
const RUBBER={"dienst":.206552,"0":.206552,"1":.215781,"2":.225383,"3":.222521,"4":.226049}
static func width(key:String)->float:
	return RUBBER[key]
