extends RefCounted

# Die Seriennummer bleibt bei Fahrerwechsel, Unfall und Neustart erhalten.
# 367 und 899 sind teilerfremd. Damit wiederholt sich die Ziffernfolge
# im gesamten Fuhrpark nicht. Das Kurierfahrzeug hat eine feste Kennung.
const FIRST="ABCDEFGJKLMNPRTUVWY"
const SECOND="ABCDEFGHJKLMNPRSTUVWXYZ"
const LETTERS="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const SERVICE="SN NW 21"
const COURIER=63

static func digits(serial:int)->Vector4:
	if serial==COURIER:return Vector4(LETTERS.find("K"),LETTERS.find("T"),43,2)
	var row=posmod(serial*13+2,FIRST.length())
	var column=posmod(serial*17+int(serial/13.)+5,SECOND.length())
	return Vector4(LETTERS.find(FIRST[row]),LETTERS.find(SECOND[column]),100+posmod(serial*367+389,899),posmod(serial,4))

static func label(code:Vector4)->String:
	return "B "+LETTERS[roundi(code.x)]+LETTERS[roundi(code.y)]+" "+str(roundi(code.z))
