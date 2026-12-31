#pragma once
// Vorder- und Rückseite, 36 austauschbare Zeichen und der eigene
// Dienstwagen. Spielplaketten mit fiktivem Radmotiv statt Amtssiegel.
namespace Blech {
constexpr int ink=0x14191c;
constexpr int enamel=0xf2f4ee;
constexpr float H=448.f;
void rounded(Canvas& p,float left,float top,float w,float h,float r,int c){
 p.fill(c,left+r,top,w-2*r,h);
 p.fill(c,left,top+r,w,h-2*r);
 for(float x:{left+r,left+w-r})for(float y:{top+r,top+h-r})p.ellipse(c,x,y,r,r);
}
void symbol(Canvas& p,float x,float y,float a){
 vector<PointF> star;
 for(int k=0;k<10;k++){
  float t=float(k*tau/10.-tau/4.);
  float r=k%2==0?a:.398f*a;
  star.emplace_back(x+r*cos(t),y+r*sin(t));
 }
 p.poly(0xffda49,star);
}
void base(Canvas& p,float y,bool rear,bool own=false){
 rounded(p,0.f,y,2048,H,37,0x141a20);
 rounded(p,7.f,y+7,2034,H-14,32,0xc0c3c0);
 rounded(p,10.f,y+10,2028,H-20,29,ink);
 rounded(p,22.f,y+22,2004,H-44,19,enamel);
 rounded(p,22.f,y+22,193.f,H-44,19,0x0a3f90);
 p.fill(0x0a3f90,116,y+22,105,H-44);
 for(int j=0;j<12;j++){
  float a=float(j*tau/12.);
  symbol(p,122+64*cos(a),y+122+64*sin(a),14.9f);
 }
 p.label(L"D",0xf8faf5,121,y+341,93,154,L"Bahnschrift");
 if(own)p.label(L"SN",ink,521,y+280,409,361,L"Bahnschrift");
 else p.label(L"B",ink,407,y+280,219,362,L"Bahnschrift");
 float x=own?835:628;
 if(rear){
  float v=y+128;
  p.ellipse(0x484338,x,v,69,69);
  p.ellipse(0xe1bb72,x,v,65,65);
  p.ring(0x51432b,3,x,v,33,33);
  for(int m=0;m<12;m++){
   float a=float((m-1)*tau/12.);
   p.label(to_wstring(m+1),ink,x+sin(a)*49,v-cos(a)*49,m>8?22:14,19,L"Bahnschrift",FontStyleBold,float(m-1)*30);
   if(m>1&&m<5)p.line(ink,6,x+sin(a)*56,v-cos(a)*56,x+sin(a)*64,v-cos(a)*64);
  }
  p.label(L"28",ink,x,v,42,37,L"Bahnschrift");
 }
 float v=y+(rear?315.f:223.f);
 p.ellipse(0xb8bcb3,x,v,83,83);
 p.ellipse(0xfafaf2,x,v,80,80);
 p.ring(0x343f44,4,x,v,77,77);
 p.ring(0x697075,3,x,v,52,52);
 for(int i=0;i<36;i++){
  float a=float(tau*i/36.);
  p.line(i%3==0?0xaf3c32:0x798888,3,x+sin(a)*58,v+cos(a)*58,x+sin(a)*67,v+cos(a)*67);
 }
 p.ring(0xc24639,11,x,v,28,28);
 for(int i=0;i<3;i++){
  float a=float(tau*i/3.);
  p.line(0x284859,10,x,v,x+sin(a)*36,v+cos(a)*36);
 }
 p.ellipse(ink,x,v,9,9);
 if(own){
  p.label(L"NW",ink,1207,y+280,433,362,L"Bahnschrift");
  p.label(L"2",ink,1653,y+280,210,362,L"Bahnschrift");
  p.label(L"1",ink,1841,y+280,98,362,L"Bahnschrift");
 }
}
void bake(){
 Canvas plates(2048,2048,enamel);
 base(plates,0,false);
 base(plates,H,true);
 const wstring letters=L"0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
 for(int n=0;n<36;n++){
  int x=n%12*160+80+64,y=n/12*320+207+960;
  int w=142;
  if(n==1||letters[n]==L'I')w=71;
  if(letters[n]==L'W'||letters[n]==L'M')w=150;
  plates.label(letters.substr(n,1),ink,x,y,w,302,L"Bahnschrift");
 }
 plates.save(L"schilder");
 Canvas duty(2048,448,ink);
 base(duty,0,true,true);
 duty.save(L"kenn");
}
}
