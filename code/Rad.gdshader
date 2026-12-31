shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Stadtlicht.gdshaderinc"
uniform sampler2D stadt: repeat_enable, filter_linear_mipmap;
uniform sampler2D abend: repeat_enable, filter_linear_mipmap;
uniform sampler2D praegung: repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D lauf: repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D einsaetze: source_color, repeat_disable, filter_linear_mipmap;
uniform float spaet=0.;
uniform float regen=0.;
// Auf der linken Seite ist der ganze Radstern um 180° gespiegelt.
// Y ist die Eindrückung am Aufstandspunkt in Metern.
instance uniform vec4 achse=vec4(1.,.0082,0.,0.);
varying vec3 world;
varying vec3 normal_world;
varying vec3 across;
varying vec3 forward;
varying vec3 local;
varying flat float kind;
varying float vertical;
varying float footing;

vec2 drehen(vec2 p,vec2 arc){
 return vec2(arc.x*p.x-arc.y*p.y,arc.y*p.x+arc.x*p.y);
}

void vertex(){
 kind=round(UV2.x);
 vec2 up=normalize(vec2(MODEL_MATRIX[1].y,MODEL_MATRIX[2].y));
 // Die Richtung der Weltvertikalen im rotierenden Rad ist unmittelbar
 // der Gegenwinkel des Bremssattels. Sie bleibt auch bei Lenkeinschlag
 // und beim Interpolieren über +PI und -PI stetig.
 if(kind==40. || kind==41.){
  vec2 rot=up;
  if(achse.x<0.)rot=drehen(rot,vec2(cos(-2.344),sin(-2.344)));
  VERTEX.yz=drehen(VERTEX.yz,rot);
  NORMAL.yz=drehen(NORMAL.yz,rot);
 }
 local=VERTEX;
 vec3 n=NORMAL;
 footing=1.;
 if(kind==3. || kind==21.){
  float radius=UV2.y;
  float pressure=clamp(achse.y,.001,.052);
  float level=dot(VERTEX.yz,up);
  // Rillen bewahren am ebenen Aufstand ihre Tiefe. Die Verformung der
  // Flanke läuft bis zum Felgenhorn aus, die Nabe bleibt unverändert.
  float lane=abs(UV.x-.5)*2.;
  float curve=kind==3.?.0034*lane*lane:max(.006,radius-length(VERTEX.yz));
  float drop=-level*(radius-curve)/max(length(VERTEX.yz),.1)-radius+pressure;
  float push=max(.0,drop);
  float weight=smoothstep(radius-.119,radius-.019,-level);
  VERTEX.yz+=push*up;
  float side=smoothstep(.062,.101,abs(VERTEX.x));
  float soft=max(.0,pressure-.017);
  // Bei Druckverlust weicht die Seitenwand vor der breiteren
  // Aufstandsfläche aus. Das Felgenhorn selbst bleibt starr.
  float bulge=smoothstep(radius-.146,radius-.043,-level)*(1.-smoothstep(radius-.038,radius-.006,-level));
  float widen=min(.017,pressure)*.63*weight+soft*(.202*weight+.583*bulge);
  VERTEX.x+=sign(VERTEX.x)*widen*side;
  n.x+=sign(VERTEX.x)*bulge*soft*4.86*side;
  n.yz=mix(n.yz,-up*length(n.yz),.83*smoothstep(-.002,.002,drop));
  footing=.452+.548*smoothstep(.0,.046,radius-pressure+level);
 }
 vertical=dot(VERTEX.yz,up);
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 normal_world=normalize(MODEL_NORMAL_MATRIX*n);
 vec3 a,b;
 if(kind==3.){
  a=vec3(1.,0.,0.);
  b=vec3(.0,-local.z,local.y);
 }else{
  a=vec3(0.,0.,-1.);
  b=vec3(0.,-1.,0.);
 }
 vec3 t=MODEL_NORMAL_MATRIX*a;
 vec3 v=MODEL_NORMAL_MATRIX*b;
 across=t-normal_world*dot(t,normal_world);
 forward=v-normal_world*dot(v,normal_world);
}

vec3 reflex(vec3 r,float blur){
 vec2 uv=vec2(atan(r.x,r.z)/TAU+.79,.015+.963*acos(clamp(r.y,-1.,1.))/PI);
 vec3 c=spaet<.5?textureLod(stadt,uv,blur).rgb*vec3(.429,.478,.539):textureLod(abend,uv,blur+.35).rgb*vec3(.373,.343,.315);
 vec3 hdr=sqrt(max(c,vec3(0.))/(vec3(1.)+max(c,vec3(0.))));
 vec4 area=strassenlicht(world,r,spaet,blur);
 return mix(hdr,area.rgb,.35*area.a)*(1.-regen*.13);
}

