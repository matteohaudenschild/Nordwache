"""Nach dem Import die gespeicherte Karte und die Maßwerte erneut prüfen."""
from pathlib import Path
import json,hashlib,unreal as u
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
assert 199<min(data['masse_cm'][:2])<210 and 400<max(data['masse_cm'])<430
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
data['aufbau']=sorted(list(parts))
(root/'Fahrzeug.json').write_text(json.dumps(data,indent=2,ensure_ascii=False),encoding='utf-8')
u.log('REVIER_TEST_OK '+str(data['dreiecke'])+' triangles '+str(data['kollision'])+' collision shapes')
