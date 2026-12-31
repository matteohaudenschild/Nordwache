#pragma once
// Ein gemeinsamer Bogen für kleine Aufdrucke rund um den Empfang.
// Jedes Feld enthält 512 × 256 Pixel mit etwas Beschnitt für die Mipmaps.
namespace Tischkarten {
void build(){
 Canvas p(2048,1024,0x263336);
 const int ink=0x203035,teal=0x074b44,sand=0xe6bf78,white=0xf9f6ec,steel=0x869393;
 auto slot=[&](int i,int c){
  p.g.ResetTransform();p.g.TranslateTransform((i%4)*512,(i/4)*256);
  p.fill(c,0,0,512,256);
 };
 auto word=[&](wstring s,int c,float x,float y,float width,float height){
  p.label(s,c,x,y,width,height,L"Segoe UI",FontStyleRegular);
 };
 slot(0,0x102e2e);
 p.label(L"الاستقبال",sand,256,80,209,94,L"Arial",FontStyleBold,0,true);
 p.line(sand,1.8,85,133,427,133);
 p.label(L"E M P F A N G",0xfae1a3,256,184,394,66,L"Segoe UI Semibold",FontStyleRegular);
 slot(1,0x122931);
 p.fill(0x205d60,0,0,512,46);p.fill(0x38bba7,21,15,12,16);
 word(L"EMPFANG   /   Tagesübersicht",white,156,22,214,21);
 p.ellipse(0x54d696,479,23,5,5);
 p.fill(0x1a3940,12,56,131,177);
 const wchar_t* names[]={L"Termine",L"Nachrichten",L"Übergaben",L"Einstellungen"};
 for(int i=0;i<4;i++){
  int y=81+35*i;
  p.ring(i?steel:0x74e3be,2,31,y,6,6);
  word(names[i],i?0xd1dad9:0x92eabf,87,y,62+6*i,15);
 }
 for(int i=0;i<5;i++){
  int y=79+31*i;
  p.fill(0x245057,155,y-14,340,26,i%2?108:182);
  p.fill(i<3?0x55d5b9:0xf9bc61,157,y-14,4,26);
  word(to_wstring(9+i)+L":00",white,202,y,44,16);
  word((i%2)?L"Anmeldung":L"Besprechung",white,323,y,94,15);
  p.line(0x93b8b2,2,415,y,472,y);
 }
 slot(2,0x21272a);
 Tasten::each([&](float x,float z,float w,const wstring& text){
  float a=9.f+x*26.7f,b=10.f+z*36.5f;
  p.fill(text==L"↵"?0x208678:text==L"Esc"?0x955142:0x454c50,a,b,w*26.7f-2.7f,33.f);
  if(text!=L" ")word(text,white,a+(w*26.7f-2.7f)*.5f,b+15,min(21.f,10.f*text.size()),text.size()>3?11.f:18.f);
 });
 slot(3,0xe5e5d7);
 p.fill(teal,0,0,512,52);
 p.logo(89,25,31);
 p.label(L"ÜBERGABE",white,385,26,168,28);
 for(int j=0;j<7;j++){
  int y=75+24*j;
  p.line(0x7d8b8b,1,29,y,482,y);p.line(ink,2,38,y-4,85,y-4);
  if(j<4)for(int i=0;i<6;i++)p.bez(0x344c6d,1.9,143+i*21,y-8,157+i*21,y-26,144+i*21,y+9,164+i*21,y-9);
 }
 for(int i:{104,334,411})p.line(0x7d8b8b,1,i,52,i,219);
 slot(4,0x24454a);
 p.fill(0xc2ded5,23,16,466,99);
 p.label(L"01  •  EMPFANG",0x18272c,253,66,330,49);
 for(int j=0;j<3;j++)for(int i=0;i<6;i++){
  int x=26+i*78,y=134+36*j;
  p.fill(i==5?(j==1?0x3c926a:0xaa4235):0x7f8888,x,y,70,30);
  word(to_wstring((i+6*j+1)%10),white,x+36,y+14,11,26);
 }
 slot(5,0xecede1);p.fill(teal,0,0,512,61);p.fill(0x21736a,0,207,512,49);
 p.label(L"BESUCH",white,98,30,138,39);word(L"GAST",white,428,30,85,34);
 p.label(L"18",teal,126,133,126,151);
 word(L"Bitte sichtbar tragen",ink,337,114,234,30);
 word(L"Am Empfang zurückgeben",ink,339,160,262,25);
 p.line(0xa6c8c0,4,32,231,476,231);
 slot(6,0xeae3d1);
 p.fill(0x15494c,26,12,202,223);
 for(int j=0;j<10;j++)p.ring(0xe5bf89,1.6,126,124,80-j*3,80-j*3);
 p.fill(0xad603a,106,29,39,190);
 p.label(L"KULTUR",0x15353d,368,80,208,66);
 word(L"JAHRESPROGRAMM",teal,361,148,197,25);
 p.line(0x955b40,4,268,203,466,203);
 slot(7,0x144840);
 p.label(L"B E R L I N",sand,256,105,347,70);
 p.line(0xdac18a,2,93,158,419,158);word(L"KULTUR   /   IM DIALOG",white,253,189,238,28);
 slot(8,0x091a1d);
 p.ring(0xf6d591,5,256,128,112,112);
 for(int j=0;j<60;j++){
  float a=tau*j/60.,r=(j%5)?100:90;
  p.line(0xfbe0b1,j%5?2:4,256+sin(a)*r,128-cos(a)*r,256+sin(a)*107,128-cos(a)*107);
 }
 p.line(white,8,256,128,238,64);p.line(white,5,256,128,332,85);p.ellipse(sand,256,128,8,8);
 slot(9,0x143635);
 p.label(L"Besprechung",0xf9e2b1,254,152,352,71);
 word(L"01    /    MEETING ROOM",white,256,82,310,36);
 slot(10,0x083b36);
 p.label(L"Bitte hier warten",white,255,158,397,63);
 word(L"PLEASE WAIT HERE",sand,254,92,289,38);
 slot(11,0xf5ebd3);
 for(int i=0;i<9;i++){
  int x=34+i*54;
  p.fill(i%3==0?0xc48247:i%3==1?0x5f9180:0xc9a982,x,68+35*sin(.794*i),27,109);
 }
 slot(12,0x2d3536);
 for(int j=1;j<=6;j++)for(int i=0;i<28;i++)p.line(0x121c21,4,58+14*i,58+j*18,64+14*i,58+j*18);
 slot(13,0x0b4342);
 p.label(L"INFORMATION",white,255,128,417,66);
 slot(14,0x125347);
 p.label(L"01",sand,256,130,263,178);
 slot(15,0xe9e5db);
 p.g.ResetTransform();
 p.save(L"empfangstisch");
}
}
