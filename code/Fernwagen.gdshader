shader_type spatial;
render_mode specular_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform vec4 lackfarbe : source_color = vec4(0.);
uniform float spaet=0.;
#include "res://code/Verformung.gdshaderinc"
varying float ausfall;
varying float erhebung;
void vertex(){
 if(UV2.y<.0)UV2=vec2(.0,.747);
 ausfall=leuchtkraft(VERTEX);
 erhebung=verformen(VERTEX,NORMAL);
}
void fragment(){
 float t=UV2.x;
 vec3 c=nordfarbe(COLOR.rgb);
 if(t==1. && lackfarbe.a>.5)c=lackfarbe.rgb;
 if(t==2.)c=vec3(.165,.228,.273)+max(.0,NORMAL.y)*vec3(.10,.146,.19);
 ALBEDO=(t==2.?nordfarbe(c):c)*UV2.y*(1.-erhebung*.328);
 if(t==5.)EMISSION=vec3(.27+.78*spaet);
 if(t==7.)EMISSION=vec3(.39+.61*spaet,.025,.018);
 if(t==5. || t==7.)EMISSION*=ausfall;
 ROUGHNESS=.58;
}
