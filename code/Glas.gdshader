shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
#include "res://code/Frontglas.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform float spaet = 0.;
uniform float wagen = 0.;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float pane(vec2 uv,vec2 size,float r){
 vec2 d=abs(uv)-size;
 return 1.-smoothstep(-r,r,max(d.x,d.y));
}
// Raumtiefe hinter den Scheiben. Ein Teil der Fenster hat Rollos,
// ein Teil zeigt Deckenleuchten und die Profile der nächsten Achse.
vec3 office(vec2 uv,vec3 n,vec3 dir,float light,float rnd){
 float den=max(.094,abs(dot(n,dir)));
 vec2 slope=vec2(dot(dir,cross(vec3(0.,1.,0.),n)),-dir.y)/den;
 vec2 back=uv+slope*vec2(.678,.348);
 vec2 top=uv+slope*vec2(.269,.14);
 float ceiling=1.-smoothstep(-.003,.027,back.y);
 float led=pane(top-vec2(.48,.097),vec2(.376,.016),.012);
 float mullion=pane(back-vec2(.995,.5),vec2(.023,.452),.012);
 float wall=1.-pane(back-.5,vec2(.478,.489),.012);
 float shade=step(.49,rnd)*(1.-smoothstep(.0,.032,uv.y-(rnd-.5)*1.58));
 float aa=clamp(fwidth(uv.y)*27.,.0,1.);
 float slats=1.-.25*(1.-aa)*smoothstep(.61,.966,fract(uv.y*34.));
 float sunlight=1.-.536*spaet;
 vec3 backwall=vec3(.071,.15,.202)*(.65+.37*wall+ceiling*.48);
 backwall=mix(backwall,vec3(.29,.375,.417)*slats,shade);
 backwall*=sunlight*(1.-.56*mullion);
 vec3 desk=vec3(.788,.541,.313)*light*spaet;
 desk*=.21+.53*ceiling+.24*shade*slats+.073*wall;
 vec3 bulb=vec3(1.,.844,.605)*led*(.081+.74*light*spaet);
 return backwall+desk+bulb;
}
void fragment(){
 vec3 dir=normalize(world-CAMERA_POSITION_WORLD);
 vec3 n=normalize(wn);
 vec3 ref=reflect(dir,n);
 float fr=pow(max(0.,1.-abs(dot(n,dir))),3.);
 float kanten=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
 float edge=smoothstep(.002,.021,kanten);
 vec2 p=vec2(atan(ref.x,ref.z)/TAU+.79,acos(clamp(ref.y,-1.,1.))/PI+.012);
 p.y+=clamp((world.y-2.2)*.00072,-.01,.021)*(1.-wagen);
 p+=vec2(.0023*(UV.x-.5),.0014*(UV.y-.5))*(1.-wagen);
 vec3 umwelt;
 if(spaet<.5){
  vec3 hdr=textureLod(stadt,p,1.1-wagen*.58).rgb;
  umwelt=pow(1.-exp(-min(hdr,vec3(64.))*vec3(.289,.437,.632)),vec3(.53));
 }else{
  vec3 hdr=textureLod(abend,p,1.25-wagen*.78).rgb;
  umwelt=pow(1.-exp(-min(hdr,vec3(64.))*vec3(.237,.241,.293)),vec3(.58));
 }
 vec3 basis=COLOR.rgb*mix(vec3(.674,.80,.864),vec3(.198,.25,.375),spaet);
 float hell=step(.73,fract(sin(dot(floor(world*vec3(.307,.299,.307)),vec3(48.5,31.2,16.3)))*314.));
 float lamellen=smoothstep(.85,.96,fract(UV.y*26.));
 vec3 hintergrund=vec3(.756,.484,.222)*hell*spaet*(.8+lamellen*.21)*edge*(1.-wagen);
 vec3 scheibe=(basis*(.628-fr*.35)+umwelt*(.397+fr*.51))*(.71+.29*edge);
 scheibe=mix(scheibe,basis*.397+umwelt*vec3(.206,.272,.314)*(1.+fr*1.38),wagen);
 if(wagen<.5 && world.y>3.44 && abs(world.x-6.)<25. && world.z<2.8 && world.z>-17.4){
  float rnd=fract(COLOR.g*111.32+COLOR.b*42.61);
  float unit=floor((world.y-.35)/3.3);
  float lit=step(.594,fract(sin(floor((world.x+3.46)/3.51)*4.37+unit*7.9+floor(world.z/3.55)*5.97)*954.61));
  vec3 room=office(UV,n,dir,lit,rnd);
  vec3 mirror=umwelt*(.823+.164*rnd);
  if(spiegelung>.0 && abs(world.z-frontmitte.z)<.027 && n.z>.998){
   vec2 bow=(UV-.5)*(1.-smoothstep(.07,.55,length(UV-.5)));
   vec2 ripple=bow*vec2(-.008,.013)+(rnd-.5)*vec2(.0016,.0048);
   vec3 city=einfahrt(world,ripple,CAMERA_POSITION_WORLD,mix(42.,163.,smoothstep(.19,.46,dir.y)));
   mirror=mix(mirror,city,spiegelung);
  }
  vec3 tint=mix(vec3(.478,.627,.685),vec3(.753,.841,.892),fr);
  tint=mix(tint,vec3(.712,.779,.884),spaet*.724);
  float seal=smoothstep(.001,.013,fensterrand(UV));
  float facing=clamp(abs(dot(n,dir)),.0,1.);
  vec3 film=vec3(.021,.084,.144)*(.82+.21*rnd)*(1.-.694*spaet);
  vec3 polished=mirror*tint*(.796+.194*fr+.064*rnd);
  vec3 interior=room*(.318+.466*spaet)*facing;
  scheibe=(polished+film+interior)*(.41+.59*seal);
  hintergrund=vec3(.0);
 }
 ALBEDO=scheibe*.49;
 EMISSION=scheibe*.667+hintergrund*.751;
 ROUGHNESS=.211;
 SPECULAR=.267;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
