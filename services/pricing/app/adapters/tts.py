"""Same local TTS adapter as services/cataloging/app/adapters/tts.py — kept
as a small independent copy since these are separately deployable services
and it's one file, not worth a shared package for.
"""
import os
import subprocess
import tempfile
import uuid

_VOICE_BY_LANG = {"hi": "Lekha", "en": "Samantha"}


def speak(text: str, lang: str = "en") -> str:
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
