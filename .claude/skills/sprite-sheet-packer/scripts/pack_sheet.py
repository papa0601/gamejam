import argparse
import json
from pathlib import Path
from PIL import Image


def pack_spritesheet(input_dir: str, output_png: str, output_json: str, cols: int | None = None):
    frames = sorted(Path(input_dir).glob("*.png"))
    if not frames:
        raise FileNotFoundError(f"No PNG frames found in {input_dir}")

    images = [Image.open(f).convert("RGBA") for f in frames]
    w, h = images[0].size
    for idx, img in enumerate(images):
        if img.size != (w, h):
            raise ValueError(f"Frame {frames[idx].name} size {img.size} != {(w, h)}")

    count = len(images)
    cols = cols or count
    rows = (count + cols - 1) // cols

    sheet = Image.new("RGBA", (w * cols, h * rows), (0, 0, 0, 0))
    meta = {"frame_width": w, "frame_height": h, "columns": cols, "rows": rows, "frames": []}

    for i, (img, path) in enumerate(zip(images, frames)):
        col = i % cols
        row = i // cols
        x, y = col * w, row * h
        sheet.paste(img, (x, y))
        meta["frames"].append({
            "name": path.stem,
            "index": i,
            "x": x,
            "y": y,
            "w": w,
            "h": h,
        })

    Path(output_png).parent.mkdir(parents=True, exist_ok=True)
    Path(output_json).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output_png, "PNG")
    Path(output_json).write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--input-dir", required=True)
    parser.add_argument("--output-png", required=True)
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--cols", type=int, default=None)
    args = parser.parse_args()
    pack_spritesheet(args.input_dir, args.output_png, args.output_json, args.cols)
