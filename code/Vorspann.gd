extends Control
# Die Schritte entsprechen den tatsächlich aufgebauten Teilen der Szene.
const MARKE=preload("res://art/start.png")
const SCHRIFT=preload("res://fonts/IBMPlexMono-Medium.ttf")
const TEXT=["Stadt und Straßen", "Fahrzeuge und Personen", "Cockpit und Lack", "Wetter und Beleuchtung", "Außenansicht", "Regen am Tor", "Park und Brunnen", "Spiegelungen im Teich", "Ufer und Kanal", "Wachpult", "Dienstanzeige", "Hauptmenü"]
var stage:=0
var renderer:=""
const HINWEIS=preload("res://fonts/Barlow-Regular.ttf")

func _ready():
	renderer="Vulkan" if RenderingServer.get_current_rendering_driver_name()=="vulkan" else "Kompatibilitätsmodus"

func advance(to:int):
	stage=to
	queue_redraw()
	# Funktioniert auch auf einem minimierten Fenster ohne frame_post_draw.
	await get_tree().process_frame
	await get_tree().process_frame

func _draw():
	var center=size*.5-Vector2(0.,maxf(0.,30.-.12*(size.y-810.)))
	var scale_boot=clampf(get_viewport_rect().size.x/maxf(1.,get_window().size.x),.8,1.35)
	var dim=MARKE.get_size()*scale_boot
	draw_rect(Rect2(Vector2.ZERO,size),Color("06111a"))
	draw_texture_rect(MARKE,Rect2((center-dim*.5).round(),dim),false)
	var y=center.y+.359*dim.y
	var spacing=312./TEXT.size()
	for i in TEXT.size():
		draw_rect(Rect2(center.x-154.+i*spacing,y,spacing-4.,3.),Color("68e5d4") if i<=stage else Color("203443"))
	var title=TEXT[stage].to_upper()
	draw_string(SCHRIFT,Vector2(center.x-280.,y+34.),title,HORIZONTAL_ALIGNMENT_CENTER,560,16,Color("d4e5e9"))
	var hint="Beim ersten Start kann die Grafikvorbereitung einige Minuten dauern."
	draw_string(HINWEIS,Vector2(center.x-495.,y+77.),hint,HORIZONTAL_ALIGNMENT_CENTER,990,19,Color("95afbc"))
	var driver=renderer.to_upper()
	draw_string(SCHRIFT,Vector2(26.,size.y-25.),driver,HORIZONTAL_ALIGNMENT_LEFT,460,14,Color("638898"))
	var version="V "+str(ProjectSettings.get_setting("application/config/version",""))
	draw_string(SCHRIFT,Vector2(size.x-271.,size.y-25.),version,HORIZONTAL_ALIGNMENT_RIGHT,245,14,Color("638898"))
