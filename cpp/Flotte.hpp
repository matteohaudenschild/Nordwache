#pragma once
// Vier unabhängige UV-Bereiche für die Folierung. Maße und Achsen wie in
// Werkstatt/Fahrzeuge.py. Beide Türen tragen vorwärts lesbare Schriftzüge.
void fuhrpark(){
 constexpr int polar=0xf5f7f6, petrol=0x005466, hell=0x0a7181;
 Canvas p(2048,2048,polar);
 for(int side=0;side<2;side++){
  float y=672.f*side;
  auto x=[&](float z){return 1024.f+(side?-1:1)*z*480.f;};
  auto v=[&](float h){return y+(1.4f-h)*456.f;};
  p.poly(petrol,{{x(-1.88),v(.594)},{x(-1.32),v(.837)},{x(1.803),v(.931)},{x(1.948),v(.733)},{x(1.67),v(.437)},{x(-1.49),v(.315)}});
  p.line(hell,4,x(-1.09),v(.863),x(1.69),v(.947));
  p.line(0xadc2c8,6,x(-.865),v(.325),x(.922),v(.393));
  p.line(petrol,3,x(-.84),v(.30),x(.904),v(.368));
  p.logo(x(-.149),v(.638),121);
  p.label(L"REVIER  21",0xe7f4f4,x(1.352),v(.799),124,19);
  p.line(0xf34a42,4,x(1.258),v(.766),x(1.451),v(.766));
 }
 p.poly(petrol,{{121,1373},{903,1373},{747,1912},{277,1912}});
 p.line(0x0b7181,6,103,1373,278,1983);
 p.line(0x0b7181,6,923,1373,746,1983);
 p.logo(512,1686,131);
 p.poly(petrol,{{1132,1509},{1939,1509},{1842,1726},{1232,1726}});
 // Heckklappe. Der Kennzeichenhalter liegt von x = 1397 bis 1675.
 p.logo(1321,1616,33);
 p.label(L"REVIER  21",0xf4f7f5,1750,1614,112,19);
 p.line(0xf34a42,4,1712,1630,1788,1630);
 p.line(hell,4,1162,1497,1910,1497);
 p.line(0xadc2c8,4,1254,1737,1820,1737);
 p.save(L"folierung");
 // Gehäuse der digitalen Instrumente mit präziser Teilung.
 Canvas d(1536,576,0x080f16);
 for(int dial=0;dial<2;dial++){
  float cx=dial?1245.f:291.f;
  d.ellipse(0x101b23,cx,288,273,273);
  d.ring(0x314453,4,cx,288,273,273);
  d.ring(0x1d323f,16,cx,288,224,224);
  int steps=dial?40:32;
  for(int i=0;i<=steps;i++){
   float a=-2.095f+i*4.19f/steps;
   float x=sin(a),z=-cos(a),end=i%4?245:224;
   int color=(!dial&&i>=25)?0xff6253:i%4?0x94a9b5:0xe9f9ff;
   d.line(color,i%4?3:6,cx+x*257,288+z*257,cx+x*end,288+z*end);
   if(i%4==0){
    auto s=to_wstring(dial?i*5:i/4);
    d.label(s,color,cx+x*194,288+z*194,24*s.size(),44,L"Bahnschrift");
   }
  }
  d.label(dial?L"km/h":L"× 1000",0x9caab5,cx,387,dial?89:103,28);
  d.ring(0x21c8c0,3,cx,288,109,109);
 }
 d.line(0x36525d,2,619,102,916,102);
 d.label(L"REVIER   21",0xc3e7ed,768,63,198,33,L"Bahnschrift");
 d.label(L"SICHERHEIT  NORD",0x8eb4bb,768,470,246,27,L"Bahnschrift");
 d.line(0x36525d,2,619,431,916,431);
 d.save(L"instrumente");
 Canvas mon(1024,608,0x0a141c);
 mon.fill(0x182b38,0,0,1024,84);
 mon.label(L"FUNK       /       LEITSTELLE",0xe7f3f5,270,42,414,39,L"Bahnschrift");
 mon.ellipse(0x5be4c6,917,42,10,10);
 for(int i=0;i<4;i++)mon.fill(0xcfe8e8,944+10*i,49-i*7,6,7+i*7);
 mon.label(L"NORD 21",0xe9f7f8,500,237,435,99,L"Bahnschrift");
 mon.label(L"OBJEKTSCHUTZ    •    BERLIN",0x77aeae,500,324,475,36,L"Bahnschrift");
 for(int i=0;i<130;i++){
  int x=54+i*7,h=3+int(21*abs(sin(i*3.13)*cos(i*.18))*abs(cos(i*.57)));
  mon.line(0x5ad9ce,4,x,420-h,x,420+h);
 }
 mon.fill(0x162732,0,509,1024,99);
 mon.label(L"DIENST      /      FUNK      /      FAHRZEUG",0xb4c7cc,512,561,743,35,L"Bahnschrift");
 mon.line(0x5aeccd,6,440,512,581,512);
 mon.save(L"bordfunk");
 // Je 4 Reihen pro Viertel. Das Nummernschild bleibt beim Umsteigen am Auto.
 Canvas medallion(384,384,0x151f26);
 medallion.ellipse(0x26343e,192,192,183,183);
 medallion.ring(0x96a6a7,8,192,192,168,168);
 for(int j:{0,1,2})medallion.poly(j==2?0xaacbcc:0xd9e4e6,{{70.f+j*64,239},{121.f+j*64,135},{154.f+j*64,135},{103.f+j*64,239}});
 medallion.save(L"neutral");
 Canvas plates(2048,2048,0x191f24);
 const wstring letters=L"ABCDEFGHJKLMNPRSTUVWXYZ";
 for(int i=0;i<64;i++){
  int x=(i%4)*512,y=(i/4)*128;
  plates.fill(0x121619,x+7,y+6,498,116);
  plates.fill(0xf6f7ee,x+11,y+11,490,106);
  plates.fill(0x003788,x+11,y+11,52,106);
  plates.label(L"D",0xffffff,x+37,y+90,22,32,L"Bahnschrift");
  for(int j=0;j<12;j++){
   float rad=j*6.283185f/12.f;
   plates.ellipse(0xffcd30,x+37+16*cos(rad),y+39+16*sin(rad),1.6f,1.6f);
  }
  plates.label(L"B",0x13181c,x+103,y+64,56,94,L"Bahnschrift");
  int color=i%3==0?0xc2cb8e:i%3==1?0xf28680:0x84a8cf;
  plates.ellipse(color,x+158,y+40,15,15);
  plates.ring(0x4e5153,2,x+158,y+40,15,15);
  plates.line(0x414951,2,x+158,y+40,x+151,y+28);
  plates.ellipse(0xc9d1c3,x+158,y+85,19,19);
  plates.ring(0x4b5565,2,x+158,y+85,19,19);
  plates.fill(0xa73523,x+153,y+78,10,14);
  wstring id=L"";
  id+=letters[(i*7+5)%letters.size()];id+=letters[(i*17+2)%letters.size()];
  id+=L" "+to_wstring(100+(113*i+289)%899);
  plates.label(id,0x13181c,x+336,y+64,277,94,L"Bahnschrift");
  for(int dx:{77,481})plates.ellipse(0x626664,x+dx,y+63,3.8,3.8);
 }
 plates.save(L"schilder");
}
