"""
Rebuild all British-accented voice MP3 files directly from project/data/dialogues.json.
Usage:
    python tools/rebuild_voices.py
Requires: edge-tts (pip install edge-tts)
"""
import asyncio
import json
import os
import edge_tts

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_DIR = os.path.join(REPO_ROOT, "project")
JSON_PATH = os.path.join(PROJECT_DIR, "data", "dialogues.json")


def res_to_abs(res_path: str) -> str:
    rel = res_path.replace("res://", "").replace("/", os.sep)
    return os.path.join(PROJECT_DIR, rel)


async def synth_single(text: str, voice: str, rate: str, pitch: str, out_path: str) -> None:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    comm = edge_tts.Communicate(text=text, voice=voice, rate=rate, pitch=pitch)
    await comm.save(out_path)
    print(f"OK: {os.path.relpath(out_path, PROJECT_DIR)} ({os.path.getsize(out_path)} bytes)")


async def main() -> None:
    with open(JSON_PATH, "r", encoding="utf-8") as f:
        data = json.load(f)

    default_voice = data.get("voice_model", "en-GB-RyanNeural")
    cues = data.get("cues", {})

    for cue_id, cue in cues.items():
        for line in cue.get("lines", []):
            voice_en = str(line.get("voice_en", "")).strip()
            audio_res = str(line.get("audio", "")).strip()
            if not voice_en or not audio_res:
                continue
            rate = str(line.get("rate", "+0%"))
            pitch = str(line.get("pitch", "+0Hz"))
            voice = str(line.get("voice", default_voice))
            out_path = res_to_abs(audio_res)
            await synth_single(voice_en, voice, rate, pitch, out_path)


if __name__ == "__main__":
    asyncio.run(main())
