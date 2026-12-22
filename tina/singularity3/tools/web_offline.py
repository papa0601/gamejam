"""웹 빌드 후처리: index.html을 더블클릭(file://)해도 실행되게 한다.

브라우저는 file://에서 fetch를 막아 "Failed to fetch"가 난다. 그래서 필요한 파일을 gzip+base64로
index.offline.js에 담고, file://로 열었을 때만 그것을 읽어 fetch와 addModule에 넘긴다.
http(s)로 열면 index.offline.js를 받지 않고 원래대로 동작한다.
소리 버퍼가 빌 때 뚝 끊기는 잡음이 나지 않게 오디오 워클릿도 고친다(smooth_underruns).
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


def smooth_underruns(path: Path) -> None:
    """버퍼가 비면 마지막 소리를 약 2.7ms(128샘플) 동안 줄이고, 다시 차면 같은 길이로 키운다."""
    js = path.read_text(encoding="utf-8")
    if "this.starved" in js:
        return
    write = "GodotProcessor.write_output(output, this.output_buffer);"
    skip = "// this.port.postMessage('Output buffer has not enough frames! Skipping output frame.'); // Uncomment this line to debug output buffer."
    if js.count(write) != 1 or js.count(skip) != 1:
        sys.exit("오디오 워클릿 모양이 바뀌었다. smooth_underruns를 새 Godot에 맞게 고칠 것")
    js = js.replace(write, write + """
				for (const ch of output) {
					if (this.starved) {
						for (let i = 0; i < ch.length; i++) {
							ch[i] *= (i + 1) / ch.length;
						}
					}
				}
				this.starved = false;
				this.last = output.map((ch) => ch[ch.length - 1]);""")
    js = js.replace(skip, """if (!this.starved && this.last) {
					output.forEach((ch, c) => {
						for (let i = 0; i < ch.length; i++) {
							ch[i] = (this.last[c] || 0) * (1 - (i + 1) / ch.length);
						}
					});
				}
				this.starved = true;""")
    path.write_text(js, encoding="utf-8", newline="\n")


def main() -> None:
    folder = Path(sys.argv[1])
    page = folder / "index.html"
    html = page.read_text(encoding="utf-8")
    if MARK not in html:
        if html.count(ENGINE_TAG) != 1:
            sys.exit("index.html에서 엔진 스크립트 태그를 찾지 못했다")
        page.write_text(html.replace(ENGINE_TAG, LOADER + ENGINE_TAG), encoding="utf-8", newline="\n")

    smooth_underruns(folder / "index.audio.worklet.js")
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
