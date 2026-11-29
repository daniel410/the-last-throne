"""Build one shared Lobby/Battle Place file from a committed tree, verifying every referenced LFS input."""
from pathlib import Path
import argparse,hashlib,io,json,re,subprocess,tarfile,tempfile
ROOT=Path(__file__).resolve().parents[1]
def git(*args,stdin=None):return subprocess.check_output(['git',*args],cwd=ROOT,input=stdin)
def sha(data):return hashlib.sha256(data).hexdigest()
p=argparse.ArgumentParser();p.add_argument('--source',default='HEAD');p.add_argument('--record',type=Path,required=True);args=p.parse_args()
commit=git('rev-parse',args.source).decode().strip();version=git('show',commit+':VERSION').decode().strip()
assert re.fullmatch(r'\d+\.\d+\.\d+',version)
projects={'Game':json.loads(git('show',commit+':default.project.json'))}
inputs={'VERSION','default.project.json'}
def collect(value):
 if isinstance(value,dict):
  for k,v in value.items():
   if k=='$path':inputs.add(v)
   else:collect(v)
 elif isinstance(value,list):
  for v in value:collect(v)
for value in projects.values():collect(value)
freeze=Path(tempfile.mkdtemp(prefix='tlt-game-freeze-'+commit[:8]+'-'))
archive=git('archive',commit,'--',*sorted(inputs))
with tarfile.open(fileobj=io.BytesIO(archive))as tar:tar.extractall(freeze,filter='data')
# Read the LFS metadata from the committed tree. The archive may already
# contain hydrated bytes, depending on the local Git LFS filter configuration.
files=tuple(git('ls-tree','-r','--name-only','-z',commit,'--',*sorted(inputs)).split(b'\0')[:-1])
attributes=git('check-attr','--source',commit,'--stdin','-z','filter',stdin=b'\0'.join(files)+b'\0')
records=attributes.split(b'\0')[:-1]
lfs=[]
for raw_path,_,value in zip(records[::3],records[1::3],records[2::3],strict=True):
 if value!=b'lfs':continue
 relative=raw_path.decode()
 pointer=git('show',commit+':'+relative)
 oid=re.search(rb'^oid sha256:([a-f0-9]{64})$',pointer,re.M)
 size=re.search(rb'^size ([0-9]+)$',pointer,re.M)
 if not pointer.startswith(b'version https://git-lfs.github.com/spec/v1\n') or not oid or not size:
  raise ValueError(f'Invalid committed LFS pointer: {relative}')
 expected=oid[1].decode()
 path=freeze/relative
 content=path.read_bytes()
 pointer_only=content==pointer
 if pointer_only:
  content=git('lfs','smudge','--',relative,stdin=pointer)
 if len(content)!=int(size[1]) or sha(content)!=expected:
  raise ValueError(f'LFS content differs from {expected}: {relative}')
 if pointer_only:path.write_bytes(content)
 lfs.append({'path':relative,'sha256':expected})
out=ROOT/'builds'/version;out.mkdir(parents=True,exist_ok=True)
record={'version':version,'sourceCommit':commit,'freeze':str(freeze),'lfsVerified':lfs,'published':False,'releaseTag':None,'outputs':[]}
for role,project in [('Game','default.project.json')]:
 target=out/f'TheLastThrone-{version}.rbxlx';assert not target.exists(),'Never overwrite a used build version'
 command=['rojo','build',str(freeze/project),'-o',str(target)]
 result=subprocess.run(command,capture_output=True,text=True)
 row={'role':role,'command':command,'status':'success'if result.returncode==0 else'failed','stdout':result.stdout,'stderr':result.stderr}
 if target.exists():row.update(path=str(target.relative_to(ROOT)),sha256=sha(target.read_bytes()),bytes=target.stat().st_size)
 record['outputs'].append(row);args.record.write_text(json.dumps(record,indent=2)+'\n')
 assert result.returncode==0,result.stderr
print(json.dumps({'version':version,'sourceCommit':commit,'outputs':[r['path']for r in record['outputs']]}))
