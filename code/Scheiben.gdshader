shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Stadtlicht.gdshaderinc"
uniform sampler2D stadt: repeat_enable, filter_linear_mipmap;
uniform sampler2D abend: repeat_enable, filter_linear_mipmap;
uniform sampler2D taufilm:repeat_enable,filter_linear_mipmap;
uniform float spaet;
uniform float regen;
uniform float wischzeit=-1.;
uniform vec2 oeffnung=vec2(0.);
varying vec2 fenster;
varying vec3 feld;
varying vec3 wn;
varying vec3 pos;
varying vec3 local;
void vertex(){
 feld=vec3(UV,UV2.y);
 float drop=UV2.x==27.?(VERTEX.x<0.?oeffnung.x:oeffnung.y)*UV.y:0.;
 fenster=vec2(UV.x-drop,drop);
 local=VERTEX;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
// Das UV-Feld beschreibt die Frontscheibe jeweils in Armlängen.
// Der zeitliche Abstand zur Hin- oder Rückfahrt bestimmt die neue Benetzung.
float wet_arc(vec2 q){
 float r=length(q);
 if(r<.087 || r>1.015)return 1.;
 float angle=atan(q.y,q.x)-asin(clamp(.038/r,.0,.88))-.032;
 if(angle<-.017 || angle>1.531)return 1.;
 float t=acos(clamp(1.-2.*angle/1.515,-1.,1.))/TAU;
 float age=min(fract(wischzeit-t),fract(wischzeit+t));
 float damp=.048+.894*smoothstep(.071,.773,age);
 damp+=.076*pow(1.-abs(fract(r*107.)-.5),12.);
 return mix(damp,1.,smoothstep(.979,1.015,r));
}
void fragment(){
 vec3 n=normalize(wn);
 vec3 d=normalize(pos-CAMERA_POSITION_WORLD);
 float beads=.0;
 if(fenster.y>.0 && fenster.x<.0)discard;
 float near_view=1.-smoothstep(2.6,8.5,distance(pos,CAMERA_POSITION_WORLD));
 if(regen>.01 && near_view>.0){
  float film=1.;
  vec2 pane=vec2(local.x+.843*(local.y+fenster.y),local.z-.83*(local.y+fenster.y));
  if(feld.z>.0){
   pane=feld.xy*.526;
   if(wischzeit>=.0)film=min(wet_arc(feld.xy),wet_arc(feld.xy-vec2(feld.z,0.)));
  }
  vec3 rain=texture(taufilm,pane*1.638).rgb;
  vec3 u=normalize(cross(n,abs(n.y)>.93?vec3(.8,0.,.2):vec3(0.,1.,0.)));
  vec2 slope=(rain.rg-.502)*regen*near_view*film;
  n=normalize(n+.615*(u*slope.x+cross(n,u)*slope.y));
  beads=rain.b*near_view*film;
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
 vec3 tint_rgb=street.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
 tint_rgb=sqrt(max(tint_rgb,vec3(0.)));
#endif
 light=mix(light,tint_rgb*(.634+.521*tint_rgb),.938*street.a);
 ALBEDO=vec3(.021,.048,.067);
 EMISSION=(.654+.575*surf)*light*vec3(.694,.846,.927)*(.947-regen*.13);
 ROUGHNESS=.146;
 SPECULAR=.41;
 // Bei senkrechtem Blick bleibt die vordere Seitenscheibe klarer.
 float front_window=1.-smoothstep(.54,.91,local.z);
 float tint=.487-.192*front_window*(1.-.29*spaet);
 ALPHA=min(.971,tint+(.905-tint)*surf+regen*.034+beads*.284);
 // Heizleiter folgen der gewölbten Heckscheibe. An der Grenze der
 // Pixelauflösung weich ausblenden, damit in Bewegung keine Linien flackern.
 float lane=(local.y+.008*local.x*local.x)*41.41;
 float line_width=clamp(fwidth(lane),.005,.452);
 float wire=1.-smoothstep(.0,.023+line_width*.62,abs(fract(lane)-.5));
 float frame=(1.-smoothstep(.438,.526,abs(local.x)))*smoothstep(.816,1.,local.z);
 float filament=frame*wire*(1.-smoothstep(.127,.414,line_width))*.32;
 ALPHA=mix(ALPHA,.95,filament);
 EMISSION=mix(EMISSION,vec3(.21,.149,.106),filament);
 ALBEDO=mix(ALBEDO,vec3(.247,.163,.107),filament);
 if(fenster.y>.0001){
  float kante=(1.-smoothstep(.0012,.0041+min(fwidth(fenster.x),.008),fenster.x));
  ALPHA=mix(ALPHA,.95,kante);
  EMISSION=mix(EMISSION,vec3(.438,.577,.566)*(1.-.56*spaet),kante);
 }
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=mix(nordfarbe(EMISSION),EMISSION,.115);
}
