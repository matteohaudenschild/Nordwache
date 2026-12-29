shader_type spatial;
render_mode cull_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D raster : source_color, filter_linear_mipmap_anisotropic;
uniform float spaet;
varying float abstand;
void vertex(){
 abstand=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
}
void fragment(){
 vec4 tex=texture(raster,UV);
 float weit=smoothstep(12.,37.,abstand);
 vec3 grund=mix(vec3(.142,.278,.383),vec3(.10,.145,.20),spaet);
 float deckung=smoothstep(.08,.75,tex.a);
 ALBEDO=mix(grund,COLOR.rgb,deckung*.96+.04);
 EMISSION=grund*(1.-deckung)*.26;
 ALPHA=tex.a+weit*.28;
 ALPHA_SCISSOR_THRESHOLD=.275;
 ROUGHNESS=.5;
 METALLIC=.18;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
