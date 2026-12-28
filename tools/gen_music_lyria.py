#!/usr/bin/env python3
"""Generate Wonder Boy III-inspired 16-bit FM/PSG music for Emily's Castle via Google Lyria 3."""

from __future__ import annotations

import argparse
import base64
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent
RAW_MUSIC_DIR = ROOT_DIR / "raw_art" / "music_lyria"
OUT_MUSIC_DIR = ROOT_DIR / "audio" / "music"

API_BASE = "https://generativelanguage.googleapis.com/v1beta/models"
PRO_MODEL = "lyria-3-pro-preview"
CLIP_MODEL = "lyria-3-clip-preview"

NO_VOCALS_SUFFIX = (
    " Purely instrumental retro video game soundtrack, no vocals, no lyrics, "
    "no singing, no choir, no voice, no spoken words."
)

TRACK_SPECS: list[dict[str, Any]] = [
    {
        "id": "whispering_woods",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Late 1980s Japanese 16-bit arcade and console action platformer stage theme, "
            "sunny enchanted forest adventure, 124 BPM, bright C major key. "
            "Catchy heroic FM synthesis square-flute lead melody, bouncy walking FM bassline, "
            "sparkling marimba and harp arpeggios, crisp punchy 16-bit retro drum kit. "
            "Cheerful whimsical fairytale adventure mood with seamless looping energy."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "sky_islands",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Late 1980s Japanese 16-bit arcade action platformer sky world theme, "
            "high-flying upbeat cloud island adventure, 138 BPM, bright G major key. "
            "Soaring retro synth-brass and crystal bell lead melody, lively 16th-note chiptune "
            "PSG arpeggios, energetic bouncy FM bassline, crisp arcade percussion. "
            "Breezy heroic magical flight feel with seamless looping drive."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "castle_hall",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Late 1980s Japanese 16-bit console action RPG fairytale castle hall theme, "
            "112 BPM, D minor lifting warmly into F major. "
            "Baroque harpsichord and music-box celesta melodies, warm 16-bit FM synth strings, "
            "steady noble march bassline, light tambourine and retro snare groove. "
            "Enchanting, magical, cozy storybook castle atmosphere, bright rather than dark or scary."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "title_theme",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Late 1980s Japanese 16-bit console fairytale platformer title screen theme, "
            "116 BPM, uplifting C major key. "
            "Memorable nostalgic twinkling celesta and warm bright FM synth lead melody, "
            "heroic uplifting chord progression, playful counter-melody, gentle crisp retro percussion. "
            "Charming storybook wonder and bright adventure spirit."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "winter_wonderland",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Late 1980s Japanese 16-bit arcade platformer Christmas snow village stage theme, "
            "joyful sparkling winter wonderland adventure, 126 BPM, bright F major key. "
            "Cheerful music-box celesta and glockenspiel melody, festive sleigh bells keeping "
            "crisp steady groove, warm FM synthesis flute counter-melody, bouncy walking FM bassline, "
            "magical twinkling harp arpeggios, cozy upbeat holiday storybook atmosphere."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "boss_grinch",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "High-energy 148 BPM late 1980s Japanese 16-bit arcade platformer Christmas boss battle theme, "
            "mischievous D minor lifting dramatically into F major. "
            "Driving slap FM bassline, frantic festive sleigh bells, cheeky rapid glockenspiel and crisp "
            "FM synth-brass lead melody, dramatic arcade drum fills, playful mischievous holiday villain duel energy."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "boss_rainbow_king",
        "kind": "bgm",
        "model": PRO_MODEL,
        "prompt": (
            "Heroic 152 BPM late-1980s Japanese 16-bit Wonder Boy III final castle boss battle theme, "
            "dramatic C minor soaring into radiant C major. "
            "Triumphant FM synth-brass fanfare lead, rapid sparkling PSG chiptune arpeggios, "
            "driving energetic FM bassline, crisp arcade drums and crystal chimes, grand fairytale climax energy."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "jingle_discovery",
        "kind": "jingle",
        "model": CLIP_MODEL,
        "max_duration": 5.0,
        "prompt": (
            "Short 4-second 16-bit retro video game secret-unlocked and magic item discovery fanfare, "
            "C major key, bright ascending harp and glockenspiel arpeggio resolving cleanly onto a "
            "sparkling retro FM synth-brass victory chord with shimmer chime tail."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "jingle_victory",
        "kind": "jingle",
        "model": CLIP_MODEL,
        "max_duration": 7.0,
        "prompt": (
            "Joyful 6-second 16-bit retro video game stage-clear victory fanfare, "
            "C major key, bouncy celebratory FM synth-brass and crystal bell melody "
            "with upbeat snare roll ending on a crisp triumphant major cadence."
            + NO_VOCALS_SUFFIX
        ),
    },
    {
        "id": "jingle_defeat",
        "kind": "jingle",
        "model": CLIP_MODEL,
        "max_duration": 4.5,
        "prompt": (
            "Short 4-second 16-bit retro Japanese fairytale platformer player-defeat / try-again jingle, "
            "descending melancholic yet charming cadence slipping from C major to A minor, "
            "soft FM synth flute and twinkling music-box arpeggio resolving gently to a warm low retro brass chord, "
            "classic nostalgic arcade charm, not harsh or scary."
            + NO_VOCALS_SUFFIX
        ),
    },
]

MIME_TO_EXT = {
    "audio/mpeg": ".mp3",
    "audio/mp3": ".mp3",
    "audio/wav": ".wav",
    "audio/x-wav": ".wav",
    "audio/ogg": ".ogg",
    "audio/flac": ".flac",
}


def call_lyria_generate(api_key: str, model: str, prompt: str) -> tuple[bytes, str, str]:
    """Call Lyria :generateContent and return (audio_bytes, ext, text_notes)."""
    url = f"{API_BASE}/{model}:generateContent"
    payload = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": {"responseModalities": ["AUDIO", "TEXT"]},
    }).encode("utf-8")

    req = urllib.request.Request(
        url,
        data=payload,
        method="POST",
        headers={
            "Content-Type": "application/json",
            "x-goog-api-key": api_key,
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=180) as resp:
            body = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        err_text = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"HTTP {exc.code} from {model}: {err_text}") from exc

    audio_bytes: bytes | None = None
    audio_ext = ".mp3"
    text_parts: list[str] = []

    for candidate in body.get("candidates", []):
        content = candidate.get("content", {})
        for part in content.get("parts", []):
            if "text" in part and part["text"]:
                text_parts.append(part["text"])
            inline = part.get("inlineData") or part.get("inline_data")
            if inline and inline.get("data") and audio_bytes is None:
                mime = (inline.get("mimeType") or inline.get("mime_type") or "audio/mp3").lower()
                audio_ext = MIME_TO_EXT.get(mime, ".mp3")
                audio_bytes = base64.b64decode(inline["data"])

    if not audio_bytes:
        raise RuntimeError(
            f"No inline audio returned by {model}. Response: {json.dumps(body)[:600]}"
        )

    return audio_bytes, audio_ext, "\n".join(text_parts).strip()


