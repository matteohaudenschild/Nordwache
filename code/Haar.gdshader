shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_schlick_ggx, diffuse_burley;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D farbe:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform vec4 pigment:source_color=vec4(.16,.103,.08,1.);
uniform float staerke=.0;
uniform float streulicht=.0;
uniform float schwelle=.318;
void fragment(){
 vec4 map=texture(farbe,UV);
 vec3 n=normalize(NORMAL);
 float facing=clamp(dot(n,VIEW),.0,1.);
 float sheen=pow(max(.0,1.-facing),3.);
 float base=dot(map.rgb,vec3(.362,.511,.127));
 float glow=clamp(.557+base*2.15,.59,1.63);
 vec3 c=mix(map.rgb,pigment.rgb*glow,staerke);
 // Gedämpfter Schimmer entlang der Strähnen, auch hinter Autoglas.
 float strand=clamp(.358+map.a*.662,.0,1.);
 float distant=smoothstep(2.,11.,length(VERTEX));
 c=mix(c,nordfarbe(vec3(.083,.067,.057)),.067);
 float occ=.426+.574*COLOR.a;
 c*=occ;
 ALBEDO=c*(.94+.111*strand);
 AO=.586+.414*COLOR.a;
 EMISSION=c*(.061+.143*sheen+streulicht*.679)+nordfarbe(vec3(.052,.073,.102))*sheen;
 ROUGHNESS=.578+.131*(1.-strand);
 SPECULAR=.144*occ;
 // Am Ansatz bleibt auch die feine Deckung der originalen
 // Haartextur erhalten. Der dichte Kern schreibt vor dem Farbdurchgang
 // in den Tiefenpuffer, einzelne Haarspitzen bleiben durchscheinend.
 float width=mix(.309,.127,distant);
 float mid=mix(schwelle+.054,.196,distant);
 ALPHA=smoothstep(max(.013,mid-width),mid+width,map.a);
}
