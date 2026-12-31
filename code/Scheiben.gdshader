shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Stadtlicht.gdshaderinc"
#include "res://code/Verformung.gdshaderinc"
uniform sampler2D stadt: repeat_enable, filter_linear_mipmap;
uniform sampler2D abend: repeat_enable, filter_linear_mipmap;
uniform sampler2D taufilm:repeat_enable,filter_linear_mipmap;
uniform sampler2D lackspuren:repeat_disable,filter_linear_mipmap;
uniform vec4 sprung_vorn=vec4(0.);
uniform vec4 sprung_hinten=vec4(0.);
uniform float spaet;
uniform float regen;
uniform float wischzeit=-1.;
uniform float heckzeit=-1.;
uniform vec2 oeffnung=vec2(0.);
varying vec2 fenster;
varying vec3 feld;
varying vec3 wn;
varying vec3 pos;
varying vec3 local;
#include "res://code/Scharnier.gdshaderinc"
void vertex(){
 feld=vec3(UV,UV2.y);
 local=VERTEX;
 if(feld.z< -1.5)verformen(VERTEX,NORMAL);
 float drop=UV2.x==27.?(VERTEX.x<0.?oeffnung.x:oeffnung.y)*UV.y:0.;
 fenster=vec2(UV.x-drop,drop);
 if(UV2.x==27.){
  if(UV2.y<-.5){
   float offen=abs(VERTEX.x>0.?tueren.w:tueren.y);
   if(offen<.001)VERTEX=vec3(0.);
   feld.z=-.1-clamp(offen,.0,1.);
  }
  schwenken(VERTEX,NORMAL);
 }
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
// Der Heckwischer macht einen Doppelschlag je drei Frontzyklen.
// Aus der Zeit seit dem letzten Überstreichen entsteht eine trockene
// Spur, die in der Schaltpause wieder vollständig mit Tropfen bedeckt ist.
float rear_arc(vec2 q,float radius){
 if(heckzeit<.0 || heckzeit>1.91)return 1.;
 float r=length(q);
 if(r<.043 || r>radius+.006)return 1.;
 float a=atan(q.y,q.x)-.026993-asin(clamp(.010996/r,.0,.87));
 if(a<-.009 || a>2.767)return 1.;
 float t=acos(clamp(1.-2.*a/2.754,-1.,1.))/TAU;
 float age=min(mod(heckzeit-t+3.,3.),mod(heckzeit-1.+t+3.,3.));
 float damp=.046+.954*smoothstep(.047,.906,age);
 damp+=.048*pow(1.-abs(fract(r*317.)-.5),12.);
 float edge=smoothstep(.043,.048,r)*(1.-smoothstep(radius-.003,radius+.004,r));
 return mix(1.,min(damp,1.),edge);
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
  if(feld.z< -1.32 && feld.z> -1.48 && abs(local.x)<.342){
   float h=local.y-feld.x;
   float t=h*(feld.x>1.18?1.082588+h*(.13483-h*.270794):
      (feld.x<1.09?1.009192+h*(.002032+h*.015782):1.40019+h*(.549254+h*3.799009)));
   film=rear_arc(vec2(-local.x,t),feld.y);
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
 if(feld.z< -3.5){
  // Zusammenhängende Außenhaut vor den Projektoren und dem Tagfahrlicht.
  float seal=1.-smoothstep(.043,.079,COLOR.a);
  float inset=1.-smoothstep(.012,.036,abs(COLOR.a-.114));
  float flute=sin(feld.x*681.+.848*sin(13.*feld.y));
  float detail=1.-smoothstep(.0012,.007,fwidth(feld.x));
  float lens=.989+.038*flute*detail*inset;
  float edge=1.-smoothstep(.007,.062,abs(feld.y-.829));
  ALBEDO=mix(vec3(.067,.098,.112),vec3(.039,.042,.054),seal);
  ALPHA=mix(.124+.597*surf+.093*beads+.047*edge,.757,seal);
  EMISSION=light*vec3(.867,.955,1.027)*(.943+.214*surf)*lens*(1.-.953*seal+.247*inset);
  ROUGHNESS=.089+.112*seal+.072*inset;
  SPECULAR=.493;
 }else if(feld.z< -2.5){
  // UV-Mitte und Breite des Lichtleiters folgen der örtlichen Wölbung.
  // Auf dem Klarglas bewegt sich der Reflex unabhängig von der Quelle.
  vec2 qp=feld.xy;
  float edge=min(min(qp.y,1.-qp.y),2.72*min(qp.x,1.-qp.x));
  float seal=1.-smoothstep(.0,.034,edge);
  float flute=sin(542.*qp.x+.311*sin(31.*qp.y));
  float nearflute=1.-smoothstep(.0012,.008,fwidth(qp.x));
  float gloss=.977+.053*flute*nearflute;
  float broken=leuchtkraft(local);
  ALBEDO=vec3(.039,.017,.024)*(.722+.437*seal);
  float coat=(.14+.635*surf+.114*beads);
  float fade=.472+.528*broken;
  ALPHA=mix(coat,.311,seal)*fade;
  EMISSION=light*vec3(1.,.876,.823)*(.934+.321*surf)*gloss;
  ROUGHNESS=.092+.041*seal+.393*(1.-broken);
  SPECULAR=.557;
 }else if(feld.z< -1.5){
  // Klarglas über den Scheinwerfern ohne die Scheibentönung.
  float rim=max(abs(feld.x-.5),abs(feld.y-.5));
  float seal=smoothstep(.467,.5,rim);
  float coat=(.119+.642*surf+.132*beads);
  vec3 lip=vec3(.113,.149,.174);
  ALBEDO=mix(vec3(.016,.039,.061),lip,seal*.72);
  ALPHA=mix(coat,.51,seal);
  EMISSION=light*vec3(.921,.957,1.06)*(.81+.462*surf)*(1.-.49*seal);
  ROUGHNESS=.102;
  SPECULAR=.56;
 }
 // Nur die äußere Streuscheibe splittert. In der Mitte ist der
 // Kunststoff matt, die Bruchkanten reflektieren den hellen Himmel.
 if(feld.z< -2.5 && anzahl>0){
  float loss=1.-leuchtkraft(local);
  if(loss>.002){
   vec4 hits=feld.z< -3.5?sprung_vorn:sprung_hinten;
   vec2 point=local.x<.0?hits.xy:hits.zw;
   vec2 delta=vec2(abs(local.x),local.y)-point;
   float a=3.817*point.x+5.73*point.y+.945*sign(local.x);
   float sn=sin(a),cs=cos(a);
   vec2 rel=mat2(vec2(cs,sn),vec2(-sn,cs))*delta;
   vec2 atlas=rel*vec2(1.,2.)/(.289+.551*loss);
   float radius=length(delta);
   float level=clamp(log2(max(.001,512.*length(fwidth(atlas)))),.0,4.);
   vec3 trace=textureLod(lackspuren,clamp(atlas+.5,.003,.997),level).rgb;
   float distance_loss=1.-smoothstep(.109,.251,length(atlas*vec2(1.,.5)));
   float fracture=clamp((trace.b*(1.857+.477*level)+trace.r*.116)*distance_loss*sqrt(loss),.0,1.);
   float pit=1.-smoothstep(.002,.0084,radius-.006*loss*trace.g);
   float bruise=1.-smoothstep(.0,.034,radius-.008*trace.r);
   float chip=loss*(.778*pit+.215*bruise);
   float white=clamp(fracture*(.53+.671*trace.g)+.37*chip,.0,1.);
   float cut=clamp(chip+.87*white,.0,1.);
   vec3 edge=vec3(.85,.902,.941)*(.52+.591*trace.g);
   ALBEDO=mix(ALBEDO,edge,white);
   ROUGHNESS=mix(ROUGHNESS,.745,cut);
   ALPHA=mix(ALPHA,.95,cut);
   EMISSION=mix(EMISSION,(light*1.14+vec3(.14,.125,.11)*(1.-.676*spaet))*edge,cut);
   SPECULAR*=1.-.47*chip;
  }
 }
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=mix(nordfarbe(EMISSION),EMISSION,.115);
}
