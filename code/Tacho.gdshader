shader_type spatial;
render_mode unshaded;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D bild:source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform float tempo=0.;
uniform float anzeige=0.;
uniform float stufe=1.;
uniform float spaet=0.;
uniform bool bord=false;
uniform bool ruhezustand=false;
uniform bool licht=false;
uniform bool asr=false;
uniform bool reifen=false;
uniform bool navigation=false;
uniform int modell=0;
uniform sampler2D gaenge:repeat_disable,filter_linear_mipmap;
uniform vec2 messwerte=vec2(0.);
uniform bool vorne=false;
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
 // Belichtungsautomatik mit sanfter Schulter für Gegenlicht.
 vec3 gain=vec3(1.11)+vec3(1.58,1.67,1.71)*spaet;
 picture=picture*gain/(1.+picture*(gain-1.));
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
 // Ein Feld ist 128 × 240 Texel groß. Ableitungen vor dem Begrenzen
 // bilden, damit die Ziffernkanten bei kleinen Instrumenten ruhig bleiben.
 vec2 q=p*vec2(151.,155.);
 vec2 dUV=q/vec2(1280.,384.);
 vec2 at=(vec2((float(d)+.5)*128.,210.)+clamp(q,vec2(-62.,-101.),vec2(62.,101.)))/vec2(1280.,384.);
 float ink=textureGrad(gaenge,at,dFdx(dUV),dFdy(dUV)).r;
 return ink*step(abs(q.x),62.)*step(abs(q.y),101.);
}
// Abblendlicht mit schrägen Strichen neben der Leuchtfläche.
float abblend(vec2 p){
 float aa=clamp(.65*fwidth(p.x),.02,.224);
 float glass=max(length((p-vec2(.093,0.))*vec2(1.,1.12))-.789,.046-p.x);
 float border=abs(glass)-.087;
 float band=p.y+p.x*.44+.23;
 float ray=max(abs(p.x+.515)-.34,min(abs(band),abs(abs(band)-.423))-.083);
 return 1.-smoothstep(-aa,aa,min(ray,border));
}
// Gelbe Kontrollleuchte nur bei tatsächlichem Eingriff der Regelung.
float traktion(vec2 p){
 float aa=clamp(.65*fwidth(p.x),.021,.214);
 p.x=abs(p.x);
 float shell=max(p.x-.771,abs(p.y+.198)-.216);
 float glass=max(p.x-.573-(p.y+.449)*.541,abs(p.y+.53)-.186);
 float hole=max(p.x-.417-(p.y+.505)*.541,abs(p.y+.541)-.089);
 float body=min(shell,max(glass,-hole));
 float tyre=max(abs(p.x-.544)-.138,abs(p.y-.034)-.149);
 body=min(body,tyre);
 float wave=p.y-.298;
 float trace=abs(p.x-.514-.128*sin(wave*10.63))-.079;
 float trail=max(trace,abs(p.y-.554)-.264);
 return 1.-smoothstep(-aa,aa,min(trail,body));
}
float druck(vec2 p){
 float aa=clamp(.65*fwidth(p.x),.02,.224);
 p.x=abs(p.x);
 float shell=max(abs(p.x-.761+.47*p.y*p.y)-.102,abs(p.y)-.73);
 float sole=max(abs(p.y-.611)-.103,p.x-.608);
 float marks=max(abs(p.y-.792)-.095,max(p.x-.694,abs(fract(p.x*3.1+.5)-.5)-.259));
 float alert=min(max(p.x-.122,abs(p.y+.265)-.389),length(p-vec2(.0,.286))-.137);
 return 1.-smoothstep(-aa,aa,min(min(sole,marks),min(shell,alert)));
}
void fragment(){
 vec2 atlas=(clamp(UV,vec2(.007),vec2(.993))+vec2(float(modell%2),float(modell/2)))/vec2(2.,3.);
 vec3 pix=texture(bild,bord?UV:atlas).rgb;
 if(bord && zurueck)pix=reverse_camera(UV);
 else if(bord && navigation)pix=texture(karte,UV).rgb;
 // Der Wagen mit Digitalinstrumenten trägt zwei aufleuchtende Skalen.
 if(!bord && modell==3){
  bool right=UV.x>.5;
  vec2 dial=UV*vec2(1536.,576.)-vec2(right?1245.:291.,288.);
  float r=length(dial);
  float limit=clamp(right?messwerte.y/200.:messwerte.x/8000.,0.,1.);
  float a=atan(dial.x,-dial.y+.00001)+2.095;
  float ring=1.-smoothstep(8.,13.,abs(r-225.));
  float on=smoothstep(-.03,.0,a)*(1.-smoothstep(limit*4.19,limit*4.19+.04,a));
  vec3 color=right?vec3(.25,.76,1.):mix(vec3(.32,1.,.823),vec3(1.,.295,.156),smoothstep(2.6,3.8,a));
  pix+=ring*on*nordfarbe(color);
 }else if(!bord && !ruhezustand){
  bool right=UV.x>.5;
  vec2 dial=UV*vec2(1536.,576.)-vec2(right?1245.:291.,288.)-vec2(3.2,8.4);
  float a=-2.095+4.19*(right?messwerte.y/200.:messwerte.x/8000.);
  vec2 axis=vec2(sin(a),-cos(a));
  float u=dot(dial,axis);
  float w=15.-clamp(u*.038,0.,10.);
  float shadow=max(abs(dot(dial,vec2(axis.y,-axis.x)))-w,abs(u-85.)-148.);
  shadow=min(shadow,length(dial)-42.);
  pix*=.56+.44*smoothstep(-5.,11.,shadow);
 }
 if(!bord && abs(UV.x-.5)<.112){
  vec2 p=(UV-vec2(.5,.466))*vec2(11.45,4.58);
  int d=int(clamp(tempo+.5,0.,999.));
  float mask;
  if(d<10)mask=digit(p,d);
  else if(d<100){
   float advance=(d/10==1 && d%10==1)?.267:.361;
   mask=max(digit(p+vec2(advance,0.),d/10),digit(p-vec2(advance,0.),d%10));
  }else{
   float advance=d/10%10==1?.572:.687;
   mask=max(max(digit(p+vec2(advance,0.),d/100),digit(p,d/10%10)),digit(p-vec2(advance,0.),d%10));
  }
  vec2 tag=(UV-vec2(.5,.255))*vec2(12.,7.14)+.5;
  vec2 glyph=clamp(tag,.024,.976);
  glyph.x=(1.+clamp(stufe,-1.,6.)+glyph.x)*.125;
  glyph.y=(glyph.y*100.+(stufe==1.?-7.5:1.))/384.;
  vec2 size_uv=tag*vec2(.125,100./384.);
  float gear=textureGrad(gaenge,glyph,dFdx(size_uv),dFdy(size_uv)).r;
  gear*=step(abs(tag.x-.5),.5)*step(abs(tag.y-.5),.5);
  vec3 accent=modell==1?vec3(1.,.48,.325):(modell==4?vec3(1.,.742,.34):vec3(.26,.901,.896));
  pix+=vec3(.922,1.,1.)*mask+gear*nordfarbe(accent);
  if(modell>0 && abs(UV.y-.099)<.022 && abs(UV.x-.5)<.061){
   float segment=(UV.x-.441)*56.89;
   if(fract(segment)<.805 && segment>=0. && floor(segment)*875.<messwerte.x)
    pix+=nordfarbe(accent)*.857;
  }
  if(licht){
   vec2 q=(UV-vec2(.428,.656))*vec2(32.,12.);
   pix+=nordfarbe(vec3(.263,.969,.503))*abblend(q);
  }
 }
 if(!bord && asr){
  vec2 q=(UV-vec2(.572,.656))*vec2(32.,12.);
  float on=traktion(q);
  pix=mix(pix,nordfarbe(vec3(1.,.689,.071))*1.36,on);
 }
 if(!bord && reifen){
  vec2 q=(UV-vec2(.589,.103))*vec2(42.,15.75);
  pix=mix(pix,nordfarbe(vec3(1.,.704,.113))*1.28,druck(q));
 }
 if(!bord && anzeige!=0. && ((UV.x-.5)*anzeige>0. || anzeige==2.)){
  vec2 q=vec2(abs(UV.x-.5)-.08,UV.y-.21)*vec2(38.,13.);
  float chevron=max(abs(q.y)+q.x*.9-.63,-q.x-.06);
  float tail=max(abs(q.y)-.186,abs(q.x+.335)-.345);
  float led=1.-smoothstep(.0,.11,min(chevron,tail));
  pix=mix(pix,vec3(.29,1.,.57),led);
 }
 // Drei getrennte Einparkzonen am vorderen Stoßfänger. Die Karte
 // bleibt sichtbar. Im Rückwärtsgang hat das Kamerabild Vorrang.
 if(bord && vorne && !zurueck && UV.y>.831){
  float gap=UV.x<.37?abstand.x:(UV.x<.63?abstand.y:abstand.z);
  float x=abs(fract((UV.x-.11)/.26)-.5);
  float y=(UV.y-.846)*7.;
  float on=step(.11,UV.x)*step(UV.x,.89)*(1.-smoothstep(.415,.444,x));
  float band=floor(y*4.);
  float strength=1.-smoothstep(.18,1.97,gap);
  float fill=step(.0,band)*step(band,3.)*step(.28,fract(y*4.));
  vec3 shade=nordfarbe(sensor(gap*1.76));
  pix=nordfarbe(vec3(.021,.047,.064))+on*fill*shade*(.156+.84*step(3.-floor(strength*3.93),band));
 }
 if(ruhezustand)pix=bord?nordfarbe(vec3(.067,.093,.117)):texture(bild,atlas).rgb*.217;
 vec3 e=normalize(VIEW);
 float reflection=smoothstep(.21,.64,reflect(-e,NORMAL).x);
 ALBEDO=mix(pix*(bord?.893:1.074),pix*.86,spaet)+nordfarbe(vec3(.038,.062,.093))*(.16+.39*reflection);
}
