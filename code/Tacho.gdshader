shader_type spatial;
render_mode unshaded;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D bild:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float tempo=0.;
uniform float anzeige=0.;
uniform float stufe=1.;
uniform float spaet=0.;
uniform bool bord=false;
uniform bool licht=false;
uniform bool navigation=false;
uniform bool dienst=true;
uniform sampler2D karte:source_color,repeat_disable,filter_linear;
uniform bool zurueck=false;
uniform sampler2D rueckbild:source_color,repeat_disable,filter_linear;
uniform vec3 abstand=vec3(5.);
uniform float lenkung=0.;
uniform vec3 abmessungen=vec3(.886,2.54,.785);
vec3 sensor(float distance_m){
 float used=1.-smoothstep(.6,3.55,distance_m);
 vec3 col=mix(vec3(.26,.87,.61),vec3(1.,.809,.098),smoothstep(.38,.65,used));
 col=mix(col,vec3(1.,.201,.155),smoothstep(.705,.934,used));
 return col*(.29+used*.71);
}
vec3 reverse_camera(vec2 uv){
 // Festes Weitwinkelobjektiv, 83 Grad vertikal bei 7:4 und 1,24 m Höhe.
 // Der Ausschnitt der Rückfahrkamera blickt tiefer als der der Spiegel.
 vec2 tex=vec2(.5+(.5-uv.x)*.696,.265+uv.y*.735);
 vec3 picture=texture(rueckbild,tex).rgb;
 vec2 ray=(1.-2.*tex)*vec2(1.54827,.884725);
 float f=1.24/max(.08,.366273-.930508*ray.y);
 float x=f*ray.x;
 float z=f*(.930508+.366273*ray.y);
 // Kreisbahn der beiden hinteren Karosserieecken. Die implizite Form
 // funktioniert auch bei geradem Lenkrad ohne Division durch die Krümmung.
 float k=tan(lenkung)/abmessungen.y;
 float w=abmessungen.x+.075;
 float a=abmessungen.z;
 float path=x-.5*k*(x*x+z*(z+2.*a)-w*w);
 float edge=abs(abs(path)-w);
 float gx=clamp(fwidth(path),.011,.126);
 float side=1.-smoothstep(.007+gx*.44,.027+gx*1.12,edge);
 float ticks=min(abs(z-.871),min(abs(z-1.773),abs(z-3.18)));
 float gy=clamp(fwidth(z),.016,.27);
 float tick=1.-smoothstep(.012+gy*.36,.024+gy,ticks);
 float line=max(side*step(z,3.221),tick*step(abs(path),w));
 vec3 tint=z<.923?vec3(1.,.291,.167):z<1.853?vec3(.994,.785,.177):vec3(.192,.885,.592);
 picture=mix(picture,tint,line*.865);
 if(uv.y<.095){
  vec3 zone=uv.x<.333?sensor(abstand.x):(uv.x<.667?sensor(abstand.y):sensor(abstand.z));
  picture=mix(vec3(.036,.054,.075),zone,step(.12,fract(uv.x*3.))*step(.115,fract(1.-uv.x*3.))*step(.034,uv.y));
 }
 return picture;
}
float digit(vec2 p,int d){
 int bits=63;
 if(d==1)bits=6;
 if(d==2)bits=91;
 if(d==3)bits=79;
 if(d==4)bits=102;
 if(d==5)bits=109;
 if(d==6)bits=125;
 if(d==7)bits=7;
 if(d==8)bits=127;
 if(d==9)bits=111;
 if(d==10)bits=80;
 if(d==11)bits=115;
 if(d==12)bits=94;
 float x=abs(p.x),y=abs(p.y);
 float h=max(x-.225,min(abs(p.y),abs(y-.495))-.063);
 float v=max(abs(x-.255)-.061,abs(y-.25)-.215);
 int ih=p.y<-.265?1:(p.y>.265?8:64);
 int iv=p.x>0.?(p.y<0.?2:4):(p.y<0.?32:16);
 float a=min((ih&bits)>0?h:1.,(iv&bits)>0?v:1.);
 float aa=.044+min(.12,.37*fwidth(p.y));
 return 1.-smoothstep(.0,aa,a);
}
void fragment(){
 vec3 pix=texture(bild,UV).rgb;
 if(bord && zurueck)pix=reverse_camera(UV);
 else if(bord && navigation)pix=texture(karte,UV).rgb;
 if(!bord && !dienst && abs(UV.x-.5)<.097 && (UV.y<.151||UV.y>.758))pix=vec3(.039,.067,.088);
 if(!bord && abs(UV.x-.5)<.104){
  vec2 p=(UV-vec2(.5,.457))*vec2(11.45,4.294);
  int d=int(tempo+.5);
  float mask;
  if(d<10)mask=digit(p,d);
  else if(d<100)mask=max(digit(p+vec2(.403,0.),d/10),digit(p-vec2(.403,0.),d%10));
  else mask=max(max(digit(p+vec2(.73,0.),d/100),digit(p,d/10%10)),digit(p-vec2(.73,0.),d%10));
  vec2 lower=(p-vec2(.0,-.85))*2.34;
  float gear=stufe<1.?digit(lower,stufe<0.?10:11):max(digit(lower+vec2(.434,0.),12),digit(lower-vec2(.434,0.),int(stufe)));
  pix+=vec3(.922,1.,1.)*mask+gear*vec3(.178,.823,.768);
  if(licht)pix+=vec3(.263,.902,.551)*(1.-smoothstep(.062,.15,length(p-vec2(-.81,.92))));
 }
 if(!bord && anzeige!=0. && ((UV.x-.5)*anzeige>0. || anzeige==2.)){
  vec2 q=vec2(abs(UV.x-.5)-.08,UV.y-.21)*vec2(38.,13.);
  float chevron=max(abs(q.y)+q.x*.9-.63,-q.x-.06);
  float tail=max(abs(q.y)-.186,abs(q.x+.335)-.345);
  float led=1.-smoothstep(.0,.11,min(chevron,tail));
  pix=mix(pix,vec3(.29,1.,.57),led);
 }
 vec3 e=normalize(VIEW);
 float reflection=smoothstep(.21,.64,reflect(-e,NORMAL).x);
 ALBEDO=mix(pix*(bord?.893:1.074),pix*.86,spaet)+nordfarbe(vec3(.038,.062,.093))*(.16+.39*reflection);
}
