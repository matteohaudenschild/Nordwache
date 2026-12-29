shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D patina:repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D licht:repeat_disable,filter_linear_mipmap;
uniform float spaet=0.;
uniform float regen=0.;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec4 mixte=texture(patina,world.xz/16.);
 vec4 plan=texture(licht,(world.xz+vec2(256.,231.))/512.);
 vec4 speck=texture(patina,world.zx*.128);
 float edge=1.-smoothstep(.0,.126,min(UV.y,1.-UV.y));
 float wear=.28*plan.b+.167*edge+max(.0,.56-mixte.r)*.55+.25*speck.g;
 float scale=clamp(.65+.45*speck.a-wear,.23,.96)*(1.-mixte.g*.77);
 scale*=plan.r*(1.-plan.a*.35*(1.-spaet));
 ALBEDO=COLOR.rgb*scale*(1.-regen*.323);
 ROUGHNESS=.72-.375*regen;
 SPECULAR=.224;
 EMISSION=vec3(.89,.64,.31)*plan.g*spaet*.19;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
