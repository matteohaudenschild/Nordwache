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
	detail.reset(2)
	check(simulate(41,3.,2)==1 and detail.current==2 and not detail.contacts,"Zusatzschatten zuerst reduzieren")
	check(simulate(52,13.,2)==0 and detail.current==2 and not detail.contacts,"Kein häufiges Umschalten")
	check(simulate(60,19.,2)==1 and detail.current==2 and detail.contacts,"Zusatzschatten bei freier Leistung")
	check(simulate(30,3.,2)==1 and detail.current==1,"Bei deutlicher Überlast direkt auf Ausgewogen")
	# Nach längerer Last zuerst die Zahl der Pixel ändern.
	detail.set_size(0,Vector2i(1920,1080))
	detail.reset(1)
	check(simulate(33,1.)==0 and detail.scale()==1.,"Einzelne langsame Sekunde in Full HD")
	check(simulate(33,2.)==1 and detail.current==1 and detail.scale()>=.55 and detail.scale()<=.60,"Auto hält Schatten und Spiegel")
	check(simulate(50,5.)<=1 and detail.current==1 and detail.scale()==.55,"Mindestgröße in Full HD")
	check(simulate(60,12.)==0 and detail.scale()==.55,"Kein Wechsel bei kurzem Leerlauf")
	check(simulate(60,7.)==1 and detail.scale()==.60,"Auflösung erholt sich")
	check(simulate(45,4.)==1 and detail.scale()==.55,"Erneute Belastung")
	check(simulate(60,36.)==0 and detail.scale()==.55,"Abstand nach zweitem Einbruch")
	detail.size_changed(Vector2i(1152,648))
	check(detail.scale()==1. and detail.max_step==0,"Kleines Fenster bleibt scharf")
	detail.set_size(0,Vector2i(1920,1080))
	for rate in [30,40,45,50,60]:
		check(simulate(rate,4.,1,rate)==0 and detail.scale()==1.,"Eigene FPS-Vorgabe "+str(rate))
	for size in [Vector2i(1440,810),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3840,2160)]:
		for mode in range(1,detail.RATIOS.size()+1):
			detail.reset(2)
			detail.set_size(mode,size)
			simulate(24,7.,2)
			check(detail.current==0 and detail.scale()==detail.RATIOS[mode-1],"Feste Vorgabe bei Last")
			simulate(83,27.,2)
			check(detail.current==2 and detail.step==mode-1,"Feste Vorgabe bei Entlastung")
		detail.set_size(0,size)
		simulate(29,9.,2)
		check(detail.current==0 and detail.step==detail.max_step and detail.scale()*size.y>=593.,"Starke Last "+str(size))
	detail.enabled=false
	detail.reset(2)
	detail.set_size(0,Vector2i(1920,1080))
	check(simulate(19,15.,2)==0 and detail.scale()==1.,"Automatik aus")
	print("Grafikautomatik ",checks," Prüfungen, ",failed," Fehler")
	quit(1 if failed>0 else 0)
