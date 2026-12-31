#pragma once
#include "Geometrie.hpp"
#include "Wachplatz.hpp"
#include "Raumlicht.hpp"
// Die statische Halle nutzt einen eigenen Lichtsatz. Wand, Decke, Ablage
// und Fußboden haben zusammenhängende Lichtflächen. Kleine Gegenstände
// erhalten die Werte an ihren Ecken. Alles liegt im selben Material.
namespace Foyer {
using std::abs;
enum Finish { matt=0, plaster=1, alu=2, timber=3, stone=4, leather=5, brass=6,
              plant=7, luminous=8, paper=9, monitor=10, basalt=11, woven=12, slab=13 };
const string mat="halle";
const C walnut=0xc7a183, oak=0xe6b885, stripe=0xe2ba75, dark=0x143032,
        cocoa=0x593a2c, emerald=0x265455, pale=0xefe9dc, frost=0xedecef, graphite=0x293033;
C finish(C v,Finish kind){v.a=(float(kind)+.18f)/255.f;return v;}
struct Light { V p,dir; float power,focus,span; };
struct Chart { Surface* s; size_t v; int w,h,x=0,y=0; };
vector<Light> lights;
vector<Chart> charts;
vector<Surface*> solids;
void part(const char* label){
 model(label);
 auto &s=(*mesh)[mat];
 solids.push_back(&s);
}
// Horizontaler und vertikaler Vektor spannen die sichtbare Seite auf.
void plane(V p,V h,V up,C c,Finish kind=matt,float density=0,float scale=1.f,float u=.0,float v=.0){
 auto& s=(*mesh)[mat];size_t start=s.verts.size();
 V a=p-h*.5f-up*.5f;
 quad(a,a+h,a+h+up,a+up,finish(c,kind),mat,h.length()/scale,up.length()/scale,u,v);
 if(p.y<.042f&&p.y>.0f&&h.cross(up).unit().y>.999f)flooring.push_back({p,h.length(),up.length()});
 if(density>0)charts.push_back({&s,start,max(4,(int)std::ceil(h.length()*density)),max(4,(int)std::ceil(up.length()*density))});
}
void sheet(V p,V h,V up,int id,bool active=false,C c=white){
 float x=(id%4)*.25f+.003f,y=(id/4)*.25f+.005f;
 V a=p-h*.5f-up*.5f;
 quad(a,a+h,a+h+up,a+up,finish(c,active?monitor:paper),mat,.244f,.24f,x,y);
}
void block_at(V p,float w,float h,float d,C c,Finish kind=matt,float size=1.f,float ao=.89f){
 box(p,{w,h,d},finish(c,kind),mat,size,ao);
}
void plank(V a,V b,float w,float d,C c,Finish kind=alu){
 rod(a,b,w,d,finish(c,kind),mat);
}
void led(V p,V span,V cross,C c=0xffdcad){plane(p,span,cross,c,luminous);}
void disk(V p,float r,float h,C c,Finish kind,int n=16){
 cyl(p,r,h,finish(c,kind),n,mat);
}
void pot(V base,float h,float radius,C col){
 tube(base+Y*.006f,base+Y*(.77f*h),radius*.591f,radius,finish(col,stone),18,mat,true);
 tube(base+Y*(.77f*h),base+Y*h,radius,radius*.921f,finish(col,stone),18,mat,false);
 disk(base+Y*(h-.003f),radius*.89f,.007f,0x382b28,matt);
 disk(base+Y*(h*.89f),radius*.977f,.016f*h,0xcbbb85,brass);
}
// In einer Ebene geknickte Blätter haben eine helle und eine dunkle Hälfte.
void leaf(V a,V b,V v,V width,C front){
 // Der Blattrand ist nahe dem Ansatz schmaler als an der Spitze. Die
 // Mittelrippe ist gefaltet. Vorder- und Rückseite haben eigene Normalen.
 constexpr int steps=9;
 auto &s=(*mesh)[mat];
 for(int face:{-1,1})for(int half:{-1,1}){
  int base=int(s.verts.size());
  for(int j=0;j<=steps;j++){
   float t=float(j)/steps;
   V mid=a+(b-a)*t+v*(4*t*(1-t));
   float r=std::pow(max(0.f,sin(pi*t)),.802f)*(.669f+t*.593f);
   float crinkle=.035f*sin(t*19.f+a.z*16.f);
   V side=width*(r*half);
   V dip=Y*(width.length()*r*(.352f+crinkle));
   V tip=mid+side-dip;
   V axis=(b-a)+v*(4.f-8.f*t);
   V normal=axis.cross(width).unit();
   V n=(axis.cross(half>0?side-dip:dip-side)).unit();
   if(n.length()<.5f)n=normal;
   n=n*float(face);
   C tone=finish(front*(half>0?.916f:1.04f)*(face>0?1.f:.727f)*(.842f+.233f*t),plant);
   s.add(mid,n,tone,{.5f,1-t});s.add(tip,n,tone*.898f,{half>0?1.f:.0f,1-t});
   if(j==0)continue;
   int i=base+(j-1)*2;
   if(half==face)s.indices.insert(s.indices.end(),{i,i+3,i+2,i,i+1,i+3});
   else s.indices.insert(s.indices.end(),{i,i+2,i+3,i,i+3,i+1});
  }
 }
}
void planting(V p,float size,int count,float yaw,bool flowering=false){
 float h=size*.341f,r=size*.154f;
 pot(p,h,r,0xf2e5d6);
 for(int j=0;j<count;j++){
  float t=(j+.27f)/count;
  float a=yaw+2.39996323f*j;
  V f=V(sin(a),0,cos(a)),u=Y.cross(f);
  float diam=.128f+.178f*t;
  float end=.948f-.622f*t+sin(j*3.1f)*.117f;
  V base=p+Y*h+f*(.041f*size),stalk=base+(Y*.185f+f*.023f)*size*(1.f-t);
  V tip=p+(Y*end+f*diam)*size;
  if((stalk-base).length()>.01f)tube(base,stalk,size*.003,size*.0022,finish(0x56722e,plant),5,mat,false);
  C green=C(0x234e35).mix(C(0x78914b),.384f+.381f*sin(4.f*j));
  leaf(stalk,tip,(Y*(.029f+.153f*t)+f*.065f)*size,(u*.048f+Y*.021f*sin(j*9.f))*size,green);
 }
 if(!flowering)return;
 for(int j=0;j<7;j++){
  float a=yaw+2.39996323f*j;
  V u=V(sin(a),0,cos(a)),f=Y.cross(u);
  V base=p+Y*h,end=p+(Y*(.896f+.047f*sin(j*4.44f))+u*(.155f+.076f*cos(j*1.711f)))*size;
  tube(base,end,.003,.0019,finish(0x739157,plant),6,mat,false);
  for(int i=0;i<5;i++){
   float b=tau*i/5;
   V dir=u*cos(b)+f*sin(b);
   ball(end+dir*size*.034f+Y*.004,{.015,.009,.012},finish(j%3==0?C(0xeaba80):C(0xfaf0d4),plaster),5,3,mat);
  }
  ball(end+Y*.008,{.009,.008,.009},finish(0xbd8242,brass),6,4,mat);
 }
}
// Die Umrisse der arabischen und deutschen Schrift sowie die Polstermöbel
// stammen aus der mitgelieferten Blender-Werkstatt.
void atelier(){
 struct Point{V p,n;uint32_t attr;};
 static_assert(sizeof(Point)==28);
 std::ifstream in("Werkstatt/Foyer.nord",std::ios::binary);
 uint32_t version=0,n=0,m=0;
 auto read=[&](void* p,size_t bytes){if(!in.read((char*)p,bytes))throw std::runtime_error("Werkstatt/Foyer.nord fehlt oder ist unvollständig");};
 read(&version,4);read(&n,4);read(&m,4);
 if(version!=0x534e4631||n>250000||m>1000000||n<1000||m%3)throw std::runtime_error("Falsches Foyermodell");
 vector<Point> points(n);
 vector<uint32_t> faces(m);
 read(points.data(),n*sizeof(Point));read(faces.data(),m*4);
 auto &s=(*mesh)[mat];
 int offset=int(s.verts.size());
 for(auto &e:points){
  V p=e.p;V a{abs(e.n.x),abs(e.n.y),abs(e.n.z)};
  float scale=(e.attr>>24)==leather?.486f:1.434f;
  float u=a.x>a.z?-p.z:p.x,v=a.y>max(a.x,a.z)?p.z:-p.y;
  C c=finish(C(int(e.attr&0xffffff)),Finish(e.attr>>24));
  s.add(p,e.n,c,{u/scale,v/scale});
 }
 for(auto j:faces){
  if(j>=n)throw std::runtime_error("Fehler im Möbelindex");
  s.indices.push_back(offset+j);
 }
 std::cout<<"Ausstattung aus Blender "<<n<<" Punkte, "<<m/3<<" Dreiecke\n";
}
void architecture(){
 // Die Fensterfront liegt bei Z=0, die Wand zur Raumrückseite bei -6.
 // Der glatte Gang in der Mitte bleibt bis zum Rand des Tresens frei.
 plane({8.15,.0251,-3},X*12.69,-Z*5.994,0xf6f0e2,stone,38.f,1.77f);
 plane({8.15,3.54,-3},X*12.7,Z*6.02,0xfff8ea,plaster,26.f,3.08f);
 plane({8.15,1.79,-5.968},X*12.698,Y*3.554,0xfff7e8,plaster,30.f,2.4f);
 for(int j:{-1,1}){
  float x=j<0?1.83:14.465;
  plane({x,1.78,-3},Z*(j*5.94f),Y*3.52,0xe6ddce,plaster,36.f,2.933f);
  block_at({x-j*.048f,.104,-3},.091,.161,5.935,graphite,alu);
  block_at({x-j*.093f,.184,-3},.016,.016,5.936,stripe,brass);
  float inset=x-j*.759f;
  plane({inset,.0279,-3},X*.186,-Z*4.951,dark,basalt);
  plane({inset-j*.132,.028,-3},X*.029,-Z*4.949,stripe,brass);
  float z=j<0?-5.475f:-.525f;
  plane({8.147,.0283,z},X*11.31,-Z*.178,dark,basalt);
  plane({8.147,.0287,z-j*.129f},X*11.012,-Z*.026,stripe,brass);
 }
 block_at({8.15,.094,-5.925},12.58,.14,.104,0x444946,alu);
 // Ein Holzrahmen fasst den seitlich gefugten Naturstein. Hinter der
 // Platte sitzt eine zurückgesetzte Leuchtfuge.
 block_at({7.,1.77,-5.921},9.375,3.48,.076,cocoa,timber,2.84);
 for(int j:{-1,1}){
  for(int i=0;i<11;i++){
   float x=7.f+j*(3.312f+i*.126f);
   float k=.873f+.067f*cos(19.2f*i);
   block_at({x,1.776,-5.827},.091,3.431,.116,oak*k,timber,1.717,.96f);
  }
  block_at({7.f+j*3.235f,1.845,-5.825},.022,3.2,.068,stripe,brass);
  led({7.f+j*3.202f,1.85,-5.822},X*.025,Y*3.178);
 }
 for(float y:{.272f,3.438f}){
  block_at({7.f,y,-5.827},6.445,.029,.064,stripe,brass);
  led({7.f,y+(y>1?-.036f:.036f),-5.828},X*6.37,Y*.028);
 }
 block_at({7.,1.852,-5.839},6.294,3.073,.099,0x1e3330,basalt);
 plane({7.,1.852,-5.786},X*6.294,Y*3.073,0x17463f,basalt,111.f,3.13);
 // Ein kleinerer Flügel rechts führt in einen fiktiven Besprechungsraum.
 block_at({12.946,1.29,-5.911},1.582,2.598,.115,graphite,alu);
 block_at({12.946,1.27,-5.848},1.447,2.517,.038,walnut,timber,1.9);
 for(float x:{12.294f,13.592f})block_at({x,1.273,-5.822},.013,2.497,.013,stripe,brass);
 block_at({12.947,1.646,-5.792},.618,.276,.028,stripe,brass);
 sheet({12.947,1.646,-5.775},X*.591,Y*.251,9);
 block_at({12.402,1.122,-5.77},.062,.279,.072,0xa9a292,alu);
 plank({12.399,1.165,-5.704},{12.602,1.165,-5.704},.031,.02,stripe,brass);
 block_at({12.421,1.162,-5.742},.03,.026,.097,stripe,brass);
 // Deckenbänder in vier Teilen. Die Lichtquelle liegt vor der Blende.
 for(int i:{-1,1}){
  float z=i<0?-5.674:-.307;
  block_at({8.151,3.439,z},12.65,.18,.638,pale,plaster);
  led({8.151,3.377,z-i*.323f},X*(-i*12.504f),Y*.037);
  block_at({i<0?2.135f:14.13f,3.439,-3.},.628,.18,4.846,pale,plaster);
  led({i<0?2.452f:13.807f,3.373,-3.},Z*(4.84f*i),Y*.038);
 }
 for(int j=0;j<2;j++)for(int i=0;i<6;i++){
  V p={3.016f+i*2.016f,3.503f,-1.286f-j*2.963f};
  disk(p,.119,.052,0x7d8171,alu,16);
  disk(p-Y*.027,.098,.006,graphite,alu,16);
  disk(p-Y*.032,.079,.006,0xffe6c6,luminous,16);
  lights.push_back({p-Y*.045,-Y,2.12f,2.29f,.113f});
 }
 for(float x:{4.91f,7.f,9.09f}){
  V p{x,3.469,-5.117};
  disk(p,.077,.124,0x4c4940,alu);
  V d=V(.0,-1.,-.66).unit();
  tube(p+d*.016f,p+d*.119f,.077,.081,finish(graphite,alu),12,mat);
  tube(p+d*.12f,p+d*.124f,.066,.062,finish(0xffedc3,luminous),12,mat);
  lights.push_back({p+d*.144f,d,1.732f,3.9f,.143f});
 }
 for(float x:{2.878f,11.337f}){
  block_at({x,3.522,-2.671},.284,.034,1.657,0xb7b5af,alu);
  for(int i=-3;i<=3;i++)plane({x+i*.032f,3.501,-2.67},X*.018,Z*1.611,graphite);
 }
 // Ansichten von innen. Sitzecke und Passepartout teilen dieselbe Blickachse.
 for(float z:{-1.79f,-3.02f,-4.25f}){
  block_at({14.408,1.993,z},.106,1.453,.906,stripe,brass);
  block_at({14.337,1.993,z},.047,1.399,.851,pale,plaster);
  sheet({14.311,2.001,z},Z*.703,Y*1.149,11,false,z< -3.4?C(0xe4dace):z< -2.5?C(0xd5eee4):white);
 }
 // Ein flächenbündiger Schmutzfang aus Rips am Eingang.
 plane({7.025,.032,-.911},X*2.914,-Z*1.623,0x252f35,woven,48.f,.47);
 for(float x:{5.559f,8.491f})plane({x,.033,-.911},X*.027,-Z*1.634,steel,alu);
 for(float z:{-1.732f,-.09f})plane({7.025,.033,z},X*2.956,-Z*.026,steel,alu);
}
constexpr float top=1.118f;
void counter(){
 // Sockel und Arbeitsplatte. Der rückseitige Arbeitsplatz ist 74 cm hoch.
 block(7,-3.72,5.579f,1.311f,top);
 block_at({7,.093,-3.733},5.364,.135,1.144,graphite,alu);
 block_at({7,.528,-3.33},5.434,.862,.365,walnut,timber,2.185);
 block_at({7,.736,-3.924},5.323,.061,.799,oak,timber,1.76f);
 plane({7,.7671,-3.924},X*5.321,-Z*.796,oak,timber,121.f,1.76f);
 block_at({7,1.002,-3.328},5.41,.138,.376,dark,basalt,1.829f);
 block_at({7,.169,-3.135},5.412,.041,.092,stripe,brass);
 for(float x:{4.278f,9.722f}){
  block_at({x,.57,-3.713},.128,1.089,1.193,pale,slab,1.921);
  block_at({x,.562,-3.101},.067,.996,.029,stripe,brass);
  block_at({x+(x<6?.436f:-.436f),.425,-3.926},.692,.646,.713,walnut,timber,1.488);
  for(int z=0;z<3;z++){
   V p=V(x+(x<6?.436f:-.436f),.231f+.191f*z,-4.294);
   block_at(p,.661,.184,.038,oak,timber,1.212);
   block_at(p-Z*.04,.238,.027,.059,stripe,brass);
  }
 }
 // Die Lichtkante sitzt unter der Platte und folgt der abgerundeten Ecke.
 Wachplatz::tray({7,top-.048,-3.37},5.639,.096,.618,.068,finish(pale,slab),mat,1.826,.011f);
 plane({7,top+.001,-3.37},X*5.536,-Z*.576,frost,slab,159.f,1.826f,.0f,.0f);
 block_at({7,.995,-3.136},5.478,.041,.11,stripe,brass);
 led({7,.957,-3.081},X*5.309,Y*.021,0xffcf82);
 for(int j=0;j<57;j++){
  float x=7+(j-28)*.0917f;
  block_at({x,.569,-3.115},.058,.746,.081,oak*(.932f+.101f*cos(47.52f*j)),timber,1.222,.898);
 }
 block_at({7,.563,-3.042},1.092,.469,.071,stripe,brass);
 block_at({7,.563,-3.001},1.063,.443,.022,0x13292d,matt);
 sheet({7,.564,-2.987},X*1.043,Y*.424,0);
 // Zwei dünne Messingstreifen im Holz markieren die Außenecken.
 for(float x:{4.565f,9.435f})block_at({x,.573,-3.069},.022,.76,.019,stripe,brass);
 for(float x:{4.8f,5.9f,7.f,8.1f,9.2f})
  lights.push_back({{x,.938,-3.054},V(.0,-1.,-.172).unit(),.075f,1.72f,.125f});
}
// Ausrichtung zur Mitarbeiterseite. Der Bildschirm hat eine eingesteckte
// Rückwand und sitzt auf dem tieferen Arbeitsbrett, nicht auf der Ablage.
void workstation(){
 float x=5.478f;
 V axis=X.yaw(.146f),out=Z.yaw(.146f),up=Y*.993f+out*.118f;
 V p={x,1.343,-3.789};
 Wachplatz::tray({x,.787,-3.909},.368,.036,.245,.031,finish(0x454a52,alu),mat);
 // Die Halterung läuft hinter dem Display bis zur Montageplatte.
 plank({x,.798,-3.861},{x,.93,-3.721},.096,.062,0x606773,alu);
 block_at({x,1.133,-3.710},.091,.461,.057,0x46494f,alu);
 block_at({x,1.337,-3.722},.109,.079,.086,graphite,alu);
 cuboid(p,axis*.729,up*.439,out*.054,finish(0x25292e,matt),mat);
 cuboid(p+out*.031,axis*.586,up*.324,out*.032,finish(0x33373b,matt),mat);
 cuboid(p+out*.049,axis*.168,up*.104,out*.027,finish(0x46474c,alu),mat);
 sheet(p+out*.051+up*.116,axis*.472,up*.044,12);
 sheet(p-out*.031+up*.006,-axis*.696,up*.398,1,true);
 plane(p+out*.065,axis*.071,up*.017,0xadb4b5,alu);
 block_at({x,.78,-4.157},.414,.024,.173,0x23252b);
 sheet({x,.793,-4.157},-X*.402,Z*.17,2);
 ball({x-.315f,.784,-4.145},{.035,.023,.052},finish(0x282e36,alu),9,5,mat);
 for(int i=0;i<8;i++){
  V a=V(x-.124,.766,-3.713),b=V(x-.102,1.283,-3.769);
  auto path=[&](float t){return a+(b-a)*t+V(-.036f*sin(pi*t),-.08f*sin(pi*t),+.085f*sin(pi*t));};
  tube(path(i*.125f),path((i+1)*.125f),.004,.004,finish(0x171d24,matt),5,mat,false);
 }
 // Tischtelefon mit Display, schräger Tastatur und Hörer.
 V center{x+.668f,.841,-4.068},slope=V(0,.35,.936);
 Wachplatz::tray(center-Y*.046,.258,.052,.215,.014,finish(0x191f22,matt),mat);
 cuboid(center,-X*.246,slope*.216,Y*.044,finish(0x303437,matt),mat);
 sheet(center+Y*.024-X*.028,-X*.146,slope*.208,4);
 for(float z:{-.077f,.077f})ball(center+slope*z+X*.082+Y*.051,{.032,.032,.039},finish(0x1e252a,matt),9,6,mat);
 plank(center+X*.082+Y*.062-slope*.076,center+X*.082+Y*.062+slope*.076,.029,.023,0x25282c,matt);
 // Dienstbuch und Stift an der Besucherseite.
 V book{6.967,top+.008f,-3.323};
 axis=X.yaw(.054f);out=Z.yaw(.054f);
 cuboid(book,axis*.486,Y*.013,out*.296,finish(0x22302f,leather),mat,.534);
 cuboid(book+Y*.012,axis*.457,Y*.016,out*.264,finish(0xece7df,plaster),mat);
 sheet(book+Y*.021,axis*.455,-out*.261,3);
 cuboid(book+Y*.0215,axis*.005,Y*.003,out*.272,finish(0x987d59,brass),mat);
 V pen=book+axis*.299+out*.025;
 disk(pen,.031,.017,graphite,alu);
 tube(pen,pen+Y*.083,.012,.008,finish(stripe,brass),12,mat);
 tube(pen+Y*.075,pen+Y*.188,.005,.006,finish(0x16212b,alu),9,mat);
 disk(pen+Y*.19,.006,.011,stripe,brass,9);
 block_at({6.139,top+.009,-3.271},.224,.013,.12,dark,leather);
 for(int i=0;i<2;i++)sheet({6.086f+.105f*i,top+.016f,-3.271},X*.092,-Z*.062,5);
 V note{8.247,top+.076f,-3.228};
 cuboid(note,X*.307,Y*.146,Z*.021,finish(0x857a5d,brass),mat);
 sheet(note+Z*.012,X*.298,Y*.136,10);
 block_at({8.247,top+.006,-3.228},.318,.011,.085,stripe,brass);
 planting({9.271,top+.0015,-3.365},.492f,10,.23f,true);
 V brochure{13.53,.511,-2.958};
 cuboid(brochure,X*.186,Y*.041,Z*.275,finish(0xe2ddd1,plaster),mat);
 sheet(brochure+Y*.022,Z*.267,X*.185,6);
}
void room(){
 part("foyer");
 architecture();
 counter();
 // Die neue Sitzgruppe behält die Stellfläche am rechten Fenster.
 block(13.661f,-2.973f,.983f,2.822f,1.04f);
 roundBlock(3.127f,-4.753f,.319f,1.925f);
 roundBlock(11.012f,-4.799f,.271f,1.649f);
 block(7.,-5.931f,9.529f,.273f,3.54f);
 block(12.942f,-5.922f,1.57f,.192f,2.6f);
 // Die seitlichen Innenverglasungen am Windfang sind von der Straße
 // unabhängig. Ihr tatsächlicher Abstand bleibt für Besucher frei.
 for(float x:{5.53f,8.5f})block(x,-.868f,.105f,1.739f,2.62f);
 part("foyernah");
 atelier();
 workstation();
 planting({3.127,.026,-4.753},2.17f,18,.61f);
 planting({11.012,.026,-4.799},1.87f,18,1.449f);
 // Am freien linken Wandstück hängt ein Rahmen mit farbigen Holzleisten.
 V frame{1.896,1.828,-2.936};
 block_at(frame,.109,1.675,1.28,stripe,brass);
 block_at(frame+X*.064,.032,1.607,1.223,pale,plaster);
 for(int i=0;i<9;i++){
  V p=frame+X*.098+Z*((i-4)*.117f)+Y*(.269f*sin(i*.619f));
  block_at(p,.052,.864f+.277f*cos(1.43f*i),.093,i%3==0?stripe:i%3==1?emerald:oak,i%3==0?brass:i%3==1?basalt:timber);
 }
}
}
#include "Lichtdecke.hpp"
namespace Foyer {
void build(){room();Bake::run();}
}
