shader_type spatial;
render_mode unshaded;
#include "res://code/Farbraum.gdshaderinc"
uniform float sekunde=0.;
varying vec3 farbton;
varying float ein;
void vertex(){
 float zeit=mod(sekunde+floor(.5*UV.x)+.05,38.);
 vec3 schritt=vec3(step(17.,zeit),step(14.,zeit)-step(17.,zeit)+step(37.,zeit),1.-step(14.,zeit));
 ein=dot(schritt,COLOR.rgb);
 farbton=COLOR.r*vec3(1.,.112,.037)+COLOR.g*vec3(1.,.635,.022)+COLOR.b*vec3(.039,1.,.492);
}
void fragment(){
 vec2 uv=vec2(mod(UV.x,2.),UV.y)-.5;
 float r=length(uv);
 float mische=smoothstep(.486,.56,r);
 float punkt=1.-smoothstep(.0,.48,length(fract(uv*16.)-.5));
 float kern=1.-smoothstep(.01,.49,r);
 vec3 reflektor=vec3(.086,.119,.133)+farbton*.056+.071*max(0.,-uv.y);
 vec3 an=farbton*(.972+.116*punkt)+vec3(.51,.43,.325)*kern*kern;
 ALBEDO=mix(mix(reflektor,an,ein),vec3(.076,.097,.097),mische);
 ALBEDO=nordfarbe(ALBEDO);
}
