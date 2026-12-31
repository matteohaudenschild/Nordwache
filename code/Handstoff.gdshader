shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D leder:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D garn:hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D gewebe:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D plan:repeat_disable,filter_linear_mipmap;
uniform float spaet=0.0;
uniform float regen=0.0;
uniform vec3 sonnenseite;
uniform bool aermel=false;
#include "res://code/Lenkgriff.gdshaderinc"
instance uniform vec4 umgriff=vec4(0.);
instance uniform vec4 griff_x=vec4(0.);
instance uniform vec4 griff_y=vec4(0.);
varying float kontakt;
varying vec3 world;
varying vec3 norm;
varying vec3 tang;
varying vec3 binorm;
varying vec3 eye;
void vertex(){
 vec3 p=VERTEX,n=NORMAL,t=TANGENT;
 kontakt=1.;
 if(!aermel)kontakt=anlegen(p,n,t,UV2.y,umgriff,griff_x,griff_y);
 norm=normalize(MODEL_NORMAL_MATRIX*n);
 tang=normalize(mat3(MODEL_MATRIX)*t);
 binorm=cross(norm,tang)*sign(dot(norm,cross(tang,mat3(MODEL_MATRIX)*BINORMAL)));
 world=(MODEL_MATRIX*vec4(p,1.)).xyz;
 eye=CAMERA_POSITION_WORLD-world;
 VERTEX=p;
}
void fragment(){
 float layer=floor(UV2.x+.5);
 bool cloth=layer==2. || layer==3. || layer==5.;
 vec2 st=UV;
 if(aermel && (layer==5. || layer==2.))st.y*=.091;
 vec2 relief=cloth?texture(garn,st*vec2(.748,.914)).rg:texture(leder,st*.83).rg;
 relief=relief*2.-1.;
 vec3 tint=COLOR.rgb;
 float variation=.96+.148*relief.x+.174*relief.y;
 if(cloth){
  vec3 fiber=texture(gewebe,st*vec2(.748,.914)).rgb;
  float detail=dot(fiber,vec3(.27,.56,.17));
  variation*=clamp(.758+.69*detail,.72,1.27);
 }
 if(aermel){
  float seam=abs(fract(UV.x+.182)-.5);
  float thread=1.-smoothstep(.0012,.0048,seam);
  float stitching=step(.24,fract(UV.y*(layer==5.||layer==2.?4.:81.)))*thread;
  tint+=vec3(.097,.107,.116)*stitching;
  tint*=1.-.172*(1.-smoothstep(.004,.016,seam));
 }else if(layer==6.){
  float line=smoothstep(.15,.23,fract(UV.y*26.));
  tint=mix(tint,vec3(.417,.452,.459),line*.683);
 }else if(layer==4.){
  float grip=.5+.5*cos(UV.x*31.416);
  tint*=.81+.268*grip;
 }
 vec3 n=normalize(norm+(tang*relief.r+binorm*relief.g)*(cloth?.29:.38));
 vec3 dir=normalize(eye);
 vec3 r=reflect(-dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),0.,1.),3.);
 float ao=COLOR.a*kontakt;
 vec4 light=textureLod(plan,(world.xz+vec2(256.,231.))/512.,.42);
 float sky=.339+.442*max(.0,n.y)+.191*length(n.xz);
 float window=smoothstep(.21,.76,r.y);
 float rim=smoothstep(.32,.998,r.y+.48*length(r.xz));
 vec3 ambient=mix(vec3(.984,1.026,1.08),vec3(.394,.48,.591),spaet);
 float fibre=cloth?.418:.653;
 float shadow=1.-light.a*.93;
 float day=shadow*(1.-regen*.91)*(1.-.625*spaet);
 float sun=max(.0,dot(n,sonnenseite));
 float spec=pow(max(.0,dot(r,sonnenseite)),cloth?8.:19.);
 vec3 base=variation*tint;
 vec3 diffuse=base*(sky+.211*window)*(1.-.146*light.a);
 vec3 card=vec3(.826,.876,.941)*fibre*(.032*rim+.032*window+fr*.091);
 vec3 key=vec3(1.,.872,.745)*sun*day*(.385*base+spec*fibre*.157);
 vec3 lamp=vec3(1.,.708,.408)*light.g*spaet*(.23+.72*window)*(.056+.735*base);
 vec3 dash=vec3(.023,.096,.11)*spaet*clamp(.32-.64*n.y,.0,1.)*fibre;
 ALBEDO=nordfarbe(((diffuse+card)*ambient+key+dash+lamp)*ao);
}
