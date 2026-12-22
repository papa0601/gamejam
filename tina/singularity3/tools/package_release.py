"""배포 묶음 만들기: Windows와 Web으로 내보낸 뒤 실행한다.

크레딧과 라이선스(tools/release/*.txt)를 두 빌드에 넣고 zip을 만든다.
  singularity3_web_upload.zip            itch.io 웹(HTML)
  singularity3_windows.zip               itch.io Windows 다운로드
  fly-me-from-the-singularity/           Vercel 정적 사이트(폴더째 배포, 폴더 이름 = 프로젝트 이름)

사용: python tools/package_release.py <빌드 폴더(singularity3, singularity3_web이 있는 곳)>
"""
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

TOOLS = Path(__file__).parent
builds = Path(sys.argv[1])
win, web = builds / "singularity3", builds / "singularity3_web"

for folder in (win, web):
    for notice in (TOOLS / "release").glob("*.txt"):
        shutil.copy(notice, folder)

subprocess.run([sys.executable, str(TOOLS / "web_offline.py"), str(web)], check=True)

out = builds / "singularity3_windows.zip"
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for f in [win / "FlyMeFromTheSingularity.exe", win / "FlyMeFromTheSingularity.pck", *sorted(win.glob("*.txt"))]:
        z.write(f, f"FlyMeFromTheSingularity/{f.name}")
print(f"{out} {out.stat().st_size:,}")

site = builds / "fly-me-from-the-singularity"
site.mkdir(exist_ok=True) # .vercel(프로젝트 연결 정보)은 남겨 두고 게임 파일만 덮어쓴다
with zipfile.ZipFile(builds / "singularity3_web_upload.zip") as z:
    z.extractall(site)
print(f"{site} {sum(f.stat().st_size for f in site.iterdir() if f.is_file()):,}")
