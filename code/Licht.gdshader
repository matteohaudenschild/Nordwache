shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform float kern=.0;
void fragment(){
 vec2 uv=UV*2.-1.;
 float q=max(0.,1.-dot(uv,uv));
 float power=q*q*(.72+.28*q);
 float hot=pow(q,25.)*kern;
 ALBEDO=COLOR.rgb;
 ALPHA=(power+hot)*COLOR.a;
 ALBEDO=nordfarbe(ALBEDO);
}
