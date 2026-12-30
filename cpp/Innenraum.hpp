#pragma once
// Im Namensraum Cockpit. Alle Varianten behalten dieselben Bezugspunkte
// für die Griffe und das Navi. Die Modulbreiten und Schalter sind separat.
struct Ausstattung {
 int naht,leiste,schale,licht;
 float breite,hoehe,knick;
};
constexpr Ausstattung kabine[]={
 {0x79918d,0x899ca1,0x252d33,0x30a99d,.283,.168,.257}, // Dienst
 {0xa34b46,0x8e3233,0x212327,0xd64436,.248,.147,.418}, // Kompakt
 {0xaa9471,0xb6b8ad,0x2e3336,0x669aba,.307,.182,.123}, // Kombi
 {0xbca889,0xb9a180,0x20232b,0x7ca3db,.336,.199,.166}, // Limousine
 {0xc39b64,0xa48050,0x282e2e,0xd79132,.29,.172,.34},   // SUV
 {0x666b6b,0x828a8d,0x32383c,0x71a1ad,.249,.148,.014} // Transporter
};
string suffix(int type){return type?std::to_string(type-1):"";}
// Alle neuen Eckpunkte einschließlich Rahmen und Normalen gemeinsam drehen.
using Anfang=std::map<string,size_t>;
Anfang markierung(){
 Anfang sizes;
 for(const auto& [label,surface]:*mesh)sizes[label]=surface.verts.size();
 return sizes;
}
void schwenken(Anfang start,V p,float neigung){
 for(auto& [label,surface]:*mesh){
  for(size_t i=start[label];i<surface.verts.size();++i){
   surface.verts[i]=p+(surface.verts[i]-p).yaw(neigung);
   surface.norms[i]=surface.norms[i].yaw(neigung);
  }
 }
}
void rundduese(V o,float r,C color){
 tube(o-Z*.029,o,r*1.04,r,0x383c42,32,pad);
 ring(o,r*.92,r*.92,.0038,color,trim,34);
 tube(o-Z*.006,o+Z*.001,r*.82,r*.86,ebony,32,pad);
 for(int j=-2;j<=2;j++){
  float y=j*r*.271f;
  float x=sqrt(r*r*.71f-y*y);
  rod(o+V(-x,y,.004f),o+V(x,y,.004f),.0025,.003f,0x646e76,pad);
 }
 tube(o+Z*.003,o+Z*.011,r*.21,r*.179,0xb6c1c3,18,trim);
}
void langduese(V p,float w,C lip){
 contour(p,w,.054,.014,.025,dark,pad);
 contour(p+Z*.002,w-.003,.047,.012,.002,lip,trim);
 contour(p+Z*.005,w-.009,.043,.009,.006,0x070b0d,pad);
 for(int j=-1;j<2;j++)box(p+V(0,j*.011,.007),{w-.016f,.003,.008},0x5c6468,pad);
 for(float x:{-.24f,.24f}){
  contour(p+V(x*w,0,.012),.027,.023,.005,.006,hide,pad);
  box(p+V(x*w,0,.013),{.019,.003,.003},0xaab5b8,trim);
 }
}
void instrumente(int type){
 V cluster={-.377,.845,-.403};
 const auto& q=kabine[type];
 // Jede Skala hat ihren Mittelpunkt an der Achse der separaten Nadel.
 // Auf der Stirnfläche endet die Textur genau am Rahmen. Die Gehäusekanten
 // benutzen eigene Materialien, damit sich die Grafik nicht seitlich wiederholt.
 bool flat=type==3;
 float rad=flat?.014f:type==5?.025f:.053f;
 contour(cluster-Z*.027,.426,.201,rad+.013,.079,q.schale,pad,.077);
 contour(cluster-Z*.016,.398,.176,rad+.005,.035,0x101419,pad,.077);
 contour(cluster-Z*.006,.351,.137,rad+.002,.02,type==4?q.leiste:0x626e76,trim,.077);
 contour(cluster-Z*.002,.347,.132,rad,.017,ebony,pad,.077);
 contour(cluster,.34,.1275,rad,0.,white,"instrumente",.077);
 if(!flat){
  for(float x:{-.48258594f,-.27141406f}){
   ring({x,.845,-.3976},.0601,.0601,.00164,q.leiste,trim,52);
   if(type==4)ring({x,.845,-.3974},.0573,.0573,.00062,0x43484d,pad,40);
  }
 }else{
  contour({-.383,.931,-.409},.397,.006,.003,.01,0x6a7281,trim);
  contour({-.377,.781,-.4},.291,.003,.001,.005,q.licht,"licht");
 }
}
void beifahrer(int type){
 const auto& q=kabine[type];
 // Quer verlaufende Zierleiste mit Streiflicht an der Oberkante.
 V o(type==5?.526f:.499f,.796,-.453);
 if(type==3){
  contour(o,.443,.132,.022,.054,0x624638,"wurzelholz",.18);
  langduese(o+V(.009,.01,.023),.414,q.leiste);
  contour(o+V(0,-.061,.014),.418,.004,.002,.006,q.licht,"licht");
  langduese({-.691,.803,-.421},.136,q.leiste);
 }else if(type==4){
  contour(o,.458,.154,.038,.06,q.schale,pad);
  for(float x:{.333f,.666f})rundduese({x,.815,-.416},.0562,q.leiste);
  rundduese({-.707,.814,-.404},.054,q.leiste);
  for(float x:{.395f,.544f}){
   box({x,.78,-.424},{.027,.054,.056},q.leiste,trim);
   tube({x,.782,-.413},{x,.805,-.371},.014,.016,0x28282b,14,pad);
  }
  rod({.384,.806,-.361},{.555,.806,-.361},.03,.026,hide,pad);
  rod({.39,.807,-.347},{.547,.807,-.347},.008,.003,q.leiste,trim);
 }else if(type==5){
  contour(o,.414,.146,.014,.046,0x353c3d,pad);
  contour(o+Z*.006,.383,.103,.015,.013,0x111618,pad);
  box({.509,.744,-.434},{.389,.014,.083},soft,pad);
  box({.509,.751,-.392},{.39,.019,.01},0x626969,trim);
  for(float x:{-.714f,.69f})vents({x,.834,-.421},.117);
  for(float x:{-.716f,.703f}){
   V a(x,.962,-.883),b(x*.964,1.214,-.558);
   rod(a,b,.032,.032,0x858882,pad);
   rod(a,a-X*std::copysign(.044f,-x)-Z*.084,.024,.024,0x6d706a,pad);
   rod(b,b+Z*.091,.025,.025,0x6d706a,pad);
  }
  // Ablage für das Klemmbrett unterhalb der Frontscheibe.
  box({.148,.906,-.76},{.478,.012,.237},0x24292b,pad);
  for(float z:{-.88f,-.64f})box({.148,.913,z},{.482,.023,.009},0x53595c,pad);
  for(float x:{-.092f,.388f})box({x,.913,-.76},{.011,.023,.25},0x53595c,pad);
 }else if(type==1){
  for(float x:{-.714f,.305f,.687f})rundduese({x,.82,-.424},.0524,q.leiste);
  contour({.493,.783,-.442},.231,.043,.019,.033,0x252a2d,pad);
  rod({.389,.782,-.426},{.598,.782,-.426},.006,.004,q.leiste,trim);
 }else{
  vents({-.706,.806,-.432},.146);
  if(type==2){
   contour(o,.446,.102,.017,.041,0x363937,pad);
   langduese({.5,.808,-.435},.414,0xc0c1ba);
   contour({.5,.761,-.428},.414,.013,.005,.017,0x9d7150,"wurzelholz");
  }else{
   vents({.367,.811,-.461},.234);
   vents({.697,.806,-.432},.146);
  }
 }
 if(type!=5){
  contour({.462,.708,-.431},.392,.098,.017,.059,0x272d31,pad);
  contour({.463,.721,-.425},.091,.027,.009,.014,0x111419,pad);
  contour({.463,.725,-.418},.082,.008,.003,.01,q.leiste,trim);
 }
}
void mittelteil(int type){
 const auto &q=kabine[type];
 float width=q.breite,h=q.hoehe;
 V p={type==5?.101f:.076f,type==5?.830f:type==1?.872f:type==3?.877f:.867f,type==5?-.38f:-.421f};
 // Display, Einfassung und Schalter als eine Einheit zum Fahrer neigen.
 auto start=markierung();
 float r=type==4?.024f:type==3?.009f:.015f;
 float w=width+(type==5?.069f:type==3?.026f:.043f);
 contour(p-Z*.016,w+.007,h+.039,r+.002,.066,q.leiste,trim,.054);
 contour(p,w,h+.031,r,.037,ebony,pad,.054);
 contour(p+Z*.002,width,h,.006,0.,white,"bordfunk",.054);
 if(type!=3){
  for(int s:{-1,1}){
   knob(p+V(s*(w*.5f-.012f),.017-h*.5f,.003),type==5?.011:.0073);
   for(int j=0;j<3;j++){
    float a=s*(w*.5f-.012f);
    V key=p+V(a,h*.5f-.018-j*.017,.0);
    box(key,{.013,.011,.003},graphite,pad);
    box(key+Z*.002,{.005,.0013,.0007},j==0?q.licht:0x888a89,"licht");
   }
  }
 }else for(int j=-2;j<3;j++)
  box(p+V(.028*j,-h*.5f-.009,.008),{.016,.002,.001},j==0?0xc38642:0x8d99a1,"licht");
 if(type==5){
  for(int s:{-1,1}){
   box(p+V((w*.5f+.026f)*s,-.015,-.03),{.042,.174,.071},0x171b1d,pad);
   for(int i=-3;i<=3;i++)
    box(p+V((w*.5f+.026f)*s,-.016+i*.019,.009),{.031,.003,.014},0x72787d,pad);
  }
 }
 schwenken(start,p,-.177f);
 if(type==1){
  rundduese({-.044,.695,-.409},.046,q.leiste);
  rundduese({.111,.695,-.409},.046,q.leiste);
 }else if(type==3||type==2)langduese({.033,.693,-.42},.30,q.leiste);
 else vents({.025,.698,-.424},.283);
}
