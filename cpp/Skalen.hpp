#pragma once
// Ein Atlas mit sechs separaten Skalenpaaren, passend zu den Achsen
// der Zeiger im Innenraum. Entwurf in 1536 × 576, Ausgabe in 1280 × 480.
void skalen(){
 Canvas d(2560,1440,0x080f16);
 struct Stil{int grund,rand,papier,buchstabe,klein,farbe;};
 const Stil styles[]={
  {0x080f16,0x314453,0x101b23,0xe9f9ff,0x94a9b5,0x22cabd},
  {0x0d0e10,0x56211f,0x161719,0xf5f2ee,0x9ca5a8,0xf65340},
  {0x0b141a,0x466579,0xc0caca,0x142738,0x4a6173,0x277cb0},
  {0x080e1b,0x173257,0x091426,0xe6f4ff,0x839cb4,0x5bc5ff},
  {0x0b100f,0x776853,0x131a1c,0xf8f3da,0xa69e8c,0xe3aa62},
  {0x101519,0x3c474c,0x1e2529,0xf6f8ef,0xa3afb1,0x9caeb7}
 };
 for(int id=0;id<6;id++){
  const auto& q=styles[id];
  auto base=d.g.Save();
  d.g.TranslateTransform((id%2)*1280,(id/2)*480);
  d.g.ScaleTransform(5.f/6,5.f/6);
  d.fill(q.grund,0,0,1536,576);
  for(int dial=0;dial<2;dial++){
   float cx=dial?1245.f:291.f;
   d.ellipse(q.papier,cx,288,271,271);
   d.ring(q.rand,6,cx,288,271,271);
   d.ring(q.papier,6,cx,288,261,261);
   if(id==3)d.ring(0x1a3247,24,cx,288,232,232);
   else if(id==4){
    d.ring(0x453924,13,cx,288,223,223);
    d.ring(q.farbe,3,cx,288,212,212);
    for(int tick=0;tick<120;tick++){
     float z=tick*tau/120.f;
     d.line(q.farbe,2,cx+cos(z)*100,288+sin(z)*100,cx+cos(z)*110,288+sin(z)*110);
    }
   }else if(id==2){
    d.ellipse(0x253947,cx,288,127,127);
    d.ring(0x3177a0,8,cx,288,131,131);
   }else{
    d.ring(q.rand,id==1?11:7,cx,288,221,221);
    if(id==1){
     for(int tick=0;tick<34;tick++){
      float r=128-2*tick;
      d.ring(tick%2?0x171719:0x232327,2.f,cx,288,r,r);
     }
    }
    if(id!=5)d.ring(q.farbe,id==1?8:4,cx,288,127,127);
   }
   int steps=dial?40:32;
   for(int i=0;i<=steps;i++){
    float a=-2.095f+i*4.19f/steps;
    float x=sin(a),z=-cos(a),end=i%4?245:222;
    int color=(!dial&&i>=25)?(id==2?0xa82b24:0xff6253):i%4?q.klein:q.buchstabe;
    if(id==3)end=i%4?249:238;
    d.line(color,i%4?3.5f:7.f,cx+x*257,288+z*257,cx+x*end,288+z*end);
    if(i%4==0){
     auto s=to_wstring(dial?i*5:i/4);
     float pos=id==3?184.f:190.f;
     d.label(s,color,cx+x*pos,288+z*pos,(id==5?27.f:24.f)*s.size(),id==5?49.f:45.f,L"Bahnschrift");
    }
   }
   d.label(dial?L"km/h":L"× 1000",id==2?0xc1e1ea:q.klein,cx,375,dial?87:99,29);
   if(id==3)d.label(dial?L"TEMPO":L"U/MIN",q.farbe,cx,284,129,33,L"Bahnschrift");
  }
  d.line(q.rand,3,621,101,914,101);
  d.line(q.rand,3,621,407,914,407);
  if(id==0)d.label(L"NORD   21",0xa2e1da,768,62,162,36,L"Bahnschrift");
  else{
   for(int j=0;j<7;j++){
    float x=677+j*27.f;
    d.fill(j>=6?0x91241a:q.rand,x,46,22,22);
   }
  }
  d.label(L"km/h",0xbad2d8,768,379,83,27,L"Bahnschrift");
  d.g.Restore(base);
 }
 d.save(L"instrumente");
 Canvas gears(1024,88,0);
 for(int j=0;j<8;j++){
  auto txt=j==0?wstring(L"R"):j==1?wstring(L"P"):L"D"+to_wstring(j-1);
  gears.label(txt,0xffffff,64+j*128,44,j<2?39:83,67,L"Bahnschrift");
 }
 gears.save(L"fahrstufe");
}
