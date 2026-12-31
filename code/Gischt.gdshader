shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D tropfen:repeat_enable,filter_linear_mipmap;
uniform sampler2D tiefe:hint_depth_texture,filter_nearest,repeat_disable;
uniform float zeit;
uniform float spaet;
varying flat vec4 luft;
varying flat float ton;

void vertex(){
 vec3 start=MODEL_MATRIX[3].xyz;
 vec3 side=MODEL_MATRIX[0].xyz;
 vec3 forward=MODEL_MATRIX[2].xyz;
 // Radspray.TIMESCALE, unabhängig von der Genauigkeit von INSTANCE_CUSTOM.
 float t=zeit-MODEL_MATRIX[1].x*65536.;
 float depth=INSTANCE_CUSTOM.y;
 float seed=INSTANCE_CUSTOM.z;
 float speed=INSTANCE_CUSTOM.w;
 bool mist=UV2.x<1.5;
 vec3 rand=fract(vec3(11.71,2.447,6.195)*seed+vec3(3.21,6.03,4.41)*UV2.y);
 // Impuls und Ablösepunkt pro Tropfen. Auch zwei benachbarte
 // Profilblöcke lösen keine gleichförmigen Tropfenreihen aus.
 vec3 roll=fract(rand.zxy*vec3(3.564,7.681,2.351)+rand.yzx*vec3(2.435,1.671,8.118));
 float launch=(.825+2.057*depth)*(.472+.692*rand.x);
 float gravity=9.81;
 float lift=t*(launch-.5*gravity*t);
 if(mist){
  launch=(.618+1.219*depth)*(.741+.441*rand.x);
  lift=t*(launch-2.85*t);
 }
 float fade=(mist?smoothstep(-.109,.093,lift):smoothstep(-.013,.028,lift))*(1.-smoothstep(.428,.594,t));
 float travel=.326+.884*depth;
 vec3 ground=side*(.124+travel*rand.z*2.293)+forward*(.219+1.571*speed)*(1.693*rand.y-.863);
 vec3 origin=start+side*(roll.x-.5)*.084+forward*(roll.y-.5)*.103+ground*t/(1.+t*1.29);
 origin.y+=lift;
 vec3 p=(VIEW_MATRIX*vec4(origin,1.)).xyz;
 float distance_m=length(p);
 fade*=1.-smoothstep(15.,23.,distance_m);
 if(t<.0 || t>.594 || fade<=.001){
  VERTEX=vec3(.0,.0,1.);
 }else{
  if(mist){
   float radius=(.041+.071*depth+t*(.463+.889*depth))*(.857+.291*rand.y);
   p.xy+=VERTEX.xy*radius*vec2(1.63,.88);
   fade*=(.076+.139*depth)*(.613+.387*rand.x);
  }else{
   vec3 speed_cam=mat3(VIEW_MATRIX)*(ground/((1.+t*1.29)*(1.+t*1.29))+vec3(0.,launch-gravity*t,.0));
   vec2 axis=speed_cam.xy-speed_cam.z*p.xy/min(-.1,p.z);
   vec2 trail=axis/max(.0001,length(axis));
   float r=(.00128+.0017*depth)*(.511+.746*roll.z);
   float projected=max(.00111*distance_m,r);
   float length_m=r+length(axis)*.00345;
   p.xy+=vec2(trail.y,-trail.x)*VERTEX.x*projected+trail*VERTEX.y*max(projected,length_m);
   fade*=(.411+.589*rand.y)*(.376+.469*depth)*r/projected;
  }
  VERTEX=p;
 }
 luft=vec4(fade,seed,rand.x,float(mist));
 ton=rand.y;
}

void fragment(){
 vec2 uv=UV*2.-1.;
 float d=dot(uv,uv);
 if(d>=1.)discard;
 float broad=1.-d;
 float glow=mix(.59,1.,ton);
 float alpha=luft.x*broad;
 if(luft.w>.5){
  vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
  mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
  float raw=textureLod(tiefe,SCREEN_UV,0.).x;
  float floor_distance=1./max(.0001,dot(vec2(raw,1.),mat));
  float soft=smoothstep(.0,.141,floor_distance+VERTEX.z);
  float veil=texture(tropfen,UV*.322+luft.yz,1.42).b;
  alpha*=broad*soft*(.611+veil*1.056);
 }else{
  alpha*=.284+.716*broad;
 }
 vec3 haze=mix(vec3(.654,.692,.722),vec3(.521,.491,.462),spaet);
 vec3 drop=mix(vec3(.814,.871,.903),vec3(.685,.672,.648),spaet);
 ALBEDO=nordfarbe(mix(drop,haze,luft.w)*glow);
 ALPHA=clamp(alpha,.0,.898);
}
