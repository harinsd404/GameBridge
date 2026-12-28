"""Assemble verified, unmodified Highball component archives for local offline setup."""
import concurrent.futures, hashlib, json, os, subprocess, sys, shutil
from pathlib import Path
from urllib.parse import urlsplit

def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream,'sha256').hexdigest()

def prepare(component):
    url=component['url']
    parts=urlsplit(url)
    name=parts.path.split('/')[-1]
    if parts.scheme!='https' or parts.hostname not in ('github.com','raw.githubusercontent.com') or name in ('','.','..'):
        raise ValueError('Unexpected Highball source')
    dest=target/name
    if not dest.exists() or digest(dest)!=component['sha256']:
        temp=target/(name+'.partial')
        subprocess.run(['curl','--proto','=https','--proto-redir','=https','-fsSL','--retry','2','--max-time','1200',url,'-o',temp],check=True)
        if digest(temp)!=component['sha256']:
            raise ValueError('Incorrect archive '+name)
        os.replace(temp,dest)
    if output is not None: shutil.copyfile(dest,output/name)
    print('verified',name,flush=True)

if __name__=='__main__':
    metadata, target=map(Path,sys.argv[1:3])
    output = Path(sys.argv[3]) if len(sys.argv) == 4 else None
    if digest(metadata)!='47e81d6fd3e5f594f2a805d39e5982817b60a9e19a7521f2b3c51dfbbe3f5cc8':
        raise ValueError('Highball r29 manifest required')
    target.mkdir(parents=True,exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        list(pool.map(prepare,json.loads(metadata.read_bytes())['components'].values()))
