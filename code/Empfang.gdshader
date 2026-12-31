shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform float spaet=0.;
uniform sampler2D leuchten : repeat_disable, filter_linear_mipmap;
uniform sampler2D aufdruck : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D marmor : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D marmor_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D marmor_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray farbe : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray profil : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray glanz : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 normal_world;
void vertex(){
 pos=VERTEX;
 normal_world=NORMAL;
}
// Das Glanzbild der Decke folgt dem Einfallswinkel auf den Steinplatten.
// Entfernung und Oberflächenrauheit verbreitern die kleinen Lichtquellen.
vec3 highlight(vec3 origin,vec3 ray,float roughness){
 vec3 gleam=vec3(.0);
 if(ray.y>.033 && origin.y<3.343){
  float t=(3.47-origin.y)/ray.y;
  vec3 p=origin+ray*t;
  vec2 index=vec2((p.x-3.016)/2.016,(-p.z-1.286)/2.963);
  vec2 gap=(index-clamp(round(index),vec2(.0),vec2(5.,1.)))*vec2(2.016,2.963);
  float r=.115+min(.967,t*roughness*roughness*.44);
  gleam+=vec3(.87,.75,.49)*exp(-dot(gap,gap)/(r*r))*.089/(.09+r*r);
 }
 if(ray.z>.081){
  vec3 p=origin-ray*(origin.z/ray.z);
  float edge=min(min(p.x-2.85,13.93-p.x),min(p.y-.05,3.49-p.y));
  float window=smoothstep(-.53,.39,edge);
  gleam+=vec3(.211,.292,.386)*window*(1.-spaet*.872);
 }
 return gleam;
}
void fragment(){
 int kind=int(floor(COLOR.a*255.+.5));
 vec3 n=normalize(normal_world);
 vec3 view_dir=normalize(pos-CAMERA_POSITION_WORLD);
 vec3 c=COLOR.rgb;
 vec3 bump=vec3(.5,.5,1.);
 float depth=.0;
 float rough=.687;
 float metal=.0;
 float glass=.0;
 if(kind==2 || kind==6){
  rough=kind==6?.279:.358;
  metal=kind==6?.912:.899;
  glass=.547;
 }else if(kind==3){
  vec3 t=texture(farbe,vec3(UV,1.)).rgb;
  vec3 grain=t*vec3(1.05,1.31,1.97)+t.rrr*vec3(.96,.915,.885);
  c*=grain;
  bump=texture(profil,vec3(UV,1.)).rgb;
  depth=.48;
  rough=.249+.468*texture(glanz,vec3(UV,1.)).g;
  glass=.225;
 }else if(kind==4){
  vec3 rock=texture(marmor,UV).rgb;
  vec3 props=texture(marmor_arm,UV).rgb;
  bump=texture(marmor_normal,UV).rgb;
  c*=rock*vec3(1.281,1.398,1.657)*(.847+.153*props.r);
  depth=.852;
  rough=.195+.285*props.g;
  glass=.312;
 }else if(kind==11 || kind==13){
  // Zusammenhängende Platte mit passender Maserung an der Stirnkante.
  vec2 chart=kind==13?vec2(pos.x-.438*pos.y,pos.z+.917*pos.y)*.442:UV*.74;
  vec3 uvw=vec3(chart,kind==11?3.:2.);
  vec3 rock=texture(farbe,uvw).rgb;
  float shine=texture(glanz,uvw).r;
  bump=texture(profil,uvw).rgb;
  if(kind==11){
   c*=vec3(.69,.728,.709);
   c+=vec3(.784,.861,.733)*rock*(.682+.218*smoothstep(.15,.55,rock.r));
   depth=.327;
   rough=.214+.499*shine;
   glass=.224;
  }else{
   c*=rock*vec3(.995,1.015,1.026);
   depth=.487;
   rough=.2+.478*shine;
   glass=.529;
  }
 }else if(kind==1){
  vec3 plaster=texture(farbe,vec3(UV,4.)).rgb;
  c*=mix(1.,plaster.r*1.41,.379);
  rough=.895;
 }else if(kind==5){
  c*=texture(farbe,vec3(UV,0.)).rgb*vec3(1.356,1.482,1.571);
  rough=.517+.268*texture(glanz,vec3(UV,0.)).g;
  bump=texture(profil,vec3(UV,0.)).rgb;
  depth=.91;
 }else if(kind==7){
  float side=abs(UV.x-.5);
  float aa=1.-smoothstep(.001,.043,fwidth(UV.y));
  float rib=1.-smoothstep(.001,.022,side);
  float veins=.5+.5*cos((UV.y+side*.22)*115.);
  float grain=texture(farbe,vec3(UV.yx,4.)).r;
  c*=.858+.266*grain+.091*veins*aa;
  c+=vec3(.043,.061,.018)*rib;
  rough=.437;
  glass=.217;
 }else if(kind==9||kind==10){
  c*=texture(aufdruck,UV).rgb;
  rough=.467;
 }else if(kind==12){
  float width=fwidth(UV.x);
  float f=.5+.5*cos(UV.x*93.);
  c*=1.-f*(.384*(1.-smoothstep(.012,.077,width)));
  rough=.885;
 }
 vec4 baked;
 if(UV2.x<.0){
  float a=-UV2.x-1.;
  float day=max(.0,dot(n,normalize(vec3(.0,.5,1.))));
  baked=vec4(a,UV2.y,.315*day*a,.513+.487*a);
 }else{
  baked=texture(leuchten,UV2);
 }
 vec3 dir=reflect(view_dir,normalize(n+vec3(bump.r-.5,.0,bump.g-.5)*depth*.078));
 float f=pow(1.-clamp(-dot(view_dir,n),.0,1.),3.);
 float ao=clamp(baked.r*.75+baked.a*.25,.042,1.);
 float energy=baked.g*baked.g*5.777;
 float bounce=.311+.299*ao;
 float fill=baked.b*(1.-.919*spaet);
 float fd=clamp(.17+ao*1.02,.04,1.);
 vec3 key=vec3(1.,.839,.65)*(bounce+min(1.484,energy)*.718);
 vec3 diffuse=key*fd+fill*vec3(.37,.431,.556);
 vec3 starlight=vec3(.0);
 if(glass>.001){
  starlight=highlight(pos,dir,rough)*(.261+f*.899)*glass*ao;
 }
 if(kind==6){
  vec3 l=normalize(vec3(1.4*round((pos.x-7.)/1.4)-(pos.x-7.),3.526-pos.y,-5.071-pos.z));
  float glint=pow(max(.0,dot(dir,l)),14.);
  float beam=1.-smoothstep(.035,.47,abs(dir.y-.244));
  float edge=smoothstep(.051,.28,abs(dir.y+.11));
  diffuse=diffuse*.597+vec3(.414,.39,.31)*(.631+.566*beam+.242*n.y);
  starlight+=vec3(.74,.52,.24)*(.584*glint+.079*f+.152*edge);
 }
 vec3 toned=min(c,vec3(1.));
 vec3 albedo=nordfarbe(toned);
 vec3 emissive=nordfarbe(toned*diffuse)+starlight;
 if(kind==8)emissive=nordfarbe(c*1.491);
 if(kind==10)emissive=nordfarbe(c*1.23);
 ALBEDO=albedo*(.349+.34*metal)*(.471+.529*ao);
 EMISSION=emissive;
 AO=ao;
 ROUGHNESS=rough;
 METALLIC=metal;
 SPECULAR=.189+.102*glass;
 NORMAL_MAP=bump;
 NORMAL_MAP_DEPTH=depth;
}
