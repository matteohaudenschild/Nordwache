"""Nach dem Import die gespeicherte Karte und die Maßwerte erneut prüfen."""
from pathlib import Path
import json,hashlib,struct,unreal as u
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
u.log('REVIER_TEST_START')
assert level.load_level('/Game/Start')
parts={a.get_actor_label():a for a in actors.get_all_level_actors() if a.get_actor_label().startswith('R21 ')}
assert {'R21 Kamera','R21 Studio','R21 Sicherheit Nord','R21 Start','R21 Licht 1','R21 Licht 2'}<=parts.keys()
actor=parts['R21 Sicherheit Nord']
mesh=actor.get_component_by_class(u.StaticMeshComponent).get_editor_property('static_mesh')
system=u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
assert system and mesh
data=json.loads((root/'Fahrzeug.json').read_text(encoding='utf-8'))
assert data['modell']==mesh.get_path_name()
assert data['quelldatei']==hashlib.sha256((root/'Modelle'/'Revier21.glb').read_bytes()).hexdigest()
assert data['dreiecke']==mesh.get_num_triangles(0) and data['dreiecke']>30000
assert data['ecken']==system.get_number_verts(mesh,0)
assert len(mesh.get_editor_property('static_materials'))==len(data['materialien'])
# Das Außenmaß schließt die ausgeklappten Spiegel ein. Breite und
# Wagenkasten unabhängig aus den Koordinaten der Blender-Datei bestimmen.
glb=(root/'Modelle'/'Revier21.glb').read_bytes()
magic,version,size,length,tag=struct.unpack_from('<4sIIII',glb)
assert magic==b'glTF' and version==2 and size==len(glb) and tag==0x4e4f534a
doc=json.loads(glb[20:20+length])
assert len(doc['nodes'])==len(doc['meshes'])==1 and doc['nodes'][0].get('mesh')==0
assert not {'scale','matrix','translation','rotation'}.intersection(doc['nodes'][0])
def extrema(ignore_mirrors):
    low=[1.e9]*3
    high=[-1.e9]*3
    for part in doc['meshes'][0]['primitives']:
        title=doc['materials'][part['material']]['name']
        if ignore_mirrors and title.startswith('Spiegel'):continue
        pos=doc['accessors'][part['attributes']['POSITION']]
        assert pos['type']=='VEC3' and pos['componentType']==5126
        buf=doc['bufferViews'][pos['bufferView']]
        ix=28+length+buf.get('byteOffset',0)+pos.get('byteOffset',0)
        step=buf.get('byteStride',12)
        for offset in range(ix,ix+pos['count']*step,step):
            xyz=struct.unpack_from('<fff',glb,offset)
            for i,v in enumerate(xyz):
                if v<low[i]:low[i]=v
                if v>high[i]:high[i]=v
    return [100*(high[j]-low[j]) for j in (0,2,1)]
expanded=extrema(False)
body=extrema(True)
loaded=mesh.get_bounds().box_extent
from_editor=[2*loaded.x,2*loaded.y,2*loaded.z]
assert 177<body[0]<187 and 407<expanded[1]<418 and 144<expanded[2]<151
assert 24<expanded[0]-body[0]<37
for dims in [data['masse_cm'],from_editor]:
    assert max(abs(ref-val) for ref,val in zip(expanded,dims))<.035,(expanded,dims)
data['karosserie_cm']=body
data['abgleich_cm']=expanded
u.log('REVIER_ABGLEICH '+str([body,expanded,from_editor]))
def collision_count():
    boxes=system.get_simple_collision_count(mesh)
    hulls=system.get_convex_collision_count(mesh) if hasattr(system,'get_convex_collision_count') else 0
    u.log('REVIER_COLLIDERS '+str([boxes,hulls]))
    return boxes+hulls
if collision_count()<1:
    system.add_simple_collisions(mesh,u.ScriptingCollisionShapeType.BOX)
    u.EditorAssetLibrary.save_loaded_asset(mesh,False)
data['kollision']=collision_count()
assert data['kollision']>=1
if hasattr(system,'get_convex_collision_count') and hasattr(system,'set_convex_decomposition_collisions'):
    data['konvex']=system.get_convex_collision_count(mesh)
    assert 4<=data['konvex']<=18,data['konvex']
data['aufbau']=sorted(list(parts))
(root/'Fahrzeug.json').write_text(json.dumps(data,indent=2,ensure_ascii=False),encoding='utf-8')
u.log('REVIER_TEST_OK '+str(data['dreiecke'])+' triangles '+str(data['kollision'])+' collision shapes')