def probe_duration(path: Path) -> float:
    """Return exact media duration in seconds via ffprobe."""
    res = subprocess.run(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    return float(res.stdout.strip())


def run_ffmpeg(cmd: list[str]) -> None:
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg failed ({res.returncode}):\n{res.stderr}")


def postprocess_track(raw_path: Path, out_ogg: Path, spec: dict[str, Any]) -> float:
    """Trim silence, loudness-normalize, apply click-free fades, and encode to 44.1kHz stereo OGG."""
    OUT_MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    stage1_wav = raw_path.with_name(f"{spec['id']}_norm.wav")

    silence_trim = (
        "silenceremove=start_periods=1:start_silence=0.05:start_threshold=-50dB,"
        "areverse,"
        "silenceremove=start_periods=1:start_silence=0.05:start_threshold=-50dB,"
        "areverse"
    )
    if spec["kind"] == "jingle":
        loudnorm = "loudnorm=I=-12:TP=-1.5:LRA=9"
        max_dur = float(spec["max_duration"])
        af1 = f"{silence_trim},atrim=0:{max_dur:.3f},{loudnorm}"
        fade_in, fade_out = 0.015, 0.40
    else:
        loudnorm = "loudnorm=I=-14:TP=-2.0:LRA=11"
        af1 = f"{silence_trim},{loudnorm}"
        fade_in, fade_out = 0.020, 0.25

    run_ffmpeg([
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(raw_path),
        "-af", af1,
        "-ar", "44100", "-ac", "2", "-c:a", "pcm_s16le",
        str(stage1_wav),
    ])

    dur = probe_duration(stage1_wav)
    fade_out_eff = min(fade_out, max(0.05, dur * 0.25))
    fade_in_eff = min(fade_in, max(0.01, dur * 0.1))
    fade_out_start = max(0.0, dur - fade_out_eff)

    af2 = (
        f"afade=t=in:st=0:d={fade_in_eff:.3f},"
        f"afade=t=out:st={fade_out_start:.3f}:d={fade_out_eff:.3f}"
    )
    run_ffmpeg([
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(stage1_wav),
        "-af", af2,
        "-c:a", "libvorbis", "-q:a", "5", "-ar", "44100", "-ac", "2",
        str(out_ogg),
    ])
    stage1_wav.unlink(missing_ok=True)
    return probe_duration(out_ogg)


def generate_track(api_key: str, spec: dict[str, Any], force: bool, model_override: str | None) -> None:
    track_id = spec["id"]
    out_ogg = OUT_MUSIC_DIR / f"{track_id}.ogg"
    if out_ogg.exists() and out_ogg.stat().st_size > 0 and not force:
        dur = probe_duration(out_ogg)
        print(f"[skip] {track_id}.ogg already exists ({dur:.2f}s). Use --force to overwrite.")
        return

    RAW_MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    primary_model = model_override or spec["model"]
    models_to_try = [primary_model]
    if not model_override and primary_model == PRO_MODEL:
        models_to_try.append(CLIP_MODEL)

    last_err: Exception | None = None
    audio_bytes: bytes | None = None
    audio_ext = ".mp3"
    text_notes = ""
    used_model = primary_model

    for model in models_to_try:
        try:
            print(f"[gen] {track_id} via {model} ...")
            audio_bytes, audio_ext, text_notes = call_lyria_generate(api_key, model, spec["prompt"])
            used_model = model
            break
        except Exception as exc:
            last_err = exc
            print(f"[warn] {track_id} failed on {model}: {exc}", file=sys.stderr)

    if audio_bytes is None:
        raise RuntimeError(f"Failed generating {track_id}: {last_err}")

    raw_path = RAW_MUSIC_DIR / f"{track_id}{audio_ext}"
    raw_path.write_bytes(audio_bytes)
    notes_path = RAW_MUSIC_DIR / f"{track_id}.txt"
    notes_path.write_text(
        f"model: {used_model}\n" + (text_notes if text_notes else "(no text notes returned)\n"),
        encoding="utf-8",
    )

    final_dur = postprocess_track(raw_path, out_ogg, spec)
    size_kb = out_ogg.stat().st_size / 1024.0
    print(f"[ok] {track_id} -> {out_ogg.relative_to(ROOT_DIR)} ({final_dur:.2f}s, {size_kb:.1f} KB, model={used_model})")
    if text_notes:
        preview = text_notes.replace("\n", " | ")
        print(f"     notes: {preview[:240]}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Emily's Castle soundtrack using Google Lyria 3.")
    parser.add_argument("--only", nargs="+", help="Only generate the specified track IDs.")
    parser.add_argument("--force", action="store_true", help="Overwrite existing .ogg files.")
    parser.add_argument("--model", help="Override Lyria model ID (e.g. lyria-3-clip-preview).")
    parser.add_argument("--dry-run", action="store_true", help="Print track specs and exit without calling API.")
    args = parser.parse_args()

    valid_ids = {s["id"] for s in TRACK_SPECS}
    if args.only:
        unknown = [tid for tid in args.only if tid not in valid_ids]
        if unknown:
            print(f"Unknown track IDs: {unknown}. Valid: {sorted(valid_ids)}", file=sys.stderr)
            return 2
        selected = [s for s in TRACK_SPECS if s["id"] in args.only]
    else:
        selected = TRACK_SPECS

    if args.dry_run:
        for s in selected:
            print(f"{s['id']} [{s['kind']}] model={args.model or s['model']}\n  {s['prompt']}\n")
        return 0

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        print("Error: GEMINI_API_KEY is not set in environment.", file=sys.stderr)
        return 1

    for spec in selected:
        generate_track(api_key, spec, force=args.force, model_override=args.model)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
