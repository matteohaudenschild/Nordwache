#pragma once
// Ein Atlas mit sechs separaten Skalenpaaren, passend zu den Achsen
// der Zeiger im Innenraum. Entwurf in 1536 × 576, Ausgabe in 1280 × 480.
// Druckbild hinter den Skalen. Die fein geschliffenen Ringe werden
// einmal im Atlas belichtet. Zeiger, ihr Schatten und Leuchten bewegen
// sich getrennt davon im Spiel.
void zifferblatt(Canvas& d,int id,int col,float x){
 auto shade=[&](float value){
  auto ch=[&](int bit){return clamp(int(((col>>bit)&255)*value+.5f),0,255);};
  return (ch(16)<<16)|(ch(8)<<8)|ch(0);
 };
 bool black=id!=2;
 for(int i=270;i>0;i-=2){
  float n=i/270.f;
  d.ellipse(shade(1.05f-.40f*powf(n,13.f)-.22f*powf(1.f-n,6.f)),x,288,i,i);
 }
 for(int j=0;j<768;j++){
  float a=tau*j/768.,c=cosf(a),s=sinf(a);
  float reflection=.27f+.17f*cosf(4.f*a+.4f)+.36f*powf(max(0.f,-c*s*2),3.f);
  float r=black?129:141;
  d.line(black?0x9ca7b0:0xffffff,1.53f,x+r*c,288+r*s,x+263*c,288+263*s,
         int((black?15:36)*reflection*(1.f+.26f*cosf(317.f*a))));
  d.line(0xe4f0ff,2.4f,x+260*c,288+260*s,x+265*c,288+265*s,int(162*reflection));
 }
 // Am Rand des vertieften Mittelstücks hängt eine schmale Schattenfuge.
 for(int j=0;j<9;j++){
  Pen seam(color(0x03090d,82-8*j),2.51f);
  d.g.DrawEllipse(&seam,x-128-j*1.72f,160-j*1.72f,256.f+j*3.44f,256.f+j*3.44f);
 }
 for(int i=0;i<19;i++){
  int r=39+4*i;
  d.ring(shade(1.01f+.1f*(i%2)),1.54f,x,288,r,r);
 }
}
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
   if(id==3)d.ellipse(q.papier,cx,288,271,271);
   else zifferblatt(d,id,q.papier,cx);
   d.ring(q.rand,6,cx,288,271,271);
   d.ring(q.papier,3,cx,288,259,259);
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
   // Roter Drehzahlbereich hinter den Hauptmarken.
   if(!dial && id!=3){
    for(int j=0;j<196;j++){
     float a=1.179f+j*(.916f/195.f),u=sinf(a),v=-cosf(a);
     float n=219.f+9.f*(1.f-j/195.f);
     d.line(0xcf2e24,2.15f,cx+n*u,288+n*v,cx+255*u,288+255*v,int(25+.35f*j));
    }
   }
   int steps=dial?40:32;
   for(int i=0;i<=steps;i++){
    float a=-2.095f+i*4.19f/steps;
    float x=sin(a),z=-cos(a),end=i%4?245:222;
    int color=(!dial&&i>=25)?(id==2?0xa82b24:0xff6253):i%4?q.klein:q.buchstabe;
    if(id==3)end=i%4?249:238;
    else if(i%4==2)end=237.f;
    if(i%4==0 && id!=3){
     d.line(0,11.f,cx+x*257+2,291+z*257,cx+x*end+2,291+z*end,76);
    }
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
  d.line(q.rand,3,621,431,914,431);
  if(id==0)d.label(L"NORD   21",0xa2e1da,768,62,162,36,L"Bahnschrift");
  else{
   for(int j=0;j<7;j++){
    float x=677+j*27.f;
    d.fill(j>=6?0x91241a:q.rand,x,46,22,22);
   }
  }
  d.label(L"km/h",0xbad2d8,768,379,91,36,L"Bahnschrift");
  d.g.Restore(base);
 }
 d.save(L"instrumente");
 // Geschwindigkeitsziffern und Fahrstufen in derselben Helligkeitsmaske.
 // Die schmale Eins behält ihre eigene Laufweite.
 Canvas gears(1280,384,0);
 for(int j=0;j<8;j++){
  auto txt=j==0?wstring(L"R"):j==1?wstring(L"P"):L"D"+to_wstring(j-1);
  gears.label(txt,0xffffff,80+j*160,56,j<2?55:106,89,L"Bahnschrift");
 }
 for(int j=0;j<10;j++)
  gears.label(to_wstring(j),0xffffff,64+j*128,241,j==1?66:109,196,L"Bahnschrift");
 gears.save(L"fahrstufe");
}
