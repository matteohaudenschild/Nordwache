extends Node2D
# Positionsänderungen bei der Mausbewegung benötigen kein neues Layout.
const FONT=preload("res://fonts/IBMPlexMono-Medium.ttf")
const INK=Color("071726e6")
const YELLOW=Color("ffcb73")
var dist:=-1
var side:=0
var player:=false
func point(where:Vector2,value:int,arrow:int):
	visible=true
	position=where
	if dist!=value or side!=arrow:
		dist=value
		side=arrow
		queue_redraw()

func _draw():
	if player:
		draw_circle(Vector2.ZERO,11.,Color("082532bc"),true,-1,true)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-10),Vector2(7,7),Vector2(0,3),Vector2(-7,7)]),Color("62e4cd"))
		return
	if dist<0:return
	draw_circle(Vector2.ZERO,14.,INK,true,-1,true)
	if side!=0:
		draw_line(Vector2(-9*side,0),Vector2(9*side,0),YELLOW,2.4,true)
		draw_polyline(PackedVector2Array([Vector2(2*side,-7),Vector2(9*side,0),Vector2(2*side,7)]),YELLOW,2.4,true)
	else:
		draw_arc(Vector2(0,-2.7),6.7,2.50,6.91,22,YELLOW,2.,true)
		draw_polyline(PackedVector2Array([Vector2(-5.41,1.12),Vector2(0,9.63),Vector2(5.44,1.12)]),YELLOW,2.,true)
		draw_circle(Vector2(0,-2.7),2.1,YELLOW)
	var label:=str(dist)+" m"
	draw_rect(Rect2(-27.,17.,54.,24.),INK)
	draw_string(FONT,Vector2(-27.,35.),label,HORIZONTAL_ALIGNMENT_CENTER,54.,15,YELLOW)
