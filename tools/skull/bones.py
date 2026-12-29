# bones.py: the skull and the jaw of the Skull look as triangles, from the BodyParts3D model (CC BY 4.0).
import json,gzip,re,sys,numpy as np
from pathlib import Path
UP=['Ethmoid','Frontal bone','Left inferior nasal concha','Right inferior nasal concha','Left lacrimal bone','Right lacrimal bone','Left maxilla','Right maxilla','Left nasal bone','Right nasal bone','Left palatine bone','Right palatine bone','Left parietal bone','Right parietal bone','Left temporal bone','Right temporal bone','Left zygomatic bone','Right zygomatic bone','Occipital bone','Sphenoid bone','Vomer']
def load(model):
    m=Path(model); a=json.loads((m/'atlas.json').read_text()); ch={}
    def part(p):
        c=p['chunk']
        if c not in ch: ch[c]=gzip.decompress((m/a['chunks'][c]['gzip']).read_bytes())
        b=ch[c]; n=p['vertexCount']
        v=np.frombuffer(b,'<f4',n*3,p['positions']).reshape(-1,3).astype(float)
        nr=np.frombuffer(b,'<i2',n*3,p['normals']).reshape(-1,3)/32767. if p['indices']-p['normals']<n*12 else np.frombuffer(b,'<f4',n*3,p['normals']).reshape(-1,3)
        i=np.frombuffer(b,'<u4',p['indexCount'],p['indices']).astype(int)
        return v,nr,i.reshape(-1,3)
    def join(ps):
        V,N,F,T,o=[],[],[],[],0
        for p in ps:
            v,n,f=part(p); V.append(v);N.append(n);F.append(f+o);T.append(np.full(len(f),'tooth' in p['name']));o+=len(v)
        return np.concatenate(V),np.concatenate(N),np.concatenate(F),np.concatenate(T)
    P=a['parts']
    up=[p for p in P if p['name'] in UP or re.search(r'upper .*(tooth)$',p['name'])]
    lo=[p for p in P if p['name']=='Mandible' or re.search(r'lower .*(tooth)$',p['name'])]
    print(len(up),len(lo)); return join(up),join(lo)
if __name__=='__main__':
    for v,n,f,t in load(sys.argv[1]): print(v.min(0),v.max(0),f.max(),len(v),len(f),np.linalg.norm(n,axis=1)[:3])
