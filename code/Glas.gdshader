shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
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
 ALBEDO=scheibe*.49;
 EMISSION=scheibe*.667+hintergrund*.751;
 ROUGHNESS=.211;
 SPECULAR=.267;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
