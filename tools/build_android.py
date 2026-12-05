#!/usr/bin/env python3
"""Build a test APK from the recovered project and the original campaign bridge."""
import argparse, hashlib, os, shutil, subprocess as sp, tempfile
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root=Path(__file__).resolve().parents[1]
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument("--godot",default="godot")
 p.add_argument("--build-tools",type=Path,required=True)
 p.add_argument("--keystore",type=Path,required=True)
 p.add_argument("--alias",required=True)
 p.add_argument("--out",type=Path,required=True)
 a=p.parse_args()
 bt=a.build_tools.resolve(strict=True); out=a.out.resolve()
 if out.exists() or out.suffix!=".apk":p.error("Provide a new output .apk path")
 if not os.environ.get("LAB_APK_STOREPASS"):p.error("Set LAB_APK_STOREPASS locally")
 def run(*cmd): sp.run([str(x) for x in cmd],check=True)
 android=root/"android-runtime"
 for row in (android/"SHA256SUMS").read_text().splitlines():
  sha,name=row.split()
  assert sha==hashlib.sha256((android/name).read_bytes()).hexdigest(),"runtime checksum"
 with tempfile.TemporaryDirectory(prefix="labyrinth-021-") as tmp:
  tmp=Path(tmp); game=tmp/"game"; shutil.copytree(root/"game",game,ignore=shutil.ignore_patterns(".godot"))
  engine=tmp/"engine.apk"; joined=tmp/"merged.apk"; aligned=tmp/"aligned.apk"
  run(a.godot,"--headless","--path",game,"--export-release","Android",engine)
  with ZipFile(engine) as base,ZipFile(joined,"w",ZIP_DEFLATED) as z:
   assert "classes.dex" in base.namelist() and "classes2.dex" not in base.namelist()
   for zi in base.infolist():
    if zi.filename.startswith("META-INF/") or zi.filename.startswith("assets/dexopt/"):continue
    z.writestr(zi,base.read(zi))
   for name in ("classes2.dex","classes3.dex"): z.write(android/name,name)
  out.parent.mkdir(parents=True,exist_ok=True)
  run(bt/"zipalign","-P","16","-f","4",joined,aligned)
  run(bt/"apksigner","sign","--ks",a.keystore.resolve(strict=True),"--ks-key-alias",a.alias,
      "--ks-pass","env:LAB_APK_STOREPASS","--out",out,aligned)
  run(bt/"apksigner","verify","--verbose",out)
 print("Test build:",out.name)
if __name__=="__main__":main()
