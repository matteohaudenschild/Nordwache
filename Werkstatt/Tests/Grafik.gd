extends SceneTree

var failed:=0
var checks:=0
var detail=preload("res://code/Leistung.gd").new()

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failed+=1
		print("FEHLER ",label)

func simulate(fps:int,duration:float,ceiling:int=1,cap:int=60)->int:
	var count:=0
	for i in roundi(duration*fps):
		if detail.sample(1./float(fps),ceiling,cap):count+=1
	return count

func _initialize():
	detail.reset(1)
	check(simulate(60,4.)==0 and detail.current==1,"Normale Last")
	check(simulate(15,1.)==0 and detail.current==1,"Einzelne kurze Spitze")
	check(simulate(60,5.)==0,"Erholung nach kurzer Spitze")
	check(simulate(27,4.)==1 and detail.current==0,"Langer Einbruch")
	check(simulate(29,6.)==0 and detail.current==0,"Untergrenze")
	check(simulate(43,15.)==0,"Kein Flackern bei mittlerer Last")
	check(simulate(60,11.)==1 and detail.current==1,"Rückkehr zur Vorgabe")
	check(simulate(18,4.)==1 and detail.current==0,"Erneuter Einbruch")
	check(simulate(60,21.)==0 and detail.current==0,"Hysterese nach zweitem Einbruch")
	check(simulate(60,12.)==1 and detail.current==1,"Zweite Erholung")
	detail.reset(1)
	check(simulate(30,8.,1,30)==0 and detail.current==1,"Begrenzung auf 30")
	check(simulate(15,5.,1,30)==1 and detail.current==0,"Langsame Hardware")
	check(simulate(30,12.,1,30)==1 and detail.current==1,"Erholung mit Begrenzung")
	detail.reset(2)
	check(simulate(28,6.,2,0)==2 and detail.current==0,"Zwei Stufen")
	check(simulate(90,25.,2,0)==2 and detail.current==2,"Fein wieder aktiv")
	detail.enabled=false
	check(simulate(14,15.,2,0)==0 and detail.current==2,"Ausgeschaltete Automatik")
	detail.enabled=true
	detail.reset(0)
	check(simulate(90,15.,0,0)==0 and detail.current==0,"Manuelle Obergrenze")
	print("Grafikautomatik ",checks," Prüfungen, ",failed," Fehler")
	quit(1 if failed>0 else 0)
