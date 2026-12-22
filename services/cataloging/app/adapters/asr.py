"""Speech-to-text adapters.

WhisperAdapter is the real dev-mode implementation (runs locally, no API
key). BhashiniAdapter is the production seam described in
Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md Phase 3 — swapping to it is a
one-file change (set ASR_PROVIDER=bhashini + BHASHINI_API_KEY).
"""
import os
from abc import ABC, abstractmethod

import whisper

_model = None


def _get_model():
    global _model
    if _model is None:
        _model = whisper.load_model(os.environ.get("WHISPER_MODEL", "base"))
    return _model


class AsrAdapter(ABC):
    @abstractmethod
    def transcribe(self, audio_path: str) -> dict:
        """Returns {"text": str, "language": str}."""


class WhisperAdapter(AsrAdapter):
    def transcribe(self, audio_path: str) -> dict:
        result = _get_model().transcribe(audio_path)
        return {"text": result["text"].strip(), "language": result.get("language", "unknown")}


class BhashiniAdapter(AsrAdapter):
    def transcribe(self, audio_path: str) -> dict:
        raise NotImplementedError(
            "BHASHINI_API_KEY not configured — set ASR_PROVIDER=whisper for local dev."
        )


def get_asr_adapter() -> AsrAdapter:
    provider = os.environ.get("ASR_PROVIDER", "whisper")
    if provider == "bhashini":
        return BhashiniAdapter()
    return WhisperAdapter()
