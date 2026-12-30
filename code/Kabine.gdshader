shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D koernung:hint_normal,filter_linear_mipmap,repeat_enable;
uniform vec4 farbton:source_color=vec4(.708,.82,.863,1.);
uniform bool metall=false;
uniform bool stoff=false;
uniform bool holz=false;
uniform sampler2D gewebe: source_color,filter_linear_mipmap,repeat_enable;
uniform float spaet=0.0;
uniform float regen=0.0;
uniform sampler2D plan: repeat_disable,filter_linear_mipmap;
uniform vec3 sonnenseite;
varying vec3 world;
varying vec3 towards;
varying vec3 local;
varying vec3 norm;
varying vec3 toeye;
void vertex(){
 local=VERTEX;
 norm=NORMAL;
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 toeye=(CAMERA_POSITION_WORLD-world)*MODEL_NORMAL_MATRIX;
 towards=sonnenseite*mat3(MODEL_MATRIX);
}
void fragment(){
 vec3 n=normalize(norm);
 vec3 dir=normalize(toeye);
 vec3 q=abs(n);
 vec2 p=q.y>q.x && q.y>q.z?local.xz:q.z>q.x?local.xy:local.zy;
 vec2 micro=texture(koernung,stoff?UV*vec2(1.,1.16):p*(metall?vec2(1.38,7.88):vec2(3.21))).rg*2.-1.;
 n=normalize(n+vec3(micro.g,micro.x,micro.g)*(.082+float(!metall)*.163));
 vec3 r=reflect(-dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),0.,1.),3.);
 float ao=(.946+.054*smoothstep(-.4,.8,local.y))*COLOR.a;
 vec4 light=textureLod(plan,(world.xz+vec2(256.,231.))/512.,.32);
 float incoming=max(0.,dot(n,towards));
 float dash=clamp(.27+.5*max(.0,n.y)+.23*abs(n.x),.0,1.);
 float daylight=(1.-light.a*.93)*(1.-regen*.91)*(1.-.625*spaet);
 float passing=light.g*spaet;
 float key=max(0.,dot(n,normalize(vec3(-.69,.67,-.29))));
 float window=max(smoothstep(.35,.68,r.y),.56*smoothstep(.21,.7,abs(r.x)));
 float rim=smoothstep(.84,.9,r.x)*.42+smoothstep(.76,.87,-r.x)*.47;
 vec3 skylight=mix(vec3(1.,1.014,1.052),vec3(.477,.562,.676),spaet);
 vec3 base=COLOR.rgb*(.47+.336*key+.203*max(.0,n.y)+.132*window+.079*micro.g);
 vec3 sheen=vec3(.64,.753,.839)*(.029*window+.031*rim+.085*fr);
 if(stoff){
  float fiber=dot(texture(gewebe,UV*vec2(1.,1.18)).rgb,vec3(.27,.56,.17));
  float hem=abs(fract(UV.x+.182)-.5);
  float thread=1.-smoothstep(.0012,.0048,hem);
  float stitching=step(.24,fract(UV.y*81.))*thread;
  base*=clamp(.65+.854*fiber+.124*micro.x+.051*micro.y,.659,1.31);
  base+=vec3(.082,.117,.134)*stitching;
  base*=1.-.219*(1.-smoothstep(.004,.016,hem));
  sheen*=.592;
 }
 if(holz){
  float fibre=local.y*496.+5.6*sin(local.x*7.31+.938*sin(local.y*81.))+2.6*cos(local.x*11.163);
  float rings=.91+.094*sin(fibre)+.058*sin(fibre*2.7+4.*micro.y)+micro.x*.1;
  base*=rings*vec3(1.08,.939,.849);
  sheen+=vec3(.37,.324,.27)*pow(max(.0,r.y),6.)*.29;
 }
 if(metall){
  float band=sin(9.86*r.y+r.x*2.7)*.5+.5;
  float reflection=.182+.174*band+window*.39+.323*fr+.135*rim+.085*micro.y;
  base=COLOR.rgb*(vec3(.857,.914,.98)*reflection+vec3(.92,.923,.87)*.12);
  sheen+=vec3(.126,.136,.153)*pow(band,6.)*window;
 }
 float glow=exp(-length(local-vec3(.021,.855,-.384))*7.7);
 vec3 cabin=mix(vec3(1.),farbton.rgb*vec3(1.371,1.221,1.178),.79);
 vec3 sun=vec3(1.,.865,.712)*daylight*incoming*ao;
 float spec=pow(max(.0,dot(r,towards)),metall?24.:10.)*(metall?.359:.076);
 base*=1.-.172*light.a;
 vec3 plastic=(base*cabin+sheen)*skylight*ao;
 vec3 gleam=vec3(1.,.717,.391)*passing*(.208+.792*window)*(.082+base*.754);
 ALBEDO=plastic+sun*(base*.364*dash+spec)+gleam+vec3(.021,.071,.083)*glow*(.32+spaet);

 ALBEDO=nordfarbe(ALBEDO);
}
