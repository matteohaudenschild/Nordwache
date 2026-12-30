shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D anzeige:source_color,repeat_disable,filter_linear;
void fragment(){
 vec2 d=min(UV,vec2(1.)-UV);
 float frame=smoothstep(.002,.026,min(d.x,d.y*.62));
 float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 float glass=.01+.106*edge;
 vec3 info=texture(anzeige,UV).rgb;
 float ref=smoothstep(.43,.75,UV.x*.34+(1.-UV.y));
 vec3 reflex=nordfarbe(vec3(.597,.821,.933)*(.057+.126*ref+edge*.121));
 ALBEDO=(info*(.997-glass)+reflex)*(.66+frame*.34);
}
