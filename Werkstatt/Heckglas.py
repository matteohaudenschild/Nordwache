"""Lackierung, Spiegelkammern und Schutzglas der hinteren Leuchten."""
import numpy as np
from Tueren import pieces

BOUNDS=[
    (.470,.882,.398,.142),(.504,.831,.348,.146),(.504,.856,.352,.141),
    (.470,.944,.394,.179),(.826,.652,.118,.709)]


def normal(u):
    return u/np.maximum(np.linalg.norm(u,axis=-1,keepdims=True),1.e-9)


def surface_ids(mesh,point,indices):
    # Die beiden Flächen auf der Schulter des Kompaktwagens gehen in
    # die C-Säule über. Dort ist Blech und kein Teil des Lampentopfs.
    use=np.zeros(len(indices),bool)
    xyz=point.reshape(-1,3,3)
    paint=-1
    for j,m in enumerate(mesh.materials):
        tag=m.name.replace('_body','').split('.')[0]
        if tag=='paint':paint=j
        if tag not in ('trim_gloss','lamp_red'):continue
        region=np.flatnonzero(indices==j)
        if not len(region):continue
        for group in pieces(xyz[region]):
            ids=region[group]
            p=xyz[ids]
            left=np.abs(p[:,:,0])
            if (left.min()>.486 and left.max()<.68 and p[:,:,1].min()>1.009
                and p[:,:,1].max()<1.044 and p[:,:,2].min()>1.746
                and p[:,:,2].max()<1.946):
                use[ids]=True
    if not use.any():return
    assert paint>=0 and 160<=use.sum()<460,(paint,use.sum())
    print('SCHULTER',mesh.name,use.sum())
    indices[use]=paint
    mesh.polygons.foreach_set('material_index',indices)


def region(q,i):
    pos=q[:,:,:3].mean(axis=1)
    x,y,z=pos.T
    tag=np.rint(q[:,0,12])
    use=(tag==6)|(tag==7)
    if i==4:use|=(tag==8)|(tag==4)
    left,bottom,w,h=BOUNDS[i]
    return (use&(abs(x)>left-.004)&(y>bottom-.006)&(y<bottom+h+.008)
        &(z>[1.845,1.976,1.868,1.913,2.214][i]))


def mapping(points,i):
    left,bottom,w,h=BOUNDS[i]
    u=(abs(points[:,0])-left)/w
    v=1.-(points[:,1]-bottom)/h
    return np.column_stack((u,v) if i!=4 else (v,u))


def studio(mesh,points,indices,tex,art):
    # Eine einzige zweite UV-Ebene trägt Folierung und die Prismen,
    # auch nach dem Zusammenfassen der Teile für den UE-Import.
    import bpy
    mask=np.zeros(len(indices),bool)
    for i,mat in enumerate(mesh.materials):
        if mat.name.replace('_body','').split('.')[0] in ('lamp_red','light_rear'):mask|=(indices==i)
    x,y,z=points.reshape(-1,3,3).mean(axis=1).T
    mask&=(np.abs(x)>.466)&(y>.876)&(y<1.032)&(z>1.845)
    if not mask.any():return
    sky=bpy.data.materials.new(name='Prismen der Schlussleuchte')
    sky.use_nodes=True
    nd=sky.node_tree.nodes
    surface=nd.get('Principled BSDF')
    img=nd.new('ShaderNodeTexImage')
    img.image=bpy.data.images.load(str(art/'optik.png'),check_existing=True)
    uv=nd.new('ShaderNodeUVMap')
    uv.uv_map="Dienstlack"
    sky.node_tree.links.new(uv.outputs[0],img.inputs[0])
    sky.node_tree.links.new(img.outputs[0],surface.inputs['Base Color'])
    surface.inputs['Metallic'].default_value=.21
    surface.inputs['Roughness'].default_value=.174
    if 'Coat Weight' in surface.inputs:surface.inputs['Coat Weight'].default_value=.89
    mesh.materials.append(sky)
    indices[mask]=len(mesh.materials)-1
    mesh.polygons.foreach_set('material_index',indices)
    sel=np.repeat(mask,3)
    st=np.clip(mapping(points[sel],0),[.006,.019],[.994,.981])
    tex[sel]=np.column_stack((.5*st[:,0],.125*(1.-st[:,1])))


def instrument(mesh,points,indices):
    # Das Gehäuse der Anzeige darf im Arbeitsmodell nicht mehr das
    # Material der Chromleiste am Armaturenbrett tragen.
    import bpy
    q=points.reshape(-1,3,3)
    mask=np.zeros(len(indices),bool)
    for j,mat in enumerate(mesh.materials):
        if mat.name.replace('_body','').split('.')[0] not in ('chrome','reflector'):continue
        region=np.flatnonzero(indices==j)
        if not len(region):continue
        for group in pieces(q[region]):
            ids=region[group]
            p=q[ids]
            a=p.min((0,1))
            b=p.max((0,1))
            if a[1]>.8 and b[1]-a[1]>.14 and .27<b[0]-a[0]<.319:mask[ids]=True
    assert mask.any()
    backing=bpy.data.materials.new(name='Gehäuse der Anzeige')
    backing.use_nodes=True
    surface=backing.node_tree.nodes.get('Principled BSDF')
    surface.inputs['Base Color'].default_value=(.011,.016,.022,1.)
    surface.inputs['Roughness'].default_value=.569
    mesh.materials.append(backing)
    indices[mask]=len(mesh.materials)-1
    mesh.polygons.foreach_set('material_index',indices)


def build(parts,glass,index):
    # Die Außenkontur stammt vom Reflektor. Nur nach außen weisende
    # Dreiecke belegen. Die Limousine hat zusätzlich eine innere Kammer.
    q=np.concatenate(parts).reshape(-1,3,14)
    use=region(q,index)
    back=q[use].copy()
    center=back[:,:,:3].mean(1)
    toward=normal(np.column_stack([.421*np.sign(center[:,0]),.043+center[:,1]*.0,np.ones(len(center))]))
    geom=np.cross(back[:,1,:3]-back[:,0,:3],back[:,2,:3]-back[:,0,:3])
    outward=(normal(geom)*toward).sum(1)>.021
    if index==2:outward&=back[:,0,6]>.583
    shell=back[outward].reshape(-1,14)
    assert len(shell)>84,(index,len(shell))
    uv=mapping(shell,index)
    v=uv-.5
    bulge=np.maximum(0.,1.-np.sum((v*1.52)**2,axis=1))
    # Konstante Grundstärke auch außen am Rand. Die Rippen innen
    # erhalten ihr Relief aus der separaten Lichtleiterkarte.
    p=shell[:,:3]
    side=np.sign(p[:,0])
    d=normal(np.column_stack([.523*side,.0*side+.087,.0*side+1.]))
    normals=normal(shell[:,3:6])
    w=v if index!=4 else v[:,[1,0]]
    tilt=np.column_stack([side*w[:,0],-w[:,1],.0*side])
    if index==4:tilt[:,1]*=.29
    shell[:,3:6]=normal(normals*.691+.309*d+.166*tilt)
    shell[:,:3]+=d*(.00183+.00217*bulge[:,None])
    shell[:,6:9]=np.array([.524,.083,.073])
    shell[:,9]=1.
    shell[:,10:12]=uv
    shell[:,12]=31.
    shell[:,13]=-3.
    print("HECKGLAS",index,len(shell)//3)
    glass.append(shell)
