shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
// Feine Schleifspuren und leicht polierte Kanten der Handgeräte.
// Der Schliff bleibt in Modellkoordinaten, wenn die Hand sich dreht.
uniform sampler2D koernung : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 lokal;
void vertex(){
 lokal=VERTEX;
}
void fragment(){
 vec2 uv=vec2(lokal.x+lokal.y*.37+lokal.z*.25,lokal.y-lokal.z*.94+lokal.x*.14);
 vec2 p=texture(koernung,uv*vec2(4.4,1.161)).rg-.5;
 float kratzer=p.x*.91+p.y*.4;
 float glanz=1.-clamp(dot(NORMAL,VIEW),0.,1.);
 float kante=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
 float saum=1.-smoothstep(.0,.012,kante);
 vec3 metall=COLOR.rgb*(.929+kratzer*.76+glanz*.24);
 ALBEDO=metall+vec3(.11,.124,.138)*(saum*.519+glanz*glanz*.388);
 METALLIC=.459;
 SPECULAR=.401;
 ROUGHNESS=clamp(.441+kratzer*.377-saum*.151,.272,.651);
 ALBEDO=nordfarbe(ALBEDO);
}
