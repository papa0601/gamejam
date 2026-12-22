"""웹 빌드 후처리: index.html을 더블클릭(file://)해도 실행되게 한다.

브라우저는 file://에서 fetch를 막아 "Failed to fetch"가 난다. 그래서 필요한 파일을 gzip+base64로
index.offline.js에 담고, file://로 열었을 때만 그것을 읽어 fetch와 addModule에 넘긴다.
http(s)로 열면 index.offline.js를 받지 않고 원래대로 동작한다.
업로드용 zip(index.offline.js 제외)도 만든다. Web으로 내보낼 때마다 다시 실행한다.

사용: python tools/web_offline.py <웹 빌드 폴더>
"""
import base64
import gzip
import json
import sys
import zipfile
from pathlib import Path

FILES = ["index.wasm", "index.pck", "index.audio.worklet.js", "index.audio.position.worklet.js"]
MARK = "<!-- web_offline -->"
ENGINE_TAG = '<script src="index.js"></script>'

LOADER = MARK + """
		<script>
if (location.protocol === 'file:') {
	document.write('<script src="index.offline.js"><\\/script>');
}
		</script>
		<script>
if (window.OFFLINE_FILES) {
	(function () {
		const types = { wasm: 'application/wasm', js: 'text/javascript' };
		const nameOf = (url) => String(url && url.url ? url.url : url).split(/[?#]/)[0].split('/').pop();
		const unpack = (name) => {
			const raw = atob(window.OFFLINE_FILES[name]);
			const bytes = new Uint8Array(raw.length);
			for (let i = 0; i < raw.length; i++) {
				bytes[i] = raw.charCodeAt(i);
			}
			const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
			return new Response(stream, { headers: { 'Content-Type': types[name.split('.').pop()] || 'application/octet-stream' } });
		};
		const has = (name) => Object.prototype.hasOwnProperty.call(window.OFFLINE_FILES, name);
		const realFetch = window.fetch.bind(window);
		window.fetch = (url, init) => (has(nameOf(url)) ? Promise.resolve().then(() => unpack(nameOf(url))) : realFetch(url, init));
		if (window.AudioWorklet) {
			const realAdd = AudioWorklet.prototype.addModule;
			AudioWorklet.prototype.addModule = function (url, options) {
				if (!has(nameOf(url))) {
					return realAdd.call(this, url, options);
				}
				// file://에서는 blob: 모듈도 막히므로 data: 주소로 넘긴다
				return unpack(nameOf(url)).text().then((code) =>
					realAdd.call(this, 'data:text/javascript;charset=utf-8,' + encodeURIComponent(code), options));
			};
		}
	}());
}
		</script>
		"""


def main() -> None:
    folder = Path(sys.argv[1])
    page = folder / "index.html"
    html = page.read_text(encoding="utf-8")
    if MARK not in html:
        if html.count(ENGINE_TAG) != 1:
            sys.exit("index.html에서 엔진 스크립트 태그를 찾지 못했다")
        page.write_text(html.replace(ENGINE_TAG, LOADER + ENGINE_TAG), encoding="utf-8", newline="\n")

    packed = {n: base64.b64encode(gzip.compress((folder / n).read_bytes(), 9)).decode() for n in FILES}
    offline = folder / "index.offline.js"
    offline.write_text("window.OFFLINE_FILES = " + json.dumps(packed) + ";\n", encoding="ascii")

    upload = folder.with_name(folder.name + "_upload.zip")
    with zipfile.ZipFile(upload, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(folder.iterdir()):
            if f.is_file() and f != offline:
                z.write(f, f.name)
    print(f"{offline} {offline.stat().st_size:,}\n{upload} {upload.stat().st_size:,}")


if __name__ == "__main__":
    main()
