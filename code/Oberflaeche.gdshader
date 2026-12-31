shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D farbe : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 pegel = vec3(1.);
uniform float staerke = 0.7;
uniform float rauheit = .9;
uniform float masse = 0.;
uniform float korn = 0.;
uniform sampler2D licht : repeat_disable, filter_linear_mipmap;
uniform sampler2D auslagen : repeat_disable, filter_linear_mipmap;
uniform float strasse=0.;
uniform float spaet=0.;
uniform bool lokal=false;
uniform float regen=0.;
uniform float spiegel=0.;
uniform float nass=0.;
uniform sampler2D nassbild: source_color, repeat_disable, filter_linear;
#include "res://code/Spiegelort.gdshaderinc"
varying vec3 world;
varying float auf;


void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 spiegelpunkt=spiegele(vec3(world.x,-.018,world.z));
 auf=clamp((MODEL_NORMAL_MATRIX*NORMAL).y,0.,1.);
}
#include "res://code/Wasserfilm.gdshaderinc"
#include "res://code/Laternen.gdshaderinc"
void fragment(){
 vec3 grund=texture(farbe,UV).rgb;
 vec3 kan=texture(arm,UV).rgb;
 vec3 rgb=grund*pegel*COLOR.rgb;
 if(korn>.001){
  vec3 fleck=texture(farbe,world.xz*.052+world.yy*.13).rgb;
  float variation=dot((fleck)*pegel,vec3(.31,.53,.16));
  rgb*=clamp(1.+korn*(variation-masse),.7,1.34);
 }
 float r=0.;
 vec3 surface=texture(relief,UV).rgb;
 float wet=0.;
 vec4 detail=vec4(.5,.0,.5,.5);
 if (!lokal) {
  vec4 plan=texture(licht,(world.xz+vec2(256.,231.))/512.);
  float ground=1.-smoothstep(.2,2.4,world.y);
  float occlusion=1.-(1.-plan.r)*ground;
  float indirect=1.-plan.a*.36*(1.-spaet)*ground*auf;
  rgb*=occlusion*indirect;
  if(auf>.57 && nass>.05 && world.y<.35) {
   detail=texture(patina,world.xz/16.);
   vec4 large=texture(patina,world.zx*vec2(-.02457,.02457)+.26);
   float path=mix(.37,1.,strasse);
   rgb*=clamp(1.+((detail.r-.5)*.214+(large.r-.5)*.258)*path,.836,1.21);
   rgb*=1.-detail.g*.599*strasse;
   rgb+=vec3(.042,.032,.016)*max(detail.b-.47,0.)*path;
   rgb*=1.+(detail.a-.5)*.166;
   surface.rg+=(detail.aa-.5)*.061;
   kan.g=clamp(kan.g+(large.b-.5)*.258, .19,1.);
  }
  float light=plan.g*ground*spaet;
  bool road_light=auf>.57 && world.y<.35 && nass>.05;
  EMISSION=light*vec3(1.,.693,.318)*(.045+rgb*.478)*(road_light?.167:1.);
  r=plan.b*strasse*auf;
  rgb*=1.-r*(.155+.083*detail.r);
  if(strasse>.5){
   float grime=smoothstep(.57,.84,detail.b)*(1.-r);
   rgb=mix(rgb,rgb*vec3(.842,.827,.791),grime);
   // Feinkörniger Splitt mit sanfter Aufhellung an alten Rollspuren.
   rgb*=vec3(1.012,1.,.992)*(.992+.079*(detail.a-.5));
   surface.rg=mix(surface.rg,vec2(.5),.136+.069*r);
  }
  if (regen>.01 && auf>.6 && nass>.05 && world.y<.34) {
   EMISSION+=wasserfilm(world-CAMERA_POSITION_WORLD,detail,r,light,occlusion,rgb,surface,wet);
  }
  if(road_light && spaet>.001)EMISSION+=strassenlampe(world,CAMERA_POSITION_WORLD-world,rgb,surface.rg,detail,wet,occlusion)*spaet;
  if(spaet>.001 && ground>.001) {
   vec2 display=texture(auslagen,(world.xz+vec2(256.,231.))/512.).rg;
   display*=display;
   vec3 illumination=display.r*vec3(1.,.616,.322)+display.g*vec3(.764,.966,1.);
   EMISSION+=illumination*(.038+rgb*.754)*(.57+.43*auf)*(1.+wet*.186)*ground*spaet;
  }
 }
 ALBEDO=min(rgb,vec3(.985))*mix(.65,1.,kan.r);
 NORMAL_MAP=surface;
 NORMAL_MAP_DEPTH=staerke;
 ROUGHNESS=clamp(kan.g*rauheit-r*.106-wet*.43,.161,.99);
 SPECULAR=.29;
 AO=kan.r;
}