void fragment(){
 vec3 n=normalize(normal_world);
 vec3 ray=normalize(world-CAMERA_POSITION_WORLD);
 vec3 ref=reflect(ray,n);
 float fr=pow(1.-clamp(-dot(ray,n),.0,1.),3.);
 float ao=(1.-.514*smoothstep(.136,.316,vertical))*footing;
 vec3 c=COLOR.rgb;
 float rough=.64;
 float metal=.0;
 float spec=.27;
 vec3 e=vec3(0.);
 float wet=regen;
 if(kind==3. || kind==21.){
  bool contact=kind==3.;
  vec3 layer=contact?texture(lauf,UV).rgb:texture(praegung,UV).rgb;
  vec2 slope=(layer.xy-.5)*2.;
  float ink=max(.0,layer.z-.384);
  float rim=length(UV-.5);
  float opening=contact?1.:smoothstep(.341,.389,rim);
  float strength=contact?.93:.813*opening;
  vec3 u=across*inversesqrt(max(.012,dot(across,across)));
  vec3 v=forward*inversesqrt(max(.012,dot(forward,forward)));
  n=normalize(n+strength*(u*slope.x+v*slope.y));
  ref=reflect(ray,n);
  float ambient=.448+.552*smoothstep(-.8,.835,n.y);
  float groove=contact?clamp(layer.z*1.063,.07,1.):1.;
  float sheen=contact?.018:.034;
  if(contact){
   c*=COLOR.a*(.497+.718*groove);
   c+=vec3(.034,.031,.024)*groove*groove;
   rough=.739+.165*(1.-groove)-wet*.28;
   ao*=.53+.47*groove;
  }else{
   float roll=smoothstep(.413,.489,rim);
   c*=COLOR.a*(1.027+.676*ink+.139*roll);
   c*=1.+.451*dot(slope,vec2(-.83,-.56))*opening;
   rough=.731-.131*ink-.223*wet+.063*roll;
   ao*=.76+.24*opening;
  }
  c*=.77+.23*ambient-.173*wet;
  spec=.243+.074*wet;
  e=vec3(.128,.134,.146)*ambient*(.411+.549*groove)*(1.-.788*spaet);
  e+=reflex(ref,2.1)*(.039+sheen+.154*fr+.114*wet)*groove;
 }else if(kind==4.){
  bool facing=c.r>.624;
  float dark=smoothstep(-.04,.101,local.x);
  float radius=length(local.yz);
  float band=sin(radius*3341.)*(1.-smoothstep(.00037,.00136,fwidth(radius)));
  float bright=clamp(.483+.42*n.y-.099*n.x,.137,1.);
  vec3 env=reflex(ref,facing?.517:1.276);
  c*=facing?.821+.093*band:.592+.183*bright;
  e=env*(facing?.449+.359*bright:.154+.292*bright);
  ao*=.547+.453*dark;
  metal=facing?.882:.734;
  spec=facing?.412:.357;
  rough=facing?.177+.043*band:.293;
 }else if(kind==37.){
  // Reibfläche, schmaler rostiger Rand und umlaufende Laufspuren.
  float r=UV.y;
  float edge=smoothstep(.581,.626,r)*(1.-smoothstep(.935,.988,r));
  float rings=sin(r*197.)*.054+sin(r*468.)*.031;
  rings*=1.-smoothstep(.003,.018,fwidth(r));
  float cut=abs(sin(UV.x*TAU*13.+r*1.59));
  float holes=(1.-smoothstep(.084,.153,cut))*(1.-smoothstep(.012,.026,abs(r-.838)));
  c=mix(vec3(.311,.265,.212),vec3(.63,.617,.594)+rings,edge);
  e=reflex(ref,1.96)*(.124+.147*edge);
  ao*=.839-.523*holes;
  metal=.727;
  spec=.331;
  rough=.594-.224*edge+rings*.51;
 }else if(kind==16. || kind==17.){
  vec4 part=texture(einsaetze,UV);
  ALBEDO=mix(part.rgb,nordfarbe(c),kind==16.?.0:.41)*ao;
  e=reflex(ref,1.031)*.167;
  metal=.73;
  spec=.31;
  rough=.224;
 }else{
  bool alloy=kind==36. || kind==41.;
  bool cover=kind==40.;
  c*=alloy?.847:1.;
  ao*=cover?.887:.719;
  metal=alloy?.877:(cover?.393:.346);
  rough=alloy?.297:(cover?.481:.646);
  e=reflex(ref,1.37)*(alloy?.422:(cover?.103:.064));
 }
 NORMAL=normalize(mat3(VIEW_MATRIX)*n);
 if(kind!=16. && kind!=17.)ALBEDO=nordfarbe(c)*ao;
 EMISSION=mix(nordfarbe(e),e,.031)*ao;
 METALLIC=metal;
 SPECULAR=spec;
 ROUGHNESS=rough;
 AO=ao;
}
