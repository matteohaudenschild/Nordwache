// Konvertiert KTX2-Karten der mit gltfpack -noq -kn -km -ke entpackten Modelle.
const fs=require('node:fs'),z=require('node:zlib'),path=require('node:path');
const work=path.resolve(process.argv[2]||'.')
const dest=path.join(work,'Bauformen')
const basis=require(path.join(work,'basis_transcoder.js'))
fs.mkdirSync(dest,{recursive:true})
const be=n=>{const b=Buffer.alloc(4);b.writeUInt32BE(n);return b}
function block(s,data){let raw=Buffer.concat([Buffer.from(s),data]);return Buffer.concat([be(data.length),raw,be(z.crc32(raw))])}
function png(data,w,h){
 const color=Buffer.alloc((w*4+1)*h)
 for(let row=0; row<h; row++)data.copy(color,row*(w*4+1)+1,row*w*4,(row+1)*w*4);
 return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),block('IHDR',Buffer.concat([be(w),be(h),Buffer.from([8,6,0,0,0])])),block('IDAT',z.deflateSync(color,{level:3})),block('IEND',Buffer.alloc(0))])
}
(async()=>{
 const trans=await basis({wasmBinary:fs.readFileSync(path.join(work,'basis_transcoder.wasm'))})
 trans.initializeBasis()
 const dir=path.join(work,'Dekodiert')
 for(let nm of fs.readdirSync(dir).filter(n=>n.endsWith('.glb'))){
  const b=fs.readFileSync(path.join(dir,nm)),l=b.readUInt32LE(12),d=JSON.parse(b.toString('utf8',20,20+l)),seg=b.subarray(28+l)
  d.buffers[0].uri=nm.replace('.glb','.bin')
  fs.writeFileSync(path.join(dest,d.buffers[0].uri),seg)
  let count=0
  for(let img of d.images||[]){
   if(img.mimeType!='image/ktx2')continue
   const ref=d.bufferViews[img.bufferView],offset=ref.byteOffset||0;
   let file=new trans.KTX2File(new Uint8Array(seg.subarray(offset,offset+ref.byteLength)))
   const w=file.getWidth(),h=file.getHeight();
   if(w>4096||h>4096||w<=0||h<=0||!file.startTranscoding())throw Error('KTX2-Quelle '+nm)
   const buf=Buffer.alloc(w*h*4)
   if(!file.transcodeImage(buf,0,0,0,13,0,-1,-1))throw Error('Transcoder '+nm)
   file.close();file.delete()
   img.uri=nm.replace('.glb','_'+(count++)+'.png')
   fs.writeFileSync(path.join(dest,img.uri),png(buf,w,h))
   console.log(img.uri,img.name,w,h)
   delete img.bufferView; delete img.mimeType
  }
  for(const tex of d.textures||[]){
    if(tex.extensions?.KHR_texture_basisu){tex.source=tex.extensions.KHR_texture_basisu.source;delete tex.extensions.KHR_texture_basisu}
  }
  for(let name of ['extensionsRequired','extensionsUsed'])if(d[name])d[name]=d[name].filter(k=>k!=='KHR_texture_basisu')
  fs.writeFileSync(path.join(dest,nm.replace('.glb','.gltf')),JSON.stringify(d))
 }
})().catch(err=>{console.error(err.message);process.exit(1)})
