"""Statische Maß- und Materialstudie des Dienstwagens in Unreal Engine."""
from pathlib import Path
import math,json,hashlib
import unreal as u
root=Path(u.Paths.convert_relative_path_to_full(u.Paths.project_dir()))
src=root/'Modelle'/'Revier21.glb'
assets=u.AssetToolsHelpers.get_asset_tools()
library=u.EditorAssetLibrary
log=u.log
log("REVIER_START "+str(src))
assert src.is_file()
stamp=hashlib.sha256(src.read_bytes()).hexdigest()
dst='/Game/Fuhrpark_'+stamp[:12]
if not library.does_directory_exist(dst):
    task=u.AssetImportTask()
    for key,value in dict(filename=str(src),destination_path=dst,automated=True,replace_existing=False,save=True).items():
        task.set_editor_property(key,value)
    assets.import_asset_tasks([task])
def search():
    meshes=[]
    for path in library.list_assets(dst,recursive=True,include_folder=False):
        if 'Mesh' in path or 'Revier21' in path:
            entry=library.load_asset(path)
            if isinstance(entry,u.StaticMesh): meshes.append(entry)
    return meshes
models=search()
assert len(models)==1, len(models)
mesh=models[0]
log('REVIER_MODELL '+mesh.get_path_name())
system=u.get_editor_subsystem(u.StaticMeshEditorSubsystem)
nanite=mesh.get_editor_property('nanite_settings')
if nanite.get_editor_property("enabled"):
    nanite.set_editor_property("enabled",False)
    mesh.set_editor_property("nanite_settings",nanite)
bounds=mesh.get_bounds()
origin=bounds.origin
extent=bounds.box_extent
maße=[2*extent.x,2*extent.y,2*extent.z]
log('REVIER_MASSE '+str(maße))
assert 399<max(maße)<431 and 132<maße[2]<160
mat=[s.get_editor_property("material_interface") for s in mesh.get_editor_property("static_materials")]
log("REVIER_MATERIAL "+str(len(mat)))
assert len(mat)>=9 and not any(x is None for x in mat)
if system is None:
    try: system=u.StaticMeshEditorSubsystem()
    except Exception: pass
collision=-1
if system:
    def shapes():
        hulls=system.get_convex_collision_count(mesh) if hasattr(system,'get_convex_collision_count') else 0
        return system.get_simple_collision_count(mesh)+hulls
    # Mehrere konvexe Körper lassen die Bereiche vor der Windschutzscheibe
    # und über der Motorhaube frei. Nur in der frisch erzeugten Studie.
    if hasattr(system,'set_convex_decomposition_collisions'):
        ok=system.set_convex_decomposition_collisions(mesh,18,32,950000)
        log("REVIER_KONVEX "+str(ok))
    if shapes()<1:
        system.add_simple_collisions(mesh,u.ScriptingCollisionShapeType.NDOP26)
    collision=shapes()
log("REVIER_KOLLISION "+str(collision))
report=dict(quelldatei=stamp,modell=mesh.get_path_name(),masse_cm=maße,materialien=[x.get_name() for x in mat],kollision=collision,
            hoehe_cm=origin.z,zentrum_cm=[origin.x,origin.y,origin.z],
            ecken=system.get_number_verts(mesh,0) if system else 0,dreiecke=mesh.get_num_triangles(0))
(root/'Fahrzeug.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
library.save_loaded_asset(mesh,False)
actors=u.get_editor_subsystem(u.EditorActorSubsystem)
level=u.get_editor_subsystem(u.LevelEditorSubsystem)
if not library.does_asset_exist('/Game/Start'):
    assert level.new_level('/Game/Start')
else:
    assert level.load_level('/Game/Start')
    for actor in actors.get_all_level_actors():
        if actor.get_actor_label().startswith('R21 '): actors.destroy_actor(actor)
def spawn(kind,title,xyz,rotation=None):
    a=actors.spawn_actor_from_class(kind,u.Vector(*xyz),rotation or u.Rotator())
    assert a
    a.set_actor_label('R21 '+title)
    return a
def put(m,title,position):
    a=spawn(u.StaticMeshActor,title,position)
    a.get_component_by_class(u.StaticMeshComponent).set_static_mesh(m)
    return a
car=put(mesh,'Sicherheit Nord',(-origin.x,-origin.y,extent.z-origin.z+.2))
floor=put(library.load_asset('/Engine/BasicShapes/Cube.Cube'),'Studio',(0,0,-12))
floor.set_actor_scale3d(u.Vector(27,27,.24))
for nr,loc,intensity,temp in [(1,(-300,350,480),8.5,5540.),(2,(450,-350,300),3.1,7190.)]:
    v=u.MathLibrary.find_look_at_rotation(u.Vector(*loc),u.Vector(0,0,45))
    light=spawn(u.DirectionalLight,'Licht '+str(nr),loc,v)
    comp=light.get_component_by_class(u.DirectionalLightComponent)
    comp.set_editor_property('intensity',intensity)
    comp.set_editor_property('use_temperature',True)
    comp.set_editor_property('temperature',temp)
    comp.set_cast_shadows(nr==1)
loc=(409.,523.,156.)
rot=u.MathLibrary.find_look_at_rotation(u.Vector(*loc),u.Vector(0.,0.,74.))
cam=spawn(u.CameraActor,'Kamera',loc,rot)
cam.get_component_by_class(u.CameraComponent).set_editor_property('field_of_view',48.)
cam.set_editor_property('auto_activate_for_player',u.AutoReceiveInput.PLAYER0)
player=spawn(u.PlayerStart,'Start',(-465.,385.,160.),rot)
actors.set_selected_level_actors([])
editor=u.get_editor_subsystem(u.UnrealEditorSubsystem)
if editor:editor.set_level_viewport_camera_info(u.Vector(*loc),rot)
assert level.save_current_level()
library.save_directory(dst,False,True)
log('REVIER_STUDIO_OK')
