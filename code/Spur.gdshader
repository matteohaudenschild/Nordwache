shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D gummi:repeat_enable,filter_linear_mipmap;
uniform float sekunden=0.;
varying vec4 daten;
void vertex(){daten=INSTANCE_CUSTOM;}
void fragment(){
 vec2 uv=vec2(UV.x,UV.y*daten.z);
 vec3 pattern=texture(gummi,uv).rgb;
 float alt=sekunden-daten.x;
 float gischt=mix(pattern.g,pattern.r,daten.w);
 float life=mix(67.,7.,daten.w);
 float density=gischt*daten.y*(1.-smoothstep(life*.56,life,alt));
 ALBEDO=mix(vec3(.037,.038,.045),vec3(.133,.169,.193),daten.w);
 ALPHA=density;
 ALBEDO=nordfarbe(ALBEDO);
}
