"""CLIP embeddings — real, open-source (open_clip), joint image/text space.

Real product photos are embedded via the image encoder; the synthetic
market-comparables table (no real photos) is embedded via the text encoder.
Both land in the same 512-dim space, which is exactly what CLIP is for, so
cross-modal nearest-neighbor search is meaningful, not a hack.
"""
import io

import open_clip
import torch
from PIL import Image

_model = None
_preprocess = None
_tokenizer = None


def _load():
    global _model, _preprocess, _tokenizer
    if _model is None:
        _model, _, _preprocess = open_clip.create_model_and_transforms(
            "ViT-B-32", pretrained="laion2b_s34b_b79k"
        )
        _tokenizer = open_clip.get_tokenizer("ViT-B-32")
        _model.eval()
    return _model, _preprocess, _tokenizer


def embed_image(image_bytes: bytes) -> list[float]:
    model, preprocess, _ = _load()
    img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    tensor = preprocess(img).unsqueeze(0)
    with torch.no_grad():
        features = model.encode_image(tensor)
        features /= features.norm(dim=-1, keepdim=True)
    return features[0].tolist()


def embed_text(text: str) -> list[float]:
    model, _, tokenizer = _load()
    tokens = tokenizer([text])
    with torch.no_grad():
        features = model.encode_text(tokens)
        features /= features.norm(dim=-1, keepdim=True)
    return features[0].tolist()
