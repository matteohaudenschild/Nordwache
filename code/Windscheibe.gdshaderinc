#include "res://code/Farbraum.gdshaderinc"
uniform float hub=0.;
uniform float spaet=0.;
uniform float offset=0.;
uniform bool fein=true;
uniform bool nass=false;
uniform vec4 lauf=vec4(.0);
uniform sampler2D lippen:repeat_disable,filter_nearest;
uniform sampler2D glasregen:repeat_enable,filter_linear_mipmap;
#ifdef BRECHUNG
uniform sampler2D himmel:hint_screen_texture,filter_linear,repeat_disable;
#endif
varying flat float seite;
varying vec3 blick;
varying vec2 p;
varying vec3 punkt;

void vertex(){
 seite=abs(NORMAL.x)>.7?sign(VERTEX.x):0.;
 p=vec2(VERTEX.x,dot(VERTEX.yz-vec2(.905,-1.046),vec2(.55937,.82892)));
 if(seite!=0.)p=vec2(VERTEX.z,VERTEX.y);
 punkt=VERTEX;
 blick=VERTEX-(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz)*mat3(MODEL_MATRIX);
}

// Zeit seit dem letzten Überstreichen der Gummilippe in beiden Richtungen.
// Der Wert 255 bedeutet außerhalb der Reichweite. An den Überschneidungen
// beider Wischfelder zählt immer die jüngere der beiden Bewegungen.
vec3 field(vec2 q){
 vec3 area=textureLod(lippen,q/vec2(1.632,.991)+vec2(.5,.0),.0).rgb;
 vec2 pass=area.rg*(255./504.);
 vec2 age=min(fract(hub-pass),fract(hub+pass))+step(vec2(.994),area.rg);
 float dt=min(age.x,age.y);
 float clean=smoothstep(.029,.693,dt*(1.+lauf.w*.466));
 float haze=area.b*(1.-smoothstep(.043,.491,dt));
 return vec3(.038+.962*clean,haze,.782*(1.-smoothstep(.0,.028,dt)));
}

// Normalen von zusammenlaufenden Tropfen, dazu Maske und Alter.
// Die Phasen stammen aus der jeweiligen Tropfenfläche und bleiben
// bei einer Kameradrehung an der Scheibe verankert.
vec3 film(vec2 q,float phase,float humidity){
 vec4 height=texture(glasregen,q);
 float t=fract(phase+height.a/max(.002,height.b));
 float show=smoothstep(.009,.058,t)*(1.-smoothstep(.679,1.,t));
 float visible=show*(1.-smoothstep(humidity*.872,.076+humidity*.872,t));
 return vec3(2.*(height.rg-128./255.),height.b)*visible;
}

void fragment(){
 vec3 tint=mix(vec3(.44,.596,.643),vec3(.232,.309,.442),spaet);
 float opacity=.017;
 float frit=.0;
 bool front=seite==0.;
 if(front){
  float bottom=1.-smoothstep(.005,.174,p.y);
  float top=smoothstep(.637,.933,p.y);
  float edge=min(min(.795-.154*p.y-abs(p.x),p.y-.014),.939-p.y);
  float socket=length((p-vec2(-.181,.833))*vec2(1.,.693))-.081;
  edge=min(edge,socket);
  float radius=1.-smoothstep(.002,.047,edge);
  float dotmask=length(fract(p*132.)-.5);
  float blur=clamp(fwidth(p.x)*53.,.017,.249);
  frit=max(1.-smoothstep(-.001,.005,edge),(1.-smoothstep(.341*radius-blur,.413*radius+.061+blur,dotmask))*radius);
  opacity=.011+bottom*.095+top*.118;
  if(fein){
   vec3 v=reflect(blick,vec3(.0,-.82892,.55937));
   vec3 panel=punkt+v*((punkt.y-.904)/max(.134,-v.y));
   float vent=1.-smoothstep(.019,.032,abs(panel.z+.954));
   float width=1.-smoothstep(.531,.557,abs(panel.x));
   float dash=1.-smoothstep(.077,.132,abs(panel.z+.82));
   float grain=step(.16,fract(panel.x*48.));
   opacity+=((.019+.026*dash)-vent*width*(.022+.021*grain))*smoothstep(-1.06,-.88,panel.z)*(1.-smoothstep(-.712,-.51,panel.z))*(1.-spaet*.572);
  }
 }else{
  float edge=1.-abs(dot(normalize(blick),vec3(seite*.964,.266,.0)));
  opacity+=.053*edge*edge;
 }
 vec3 bead=vec3(.0);
 if(nass){
  vec3 wet=front?field(p):vec3(1.,0.,0.);
  vec2 pane=(front?p:vec2(p.x*seite+.113,p.y))*(1./.68);
  bead=film(pane,offset*.65,wet.x);
  if(fein){
   vec2 flow=front?lauf.xy:vec2(lauf.z*seite,lauf.y+.167);
   vec2 uv=pane*vec2(1.116,.771)+flow+vec2(.539,.037);
   vec3 sliding=film(uv,offset*.325,wet.x*.954);
   bead+=sliding*(front?.744:.891);
   bead+=film(pane.yx*2.08+vec2(.136,.477),offset*1.275,wet.x).yxz*.381;
  }
  bead.z=clamp(bead.z,.0,1.);
  vec2 gradient=clamp(bead.xy,vec2(-1.),vec2(1.));
  float rim=dot(gradient,gradient);
  float glare=(front?.949:.711)*(1.-spaet*.296);
  float glint=smoothstep(.11,.76,dot(gradient,vec2(-.241,-.97)));
  float shade=smoothstep(.137,.882,gradient.y);
  vec3 gleam=mix(vec3(.865,.918,.953),vec3(.739,.817,.912),spaet);
  tint=mix(tint+.042,vec3(.084,.145,.176),clamp(bead.z*.611+shade*.81,.0,1.));
  tint+=gleam*glare*(glint*1.142+rim*.166+wet.y*.596);
  opacity+=wet.x*.016+wet.y*.091+wet.z*.019+bead.z*.212+rim*.095+glint*.304*glare;
 }
 vec3 color=nordfarbe(tint);
#ifdef BRECHUNG
 // Die gekrümmte Oberfläche verschiebt die Bildquelle. Die Gummilippe
 // und der lackierte Rahmen bleiben vor dem freigewischten Bereich.
 vec2 bend=bead.xy;
 if(!front)bend.x*=sign(seite);
 vec2 slope=vec2(bend.x,-bend.y)*vec2(.00815,.01429);
 vec3 patch=textureLod(himmel,clamp(SCREEN_UV+slope,vec2(.001),vec2(.999)),.0).rgb;
 float refraction=min(.687,.687*bead.z);
 color=mix(color,patch,refraction*(1.-.459*opacity));
 opacity+=refraction*(1.-opacity)*.723;
#endif
 ALBEDO=mix(color,nordfarbe(vec3(.021,.031,.048)),frit);
 ALPHA=clamp(opacity+frit,.0,.974);
}
