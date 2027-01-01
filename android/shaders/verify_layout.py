"""Every buffer field in the finished SPIR-V must sit where Metal (and so the Swift side) puts it."""
import re,subprocess,sys,build
index,results,layouts,fails=None,None,None,None
def offsets(spv):
    d=subprocess.run(["spirv-dis","--no-color",spv],capture_output=True,text=True).stdout
    names,offs,strides={}, {}, {}
    for m in re.finditer(r'OpMemberName (%\S+) (\d+) "([^"]+)"',d): names[(m[1],int(m[2]))]=m[3]
    for m in re.finditer(r'OpMemberDecorate (%\S+) (\d+) Offset (\d+)',d): offs[(m[1],int(m[2]))]=int(m[3])
    for m in re.finditer(r'OpDecorate %_ptr_PhysicalStorageBuffer_(\w+) ArrayStride (\d+)',d): strides["%"+m[1]]=int(m[2])
    out={}
    for (t,i),n in names.items():
        if (t,i) in offs: out.setdefault(t,{})[n]=offs[(t,i)]
    return out,strides
def check(out,index,layouts):
    import os
    bad=0; seen=set(); count=0
    for e in index:
        o,st=offsets(os.path.join(out,e+".spv"))
        for t,f in o.items():
            n=re.sub(r"(_natural|_std430|_scalar|_c)?(_\d+)?$","",t[1:])
            for (src,s),l in layouts.items():
                if src==index[e]["file"] and (s==n or n.endswith("_"+s)) and set(l["fields"])<=set(f)|{"_"}:
                    for k,v in l["fields"].items():
                        count+=1
                        if f[k]!=v: bad+=1; print("MISMATCH",e,s,k,f[k],v)
                    if t in st and st[t]!=l["size"]: bad+=1; print("STRIDE",e,s,st[t],l["size"])
                    seen.add((src,s))
    print(f"{count} field offsets checked in {len(seen)} of {len(layouts)} structures, {bad} wrong"); return seen, bad
if __name__=="__main__":
    index,results,layouts,fails=build.main(sys.argv[1],sys.argv[2])
    seen,bad=check(sys.argv[2],index,layouts); print("not seen:",sorted(set(layouts)-seen)); sys.exit(bool(bad or fails))
