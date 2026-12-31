shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D stadt : repeat_enable, filter_linear_mipmap;
uniform sampler2D abend : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray raeume : repeat_disable, filter_linear_mipmap;
uniform float spaet=0.;
uniform float modern=0.;
varying vec3 world;
varying vec3 wn;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
// Lichtfarbe wie in Auslagen.hpp. Die zweite Auslage eines Ladens
// verwendet dieselben Leuchtmittel wie die erste.
const float kuehl[8]=float[8](.06,.22,.52,.953,.33,.495,.645,.084);
float band(vec2 edge){
 return min(edge.x,edge.y);
}
// Kameramitte des Blender-Renders ist 2,40 m vor der drei Meter
// breiten Öffnung. Statt das Bild zu verschieben wird der Schnittpunkt
// des Sehstrahls mit einer von fünf Zimmerflächen zurückprojiziert.
vec3 raum(vec2 p,vec2 slope,float layer,float lod,float detail){
 vec2 wall=(.5-sign(slope)*p)/max(abs(slope),vec2(.0001));
 float t=min(1.,band(wall));
 vec2 hit=p+t*slope;
 vec2 rear=.5+hit*(.8/(.8+t));
 vec3 back=textureLod(raeume,vec3(rear,layer),lod).rgb;
 if(detail>.001){
  float depth=.149;
  vec2 front=p+depth*slope+.5;
  float edge=smoothstep(.0,.038,band(.5-abs(front-.5)));
  float mask=smoothstep(depth-.005,depth+.005,t);
  vec4 show=textureLod(raeume,vec3(clamp(front,.001,.999),layer+24.),max(.0,lod+.41));
  float floor_edge=smoothstep(.458,.499,hit.y);
  float near_edge=1.-smoothstep(.0,.334,abs(t-depth));
  float shade=textureLod(raeume,vec3(clamp(hit.x+.5,.0,1.),.958,layer+24.),4.).a;
  back*=1.-.624*floor_edge*near_edge*shade*detail;
  back=mix(back,show.rgb,edge*mask*show.a*detail);
 }
 return back;
}
void fragment(){
 vec3 to_camera=world-CAMERA_POSITION_WORLD;
 vec3 dir=normalize(to_camera);
 vec3 n=normalize(wn);
 vec3 ref=reflect(dir,n);
 float facing=clamp(abs(dot(dir,n)),.0,1.);
 float fr=pow(1.-facing,3.);
 vec2 p=vec2(atan(ref.x,ref.z)/TAU+.79,.009+.975*acos(clamp(ref.y,-1.,1.))/PI);
 vec2 width=COLOR.rg*5.;
 float rnd=COLOR.b;
 float layer=floor(COLOR.a*255.+.5);
 float door=step(31.5,layer);
 layer-=door*32.;
 float shop=1.-step(15.5,layer);
 vec2 u=UV-.5;
 float m=length(to_camera);
 float detail=1.-smoothstep(27.,61.,m);
 p+=u*vec2(.0023,.0032)*(.6+rnd)+.0018*(rnd-.5);
 vec3 hdr;
 if(spaet<.5)hdr=textureLod(stadt,p,.942).rgb*vec3(.409,.542,.742);
 else hdr=textureLod(abend,p,.877).rgb*vec3(.268,.247,.322);
 vec3 spiegel=sqrt(1.-exp(-min(hdr,vec3(48.))));
 vec2 distance_to_frame=(.5-abs(u))*width;
 float edge=band(distance_to_frame);
 vec2 focus=fwidth(UV);
 float px=min(.068,band(focus*width)*.63);
 float frame=1.-smoothstep(.031-px,.048+px,edge);
 float strip=abs(u.x)*width.x;
 float beam=abs(UV.y-.281)*width.y;
 float crosspiece=1.-smoothstep(.013-px,.027+px,min(strip,beam));
 frame=max(frame,crosspiece*(1.-shop)*(1.-modern)*(1.-door));
 vec2 slope=vec2(dot(dir,cross(vec3(0.,1.,0.),n)),-dir.y)/max(.049,facing);
 vec2 scale=vec2(2.39,2.38)/max(vec2(1.015),width);
 float lod=clamp(log2(max(focus.x,focus.y)*492.)-.298,.0,7.);
 vec3 room=raum(u,slope*scale,layer,lod,detail);
 float lit=step(.578,fract(rnd*4.137+.392*layer));
 float on=mix(lit,.983,shop);
 vec3 lamp=mix(vec3(.995,.734,.487),vec3(.887,.944,.941),step(19.5,layer));
 vec3 shop_light=mix(vec3(1.,.836,.599),vec3(.856,.977,1.),kuehl[int(mod(layer,8.))]);
 lamp=mix(lamp,shop_light*(1.+rnd*.124),shop);
 vec3 glow=mix(vec3(.151,.178,.227),lamp*1.14,on);
 // Ein Teil der oberen Wohnräume hat leicht gewellte Gardinen. In
 // Büroräumen sitzen Lamellen zwischen innerer Scheibe und Decke.
 vec2 q=UV+slope*.036;
 float blind=step(.383,rnd)*(1.-smoothstep(.0,.018,q.y-(rnd-.37)*1.313));
 float aa=1.-smoothstep(.009,.039,focus.y);
 float slat=.877+.123*cos(q.y*201.)*aa;
 float ripple=.803+.197*sin(q.x*83.)*(1.-smoothstep(.002,.059,focus.x));
 float curtain=step(.433,rnd)*(1.-smoothstep(.059,.103,band(.5-abs(vec2(q.x-.5,.0)))));
 float privacy=mix(curtain*.799,blind*.762,step(19.5,layer))*(1.-shop)*(1.-door);
 vec3 fabric=mix(vec3(.743,.695,.582)*ripple,vec3(.564,.609,.624)*slat,step(19.5,layer));
 room=mix(room,fabric,privacy);
 vec3 inside=room*mix(vec3(.493+.156*shop),glow,spaet);
 float rim=.55+.45*smoothstep(.015,.097,edge);
 float angle=smoothstep(.01,.46,facing);
 vec3 glas=(inside*(.933-.226*fr)*angle+
            spiegel*(.347-.093*shop+.611*fr+.041*rnd)+
            vec3(.034,.078,.099)*(.64+.36*modern)*(1.-.81*spaet))*rim;
 vec3 trim=mix(vec3(.737,.713,.667),vec3(.284,.325,.364),max(modern,shop));
 float seal=1.-smoothstep(.027,.059+px,edge);
 trim*=1.-.679*seal*smoothstep(.009,.025,edge);
 ALBEDO=nordfarbe(mix(glas*.381,trim,frame));
 EMISSION=nordfarbe(glas*(.693+spaet*.211)*(1.-frame));
 ROUGHNESS=mix(.223,.494,frame);
 METALLIC=.133*frame;
 SPECULAR=.24;
}
