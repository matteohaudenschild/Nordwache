shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Stadtlicht.gdshaderinc"
uniform sampler2D stadt: repeat_enable, filter_linear_mipmap;
uniform sampler2D abend: repeat_enable, filter_linear_mipmap;
uniform sampler2D taufilm:repeat_enable,filter_linear_mipmap;
uniform float spaet;
uniform float regen;
varying vec3 wn;
varying vec3 pos;
varying vec3 local;
void vertex(){
 local=VERTEX;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 n=normalize(wn);
 vec3 d=normalize(pos-CAMERA_POSITION_WORLD);
 float beads=.0;
 float near_view=1.-smoothstep(2.6,8.5,distance(pos,CAMERA_POSITION_WORLD));
 if(regen>.01 && near_view>.0){
  vec3 rain=texture(taufilm,vec2(local.x+.843*local.y,local.z-.83*local.y)*1.763).rgb;
  vec3 u=normalize(cross(n,abs(n.y)>.93?vec3(.8,0.,.2):vec3(0.,1.,0.)));
  vec2 slope=(rain.rg-.502)*regen*near_view;
  n=normalize(n+.615*(u*slope.x+cross(n,u)*slope.y));
  beads=rain.b*near_view;
  NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 }
 vec3 rr=reflect(d,n);
 vec2 p=vec2(atan(rr.x,rr.z)/TAU+.79,.015+.963*acos(clamp(rr.y,-1.,1.))/PI);
 float surf=pow(1.-clamp(abs(dot(n,d)),0.,1.),3.);
 vec3 h;
 if(spaet<.5)h=textureLod(stadt,p,.63).rgb;
 else h=textureLod(abend,p,.89).rgb*.58;
 vec3 light=sqrt(max(h,vec3(0.))/(2.27+h));
 vec4 street=strassenlicht(pos,rr,spaet,.472+.317*regen);
 light=mix(light,street.rgb*(.43+.786*street.rgb),.938*street.a);
 ALBEDO=vec3(.021,.048,.067);
 EMISSION=(.698+.53*surf)*light*vec3(.694,.846,.927)*(.947-regen*.13);
 ROUGHNESS=.146;
 SPECULAR=.41;
 // Bei senkrechtem Blick bleibt die vordere Seitenscheibe klarer.
 float front_window=1.-smoothstep(.54,.91,local.z);
 float tint=.362-.122*front_window*(1.-.33*spaet);
 ALPHA=min(.971,tint+(.905-tint)*surf+regen*.034+beads*.284);
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=mix(nordfarbe(EMISSION),EMISSION,.115);
}
