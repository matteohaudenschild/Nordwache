// Die drei Profile entsprechen dem geschnittenen Heckglas aus Blender.
// u und v sind Längen auf der abgewickelten Scheibe. Der Träger dreht
// sich darin, dann wird jeder Querschnitt auf das gewölbte Glas gelegt.
uniform float heckhub=0.;
float rueckglas(float x,float h,int art){
 float r=x*x;
 if(art==0)return 1.8775687+h*(-.9650789+h*(-1.0457532-h*3.5664079))+
    r*(-.1236769+h*(.1728767-h*1.6849593)+r*.0183581);
 if(art==1)return 2.1072089+h*(-.1360053+h*(-.0168278-h*.1004509))+
    r*(-.0900370+h*(.0214679+h*.2148795)+r*.1692111);
 return 2.0562762+h*(-.4183987+h*(-.3033848+h*.5888768))+
    r*(-.0880777+h*(.1035310+h*.0543149)+r*.1095256);
}
void rueckarm(inout vec3 p,inout vec3 n,vec2 origin,int art){
 float c=cos(heckhub),s=sin(heckhub);
 vec2 q=mat2(vec2(c,s),vec2(-s,c))*origin;
 vec3 g=art==0?vec3(.721173,-.337501,-.069851):
     (art==1?vec3(.990892,-.001997,-.015067):vec3(.923610,-.103110,.190642));
 float h0=origin.y*(g.x+origin.y*(g.y+origin.y*g.z));
 float h=q.y*(g.x+q.y*(g.y+q.y*g.z));
 p.z+=rueckglas(q.x,h,art)-rueckglas(origin.x,h0,art);
 p.xy+=vec2(origin.x-q.x,h-h0);
 vec3 axis=vec3(0.,-sqrt(1.-g.x*g.x),-g.x);
 n=n*c+cross(axis,n)*s+axis*(dot(axis,n)*(1.-c));
}
