#pragma once
#include "Geometrie.hpp"
// Kurze mechanische Spielgeräusche. Die Straßengeräusche liegen separat vor.
namespace Klang{
constexpr int rate=32000;
float wave(float x){return sin(tau*x);}
float burst(float t,float fade){return t<0?0:expf(-fade*t)*min(1.f,t*2100);}
float gated(float t,float start,float end,float rise=.004f){
 return std::clamp(min(t-start,end-t)/rise,0.f,1.f);
}
template<typename Func>void write(string name,float seconds,Func f,bool loop=false,int pan=0){
 vector<float> vals;int count=rate*seconds;
 float lo=0,mid=0,loudest=.0001f;
 for(int i=0;i<count;i++){
  float t=float(i)/rate,n=randomf(-1,1);
  lo+=(n-lo)*.036f;mid+=(n-mid)*.393f;
  float x=f(t,lo*7,mid*2,n);
  if(!loop)x*=gated(t,0,seconds,.0018f);
  vals.push_back(x);loudest=max(loudest,abs(x));
 }
 vector<short> pcm;
 for(float x:vals)pcm.push_back(short(28400*tanh(x/loudest*1.94)));
 const int channels=pan==0?1:2;
 if(pan!=0){
  // Gegenüberliegendes Ohr mit weniger Pegel und sechs Samples Laufzeit.
  vector<short> stereo(pcm.size()*2);
  for(size_t i=0;i<pcm.size();i++){
   auto far=short(.433f*pcm[(i+pcm.size()-6)%pcm.size()]);
   stereo[2*i]=pan<0?pcm[i]:far;
   stereo[2*i+1]=pan>0?pcm[i]:far;
  }
  pcm.swap(stereo);
 }
 std::ofstream out("audio/"+name+".wav",std::ios::binary);
 auto u16=[&](uint16_t n){out.write((char*)&n,2);};auto u32=[&](uint32_t n){out.write((char*)&n,4);};
 out<<"RIFF";u32(36+pcm.size()*2);out<<"WAVEfmt ";u32(16);u16(1);u16(channels);u32(rate);u32(2*rate*channels);u16(2*channels);u16(16);out<<"data";u32(2*pcm.size());arrayOut(out,pcm);
}
void clips(){
 write("knall",.98f,[](float t,float l,float m,float n){
  float tail=burst(t-.099f,11.7f)*.225f+burst(t-.191f,11.1f)*.113f+burst(t-.298f,6.8f)*.092f+burst(t-.384f,4.91f)*.054f;
  float thump=wave(74*t+1.516f*(1-expf(-57*t)))*burst(t,23);
  float snap=(n*.89f+m*.735f+wave(571*t)*.342f)*burst(t,102);
  return snap+thump*.95f+(l*.98f+m*.6f)*burst(t,27)+tail*(l*.965f+m*.613f+n*.086f)+.53f*m*burst(t-.047,82);
 });
 write("wechsel",1.25,[](float t,float l,float m,float n){
  float metal=burst(t-.043,73)+burst(t-.123,72)*.66+burst(t-.654,74)*1.44+burst(t-.853,39)*.58+burst(t-.962,66);
  return metal*(wave(t*735)*.385+wave(t*1582)*.161+l*.461+m*.823)+gated(t,.17,.563,.175)*(m*.091+l*.038)+gated(t,.775,.881,.027)*m*.145;
 });
 write("hieb",.343f,[](float t,float l,float m,float n){
  float a=gated(t,.023,.278,.154);return a*a*(l*.912f+m*.45f+n*.087f);
 });
 write("treffer",.316f,[](float t,float l,float m,float n){
  return (l+wave(t*166-380*t*t)*1.19f+m*.39f)*burst(t,26)+.2948f*m*burst(t-.05,24);
 });
 write("metall",.437f,[](float t,float l,float m,float n){
  return (.47f*wave(2141*t)+.43f*wave(1362*t)+.38f*wave(3411*t))*burst(t,22)+(.74f*m+.618f*l)*burst(t,55.f);
 });
 write("stein",.29f,[](float t,float l,float m,float n){
  return (m*.856f+n*.42f+wave(t*346)*.486f)*burst(t,61)+m*.331f*(burst(t-.028,84)+burst(t-.116,54));
 });
 write("motor",2.f,[](float t,float l,float m,float n){
  float x=t*32+.006f*wave(t*5)+.011f*wave(1.5*t);
  float pulse=.4f+.5f*powf(.5f+.5f*wave(x),4);
  return .73f*wave(x*2)+.55f*wave(x*3+.4)+.284f*wave(x*5+.9)+.22f*wave(x*6)+.072f*wave(x*9)+(.94f*l+.17f*m)*pulse;
 },true);
 write("rollen",2.f,[](float t,float l,float m,float n){return (l+.44f*m+.116f*n)*(.56f+.06f*wave(t*5));},true);
 write("tor",2.4f,[](float t,float l,float m,float n){
  float p=gated(t,.02,2.24,.15),drive=gated(t,.06,2.16,.22),x=t*147+.98f*wave(t*1.5);
  float c=burst(t,24)+burst(t-2.169,28)+.32f*burst(t-2.23,31);
  return c*(wave(131*t)+l*1.48f+m*.72f)+drive*(.26f*wave(x)+.18f*wave(2*x)+.07f*wave(6*x))+p*(.52f*l+.18f*m)*(.62f+.36f*wave(t*12));
 });
 write("tuer",.61f,[](float t,float l,float m,float n){
  return (wave(t*240)+m)*burst(t,56)+.37f*m*burst(t-.032f,42)+(1.54f*wave(t*75)+l*1.91f+.25f*m)*burst(t-.19f,22)+.73f*wave(t*182)*burst(t-.228f,35);
 });
 write("rangieren",.094f,[](float t,float,float,float){return (.47f*wave(908*t)+.06f*wave(1816*t))*gated(t,.009,.071);});
 write("klick",.12f,[](float t,float l,float m,float n){return (m+.42f*wave(740*t)+.35f*wave(2940*t))*burst(t,87)+.28f*(n+wave(t*522))*burst(t-.039,74);});
 write("ok",.247f,[](float t,float l,float m,float n){return (.5f*wave(1312*t)+.025f*m)*(gated(t,.011,.078)+gated(t,.108,.174));});
 write("nein",.283f,[](float t,float l,float m,float n){return (.57f*wave(297*t)+.17f*wave(614*t)+.018f*m)*gated(t,.007,.228);});
 write("radio",.54f,[](float t,float l,float m,float n){
  return (m-.85f*l)*(.34f*gated(t,.017,.106)+.053f*gated(t,.071,.51)+.21f*gated(t,.372,.427)) + .423f*wave(1540*t)*gated(t,.136,.207)+.79f*burst(t-.412,94)*(m+wave(344*t));
 });
 write("hupe",.481f,[](float t,float l,float m,float n){
  float x=463*t+.097f*wave(t*4);
  return (wave(x)+.59f*wave(x*2)+.28f*wave(x*3)+wave(t*361)+.39f*wave(t*722))*gated(t,.004,.324,.019);
 });
 write("stopp",.307f,[](float t,float l,float m,float n){return (l+.69f*wave(t*64)+.11f*n)*burst(t,17)+wave(t*890)*gated(t,.093,.19);});
 for(int i=0;i<4;i++)write("tritt"+std::to_string(i),.48f,[i](float t,float l,float m,float n){
  float toe=.088f+.007f*i;
  float grain=(burst(t,21)+burst(t-toe,20)*.486f)*gated(t,0,.4,.011f);
  float sole=wave((98+i*7)*t-29*t*t)+.37f*wave((171+i*5)*t);
  return grain*(l*.74f+sole*.62f)+(.19f*m+.037f*n)*grain+.23f*m*burst(t-toe-.024f,15)*(.52f+.31f*wave(37*t));
 });
 // Bremsen beim Übergang von Haftung zu Schlupf und das Rollen über eine Kante.
 write("schlupf",2.f,[](float t,float l,float m,float n){
  float whine=wave(818*t+.94f*wave(4*t)+.29f*wave(28.5*t)+.162f*wave(64*t));
  float high=wave(1357*t+1.31f*wave(8*t)+.22f*wave(43*t));
  float friction=m*.39f+l*.39f+n*.167f;
  return (.77f+.313f*wave(4.5f*t)+.068f*wave(43*t))*
   (whine*(.316f+.139f*l)+high*(.102f+.17f*m)+friction);
 },true);
 write("kante",.32f,[](float t,float l,float m,float n){
  float hit=burst(t,43)*(.74f*wave(69*t+.36f*wave(t*16.5f))+.321f*l+.17f*m);
  float tail=burst(t-.058,26)*(.61f*wave(58*t)+.32f*l+.107f*n);
  return hit+tail;
 });
 // Zwei unabhängige Wasserfächer an den Radläufen. Langsame Turbulenz
 // moduliert die Hüllkurve, schnelle Spritzer treffen die Kunststoffschale.
 for(int pan:{-1,1}){
  float foam=0,body=0,air=0,drops=0,flutter=0;
  write(pan<0?"spritz_l":"spritz_r",3.75f,[&](float t,float l,float m,float n){
   foam+=(n-foam)*.132f;
   body+=(n-body)*.027f;
   air+=(n-air)*.51f;
   drops*=.977f;
   if(n>.986f)drops+=(n-.986f)*29.f;
   flutter+=(body-flutter)*.0053f;
   float cloud=(foam-body)*1.21f+(air-foam)*.63f;
   float swell=std::clamp(.65f+5.25f*flutter,.27f,.937f);
   float jet=cloud*swell+((air-n)*.254f+(foam-body)*.34f)*drops;
   return jet+.092f*l;
  },true,pan);
 }
}
}
