extends Control
# Die vier Schritte entsprechen den tatsächlich aufgebauten Teilen der Szene.
const MARKE=preload("res://art/start.png")
const SCHRIFT=preload("res://fonts/IBMPlexMono-Medium.ttf")
const TEXT=["Stadt und Straßen", "Fahrzeuge und Verkehr", "Bordelektronik und Wetter", "Dienststelle"]
var stage:=0

func advance(to:int):
	stage=to
	queue_redraw()
	# Funktioniert auch auf einem minimierten Fenster ohne frame_post_draw.
	await get_tree().process_frame
	await get_tree().process_frame

func _draw():
	var center=size*.5
	var scale_boot=clampf(get_viewport_rect().size.x/maxf(1.,get_window().size.x),.8,1.35)
	var dim=MARKE.get_size()*scale_boot
	draw_rect(Rect2(Vector2.ZERO,size),Color("06111a"))
	draw_texture_rect(MARKE,Rect2((center-dim*.5).round(),dim),false)
	var y=center.y+.39*dim.y
	for i in 4:
		draw_rect(Rect2(center.x-154.+i*78.,y,74.,3.),Color("68e5d4") if i<=stage else Color("203443"))
	draw_string(SCHRIFT,Vector2(center.x-280.,y+37.),TEXT[stage].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,560,16,Color("aec6d0"))
