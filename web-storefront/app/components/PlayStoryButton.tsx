"use client";

import { useState } from "react";

// Native browser text-to-speech (SpeechSynthesis) — real, working audio
// with zero backend generation or storage, matching the dev-mode adapter
// pattern used elsewhere in this project (see services/cataloging/app/adapters/tts.py).
export default function PlayStoryButton({ text, lang = "en-IN" }: { text: string; lang?: string }) {
  const [speaking, setSpeaking] = useState(false);

  function play() {
    if (typeof window === "undefined" || !window.speechSynthesis) return;
    window.speechSynthesis.cancel();
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = lang;
    utterance.onend = () => setSpeaking(false);
    utterance.onerror = () => setSpeaking(false);
    setSpeaking(true);
    window.speechSynthesis.speak(utterance);
  }

  return (
    <button
      onClick={play}
      className="flex w-full items-center justify-center gap-2 rounded-full bg-terracotta py-2.5 text-sm font-bold text-white shadow-sm transition active:scale-95"
    >
      <span>{speaking ? "🔊 Playing…" : "▶"}</span>
      <span>{speaking ? "Playing Artisan Story" : "Listen to Artisan Story"}</span>
    </button>
  );
}
