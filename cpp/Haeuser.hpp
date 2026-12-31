#pragma once
#include "Quartier.hpp"
namespace Berlin{
void building(V o,V h,float width,float depth,int levels,int style,int number,C tone,bool back=false,bool remote=false){
 V f=h.cross(Y);
 // 0 Altbau mit Stuck, 1 Klinkerhof, 2 Glas mit Lisenen, 3 Kalkstein, 4 Putzvilla
 bool office=style==2,brick=style==1,classic=style==0||style==4;
 float pitch=office?3.72f:3.26f,high=levels*pitch+.226f;
 auto at=[&](float x,float y,float off){return o+h*x+Y*y+f*off;};
 auto rect=[&](float x,float y,float z,float a,float b,float d,C c,const string& m="base"){
  cuboid(at(x,y,z),h*a,Y*b,f*d,c,m,m=="klinker"?3.f:3.75f,.873);
 };
 auto band=[&](float x,float y,float z,float w,float ht,C c){
  panel(at(x,y,z),h*w,Y*ht,c);
 };
 string mat=brick?"klinker":office?"stein":style==3?"platte":"putz";
 C frame=classic?C(0xe4ddca):(brick?C(0x64666a):C(0x8e989c));
 V mid=at(0,0,-depth*.5);
 block(mid.x,mid.z,abs(h.x)*width+abs(f.x)*depth,abs(h.z)*width+abs(f.z)*depth,high);
 rect(0,high*.5,-depth*.5,width,high,depth,office?C(0x657480):tone,mat);
 rect(0,high+.11,-depth*.5,width+.333,.256,depth+.33,office?metal:frame*.798);
 if(!remote){
  band(0,.224,.022,width,.448,steel);
  if(classic){
   rect(0,3.47,.081,width,.213,.395,tone*1.064);
   rect(0,high-.36,.034,width,.182,.217,frame);
   if(style==0)rect(0,6.61,.043,width,.174,.26,frame*.96);
  }
  if(office||style==3){
   int count=max(1,int(roundf(width/(office?2.24f:3.17f))));
   for(int i=1;i<count;i++){
    float p=-width*.5f+width*i/count;
    rect(p,high*.49,.12,office?.081:.126,high*.98,.296,style==3?C(0xaca89e):C(0x84959d));
   }
  }
 }
 if(classic||brick){
  float rise=style==4?2.36f:1.858f;
  V a=at(-width*.5,high+.205,.12),b=a+h*width;
  V c=b-f*(depth+.24),d=a-f*(depth+.24);
  V top=(a+d)*.5+Y*rise+h*1.45f;
  V end=top+h*(width-2.9);
  C roof=brick||style==4?C(0x764944):C(0x48494b);
  quad(a,b,end,top,roof,"klinker",width/4,depth/7);
  quad(c,d,top,end,roof*.94,"klinker",width/4,depth/7);
  tri(a,top,d,roof*.78);tri(b,c,end,roof*.799);
  if(!remote)for(int j:{-1,1}){
   rect(j*width*.341,high+rise*.74,-depth*.37,.91,rise+.32,.636,brick?C(0x905546):C(0xada297));
   rect(j*width*.341,high+rise*1.268+.144,-depth*.37,.992,.123,.731,0x514b49);
  }
 }else{
  rect(0,high+.82,-depth*.554,width*.738,1.574,depth*.62,C(0x96a0a4));
  if(!remote)for(int i=-1;i<2;i++){
   rect(i*2.7,high+2.031,-depth*.463,1.83,.849,1.51,0x818887);
   band(i*2.7,high+1.977,-depth*.463+.77,1.538,.412,coal);
  }
 }
 auto windows=[&](V edge,V axis,float span,int rows,bool front){
  V norm=axis.cross(Y);
  int n=max(1,int(roundf(span/(office?2.24f:brick?2.173f:3.17f))));
  float w=span/n;
  bool gallery=office&&number==6&&front;
  bool shop=front&&width>11&&(number%3!=0||gallery)&&!remote&&style!=4;
  string window=office?"glasbuero":"altglas";
  C trim=office?C(0x41545d):brick?C(0x383e41):frame;
  // Die Farbe codiert Scheibenmaß, Variation und Raumnummer. Alle 24
  // Räume teilen ein Material, auch die Auslagen und Türen im Erdgeschoss.
  auto pane=[&](V center,float a,float b,int room,float seed,bool door=false){
   panel(center,axis*a,Y*b,C(a*.2f,b*.2f,seed,float(room+32*int(door))/255.f),window);
  };
  auto reveal=[&](V mid,float a,float b,bool ground){
   float lip=office?.037f:.056f;
   float step=ground?.134f:.085f;
   V x=axis*(a*.5f),y=Y*(b*.5f);
   V u=x+axis*lip,v=y+Y*lip;
   V inner[4]={-x-y,x-y,x+y,-x+y};
   V outer[4]={-u-v,u-v,u+v,-u+v};
   V side=mid+norm*step;
   for(int i=0;i<4;i++){
    int q=(i+1)%4;
    quad(side+outer[i],side+outer[q],side+inner[q],side+inner[i],trim*(i==2?.91f:1.f));
    quad(side+inner[i],side+inner[q],mid+inner[q],mid+inner[i],trim*(i==2?.347f:i==0?.883f:.616f));
    quad(mid+outer[i]-norm*.061,mid+outer[q]-norm*.061,side+outer[q],side+outer[i],trim*.811);
   }
  };
  for(int j=0;j<rows;++j){
   for(int i=0;i<n;++i){
    float x=(i+.5f)*w-span*.5f;
    float ww=office?w-.106:(j==0?.799:.553)*w;
    float hh=office?pitch-.331:(j==0?2.361f:2.037f);
    bool door=front&&i==n/2&&j==0&&!remote;
    bool display=shop&&j==0;
    int variation=(i+number+(i>n/2))%2;
    int room=display?number%8+variation*8:16+(office||brick?4:0)+((number*41+i*23+j*7+i*j+int((axis.x+2*axis.z)*3)+8)%4);
    if(door){
     rect(x,1.382,.055,2.095,2.86,.133,0x252f35);
     pane(at(x,1.323,.128),1.79,2.59,shop?room:23,.46f,true);
     rect(x,1.331,.154,.049,2.59,.046,steel);
     rect(x,.112,.156,1.793,.152,.051,trim);
     for(float side:{-.153f,.153f}){
      V p=at(x+side,1.161,.249);
      rod(p-Y*.313,p+Y*.313,.027,.028,metal);
      for(float z:{-.24f,.24f})rod(p+Y*z,p+Y*z-norm*.115,.021,.022,metal);
     }
     rect(x,2.798,.536,2.826,.139,1.29,steel);
     if(!shop)band(x,2.712,.75,1.658,.06,0xffe6be);
     continue;
    }
    V p=edge+axis*x+norm*.058+Y*(.195+pitch*(.5+j));
    if(display){
     p.y=1.537f;
     ww=w-(office?.214f:.301f);
     hh=2.302f;
    }
    // Für neu verglaste Seitenwände keine Zufallswerte der übrigen Stadt verbrauchen.
    float rnd=(!front&&j==0)?float((27*i+number*41)%51)/51.f:(randomf(.692,1.24)-.692f)/.548f;
    if(front&&!remote&&classic&&j!=0){
     band(x,p.y,.031,ww+.234,hh+.234,frame*.953);
     band(x,p.y-.515*hh,.063,ww+.377,.121,frame*.86);
     if(j==1)band(x,p.y+.55*hh,.057,ww+.43,.158,frame);
    }
    pane(p,ww,hh,room,rnd);
    if(front&&!remote&&j<2)reveal(p,ww,hh,j==0);
    if(front&&!remote&&j==0&&!office){
     rect(x,p.y-hh*.5-.086,.125,ww+.201,.099,.321,trim*.91);
    }
    if(front&&!remote&&j>=1&&(i==1||i==n-2)&&style!=1&&style!=2&&number%2==1){
     rect(x,p.y-1.194,.539,w-.177,.176,1.26,frame*.884);
     rect(x,p.y-.679,1.075,w-.148,.902,.074,style==0?C(0x626568):C(0xb6b5aa));
     rect(x,p.y-.197,1.077,w-.09,.06,.122,metal);
     for(int s:{-1,1})rect(x+s*(w*.5-.129),p.y-.682,.515,.064,.912,1.071,steel);
     if(j==1&&i==1){
      rect(x,p.y-.231,1.149,w*.579,.217,.289,0x95513b);
      panel(at(x,p.y+.054,1.157),h*w*.884,Y*.712,C(0x788a3d),"laub");
     }
    }
   }
  }
  if(shop&&!gallery){
   int id=number%8;C trim[]={0x283e36,0x792e2a,0x134689,0xbc4b42,0x394751,0x5e7950,0x182b35,0x464445};
   if(number%2==0){
    V t=at(0,3.204,.171),a=t-h*width*.487,b=t+h*width*.487;
    V slope=f*1.409-Y*.418;
    quad(a+slope,b+slope,b,a,trim[id]);
    quad(a-Y*.019,b-Y*.019,b+slope-Y*.019,a+slope-Y*.019,trim[id]*.777f);
    for(int count=max(2,int(width/3.2f)),j=0;j<=count;j++){
     V p=a+(b-a)*(.012f+.976f*j/count)-Y*.051f;
     rod(p,p+slope,.039,.037,steel);
     rod(p-Y*.513,p+slope*.62f,.039,.038,metal);
    }
    rect(0,2.678,1.578,width*.974,.238,.024,trim[id]*.88f);
    rect(0,2.557,1.578,width*.976,.03,.046,trim[id].mix(milk,.31f));
    logo(at(0,2.683,1.606),h*3.47,.304,id);
   }else{
    rect(0,3.26,.307,width*.928,.762,.514,trim[id]);
    rect(0,2.881,.33,width*.929,.054,.525,steel);
    rect(0,3.644,.33,width*.93,.047,.541,trim[id].mix(milk,.31f));
    logo(at(0,3.262,.574),h*min(width*.769f,6.312f),.716,id);
   }
  }
 };
 windows(o,h,width,levels,true);
 if(!remote){
  windows(at(width*.5,0,-depth*.5),-f,depth,levels,false);
  windows(at(-width*.5,0,-depth*.5),f,depth,levels,false);
  if(back)windows(at(0,0,-depth),-h,width,levels,false);
 }
}
C palette(int style,int seed){
 static const C putze[]={0xd7c9b9,0xefe3cb,0xe6e1d8,0xe1c38f,0xe7dabe,0xcacbc1,0xedece1,0xdddfd6};
 if(style==1)return seed%2?C(0xfacfc3):C(0xe9dbcd);
 return putze[seed%8];
}
void zeile(V o,V h,float span,float depth,int style,int key,int count,bool inner=false,bool remote=false){
 float w=span/count;
 for(int i=0;i<count;i++){
  int s=(i&&style!=1&&style!=2)?int((i+style+key)%5):style;
  int level=4+(i+key)%3;
  if(s==4)level=3;
  if(s==2&&key%3==0)level=7;
  if(remote)level=5+key%4;
  V p=o+h*((i+.5)*w-span*.5)-h.cross(Y)*randomf(.164,.948);
  building(p,h,w-.171,depth,level,s,key+i,palette(s,key+i),inner,remote);
 }
}
}
