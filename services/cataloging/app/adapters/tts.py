"""Text-to-speech adapters.

LocalTtsAdapter uses the OS's built-in `say` (native platform feature —
no model download, works fully offline). BhashiniTtsAdapter is the
production seam for Refdoc/KarigarConnect_ClaudeCode_BuildPlan.md Phase 3.
"""
import os
import subprocess
import tempfile
import uuid
from abc import ABC, abstractmethod

# Best-effort voice per language for the demo; falls back to the system default.
_VOICE_BY_LANG = {
    "hi": "Lekha",
    "en": "Samantha",
}


class TtsAdapter(ABC):
    @abstractmethod
    def speak(self, text: str, lang: str = "en") -> str:
        """Synthesizes speech and returns a path to a WAV file."""


class LocalTtsAdapter(TtsAdapter):
    def speak(self, text: str, lang: str = "en") -> str:
        voice = _VOICE_BY_LANG.get(lang)
        aiff_path = os.path.join(tempfile.gettempdir(), f"kc_tts_{uuid.uuid4().hex}.aiff")
        wav_path = aiff_path.replace(".aiff", ".wav")
        cmd = ["say"]
        if voice:
            cmd += ["-v", voice]
        cmd += ["-o", aiff_path, text]
        subprocess.run(cmd, check=True, capture_output=True)
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16", aiff_path, wav_path],
                        check=True, capture_output=True)
        os.remove(aiff_path)
        return wav_path


class BhashiniTtsAdapter(TtsAdapter):
    def speak(self, text: str, lang: str = "en") -> str:
        raise NotImplementedError(
            "BHASHINI_API_KEY not configured — set TTS_PROVIDER=local for local dev."
        )


def get_tts_adapter() -> TtsAdapter:
    provider = os.environ.get("TTS_PROVIDER", "local")
    if provider == "bhashini":
        return BhashiniTtsAdapter()
    return LocalTtsAdapter()
