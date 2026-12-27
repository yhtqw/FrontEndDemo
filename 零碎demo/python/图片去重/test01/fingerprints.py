import hashlib
import io
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.fft import dctn, idctn
from skimage import data
from skimage.metrics import structural_similarity

LANCZOS = Image.Resampling.LANCZOS


def jpeg(im, quality=30):
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=quality)
    buf.seek(0)
    with Image.open(buf) as decoded:
        return decoded.convert("RGB")


def mark(im):
    # 在右下角叠一层半透明文字
    out = im.copy()
    draw = ImageDraw.Draw(out, "RGBA")
    draw.text((im.width - 12, im.height - 10), "COFFEE",
              fill=(255, 255, 255, 175), anchor="rb", font_size=im.width // 9)
    return out


def samples(im):
    w, h = im.size
    crop = im.crop((w // 4, h // 5, 3 * w // 4, 4 * h // 5))
    shifted = im.copy()
    shifted.paste(im, (1, 0))
    return {
        "原图": im, "右移": shifted, "压缩": jpeg(im),
        "缩小": im.resize((w // 2, h // 2), LANCZOS),
        "水印": mark(im), "裁剪": crop, "叠加": jpeg(mark(crop)),
        "无关": Image.fromarray(data.chelsea()),
    }


def pack(bits):
    return int.from_bytes(np.packbits(bits).tobytes(), "big")


def fingerprints(im):
    gray = im.convert("L")
    small = np.asarray(gray.resize((8, 8), LANCZOS))
    wide = np.asarray(gray.resize((9, 8), LANCZOS))
    low = dctn(np.asarray(gray.resize((32, 32), LANCZOS)))[:8, :8]
    return (pack(small > small.mean()), pack(wide[:, 1:] > wide[:, :-1]),
            pack(low > np.median(low)))


def compare(im, other):
    # 仅为像素指标强行对齐尺寸
    a = np.asarray(im.convert("L"), dtype=np.float32)
    b = np.asarray(other.convert("L").resize(im.size, LANCZOS), dtype=np.float32)
    mse = np.mean((a - b) ** 2)
    ssim = structural_similarity(a, b, data_range=255)
    distances = [(x ^ y).bit_count()
                 for x, y in zip(fingerprints(im), fingerprints(other))]
    return round(float(mse), 2), round(float(ssim), 3), *distances


def rebuild(im, k):
    # 只保留左上角 k × k 个频率系数
    gray = np.asarray(im.convert("L").resize((32, 32), LANCZOS))
    freq = dctn(gray)
    freq[k:, :] = 0
    freq[:, k:] = 0
    pixels = np.clip(idctn(freq).round(), 0, 255).astype("uint8")
    return Image.fromarray(pixels).resize((240, 240), LANCZOS)


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


if __name__ == "__main__":
    root = Path("out")
    root.mkdir(exist_ok=True)
    original = Image.fromarray(data.coffee())
    print("样本 MSE SSIM aHash dHash pHash")
    for name, image in samples(original).items():
        path = root / f"{name}.png"
        image.save(path)
        print(name, *compare(original, image))
    print("摘要相等", digest(root / "原图.png") == digest(root / "压缩.png"))
    for k in (2, 4, 8, 32):
        rebuild(original, k).save(root / f"dct{k}.png")
