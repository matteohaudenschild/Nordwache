shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform float spaet=0.;
uniform float modern=0.;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
// Ein zweiter Blickstrahl in ein flaches Zimmer liefert Parallaxe für
// Schaufenster, Vorhänge und die zurückgesetzte Decke.
float rect_mask(vec2 p,vec2 size,float edge){
 vec2 d=abs(p)-size;
 return 1.-smoothstep(-edge,edge,max(d.x,d.y));
}
void fragment(){
 vec3 to_camera=world-CAMERA_POSITION_WORLD;
 vec3 dir=normalize(to_camera);
 vec3 n=normalize(wn);
 vec3 ref=reflect(dir,n);
 float fr=pow(1.-clamp(abs(dot(dir,n)),0.,1.),2.);
 vec2 p=vec2(atan(ref.x,ref.z)/TAU+.79,acos(clamp(ref.y,-1.,1.))/PI+.026);
 float rnd=fract(COLOR.g*42.788+COLOR.b*7.813);
 p+=vec2(.0023*(UV.x-.5),.004*(UV.y-.5))+.003*(rnd-.5);
 vec3 hdr;
 if(spaet<.5)hdr=textureLod(stadt,p,.967).rgb*vec3(.409,.542,.742);
 else hdr=textureLod(abend,p,.877).rgb*vec3(.268,.247,.322);
 vec3 spiegel=sqrt(1.-exp(-min(hdr,vec3(48.))));
 float f=smoothstep(.011,.033,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
 float g=(1.-smoothstep(.006,.016,min(abs(UV.x-.5),abs(UV.y-.281))))*(1.-modern);
 float frame=max(1.-f,g);
 float zeit=step(.667,rnd);
 float stoff=step(UV.y,fract(COLOR.b*5.28)*.813);
 float gardine=.78+.22*smoothstep(.74,.97,fract(UV.y*26.));
 vec3 licht=vec3(.96,.647,.342)*zeit*spaet*mix(1.,.51,stoff)*gardine;
 vec3 glas=COLOR.rgb*(.435-.273*spaet)+spiegel*(.638+fr*.36);
 float detail=1.-smoothstep(20.,58.,length(to_camera));
 if (detail>.001){
  vec2 slope=vec2(dot(dir,cross(vec3(0.,1.,0.),n)),-dir.y)/max(.18,abs(dot(dir,n)));
  vec2 uv=UV+slope*.234;
  float hinten=rect_mask(uv-.5,vec2(.5,.485),.01);
  float decke=(1.-hinten)*(1.-step(.0,uv.y));
  float boden=(1.-hinten)*step(1.,uv.y);
  float store=1.-smoothstep(2.94,3.54,world.y);
  vec2 sc=UV+slope*.183;
  float jalousie=(1.-smoothstep(.106,.13,abs(fract(sc.x*5.)-.46)))*step(.15,rnd);
  vec3 wand=mix(vec3(.13,.221,.245),vec3(.304,.227,.162),rnd);
  wand*=.524+.274*hinten+.379*decke-.287*boden;
  vec3 drape=mix(vec3(.379,.379,.362),vec3(.711,.658,.56),rnd);
  float curtain=(1.-smoothstep(.104,.153,min(sc.x,1.-sc.x)))*(1.-store)*step(.343,rnd);
  vec3 zimmer=mix(wand,drape*(.83+.17*sin(sc.x*75.)),curtain);
  float shelf=store*rect_mask(sc-vec2(.527,.713),vec2(.386,.19),.004);
  float product=rect_mask(fract(sc*vec2(9.,8.))-.5,vec2(.351,.359),.013);
  zimmer=mix(zimmer,vec3(.082,.091,.092)+mix(vec3(.177,.439,.392),vec3(.731,.572,.42),fract(floor(sc.x*9.)*.682+floor(sc.y*8.)*.224+rnd))*product,shelf);
  float line=rect_mask(uv-vec2(.5,.113),vec2(.339,.017),.009);
  zimmer+=vec3(.963,.878,.763)*line*(.472+store*.326+zeit*.44);
  zimmer=mix(zimmer,vec3(.416,.422,.437)*(.821+.179*jalousie),stoff*.8*gardine*(1.-store));
  glas=mix(glas,zimmer*(.764-spaet*.543)+spiegel*(.527+fr*.481),detail);
  licht*=.66+hinten*.19+.38*line+.15*curtain;
 }
 vec3 trim=mix(vec3(.774,.758,.708),vec3(.31,.38,.406),modern);
 ALBEDO=mix(glas*.33,trim,frame);
 EMISSION=(glas*.721+licht)*(1.-frame);
 ROUGHNESS=.318;
 SPECULAR=.319;
 ALBEDO=nordfarbe(ALBEDO);
 EMISSION=nordfarbe(EMISSION);
}
