// Das Scharnier liegt außerhalb der A-Säule. Die Radseite und die
// Neigung des Aufbaus ändern sich gemeinsam mit dem Türblatt.
// Für Lack und Fensterglas gilt dieselbe Bewegung um die Hochachse.
uniform vec2 angel=vec2(.879,-.735);
uniform vec4 tueren=vec4(0.);
void schwenken(inout vec3 p,inout vec3 n){
 bool rechts=p.x>.0;
 vec2 r=rechts?tueren.zw:tueren.xy;
 vec2 v=p.xz-vec2(rechts?angel.x:-angel.x,angel.y);
 p.xz+=r.x*v+r.y*vec2(v.y,-v.x);
 n.xz+=r.x*n.xz+r.y*vec2(n.z,-n.x);
}
