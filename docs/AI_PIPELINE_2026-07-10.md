# NEON POSSUM — AI PIPELINE REDESIGN (post-Gemini-CLI)
**Date:** 2026-07-10 · **Trigger:** Gemini CLI unusable (API limits despite the
$20 sub); Grok rejected (over-filtered for photo editing). Goal per John:
free-first, others do heavy lifting, Claude refines.

## THE ONE-SCREEN VERSION — job → tool

| Job | PRIMARY (free) | BACKUP | Notes |
|---|---|---|---|
| Code, architecture, debugging | Claude Code | — | Unchanged. Claude does all code; ingestion tools already built. |
| Hero character/boss VIDEOS | Gemini **web app** (the $20 sub) | Higgsfield (free daily credits) | Gemini web quality is the bar (Apex!). Quota-capped → spend it on HERO assets only, via "Character prompts..txt". |
| VOLUME videos (outfits, enemies, iterations) | **LTX-Video, LOCAL** (already in ComfyUI: 2B + 13B-fp8 checkpoints) | Higgsfield MCP | Free, unlimited, unfiltered, image-to-video from a canon still. Quality below Gemini — fine for track enemies & outfit variants. FIRST TASK: wire + smoke-test on Arc XPU. |
| Character/env IMAGES | Local SDXL (JuggernautXL + LoRAs) — proven pipeline | Higgsfield image / Gemini web | Unchanged. |
| Photo EDITING (the Grok fail) | Local ComfyUI **INPAINTING** checkpoints | — | No filter, no refusals, runs on your GPU. This is the correct answer to "edit a photo I didn't generate." |
| Zone MUSIC | **ACE-Step 3.5B local** (in ComfyUI) + audio_suite MusicGen | Stable Audio ckpt (also local) | PRD §13 defines the sound per zone. All free, all local. |
| SFX | Stable Audio (local ckpt present) | Freesound/Kenney CC0 | Master plan's SFX prompt list still applies verbatim. |
| VOICE LINES (Zee etc.) | audio_suite **Bark + RVC** (24 voices, local) | ElevenLabs free tier | PRD §13 has the line list. RVC gives a consistent character voice. |
| Grunt TEXT (captions, store copy, concept expansion) | **Hermes Desktop + Ollama local models** (installed) | DeepSeek free | Hermes drafts in bulk → Claude refines. This was Gemini CLI's old job. |
| Social distribution | n8n + Postiz on Bluehost (LIVE) + Tasker (phone) | — | Master plan §social unchanged — infra already up. |
| Orchestration | Hermes Desktop | — | Needs a setup session: point it at Ollama + folders. |

## WHAT DIED WITH GEMINI CLI — and who inherits each duty
- ~~"All boilerplate GDScript"~~ → Claude (reality since day one; drafts via
  DeepSeek only if quota pressure appears).
- ~~"Asset prompts for ComfyUI"~~ → Claude writes them (see prompt pack).
- ~~"QA review passes"~~ → Claude + headless capture pipeline (better anyway).
- ~~"ASO copy / store listing drafts"~~ → Hermes + local Ollama, Claude polish.
- Gemini's ONLY surviving role: the **web app** as premium art generator,
  quota spent like money on hero assets. It earned that (the twins).

## THE UNUSED ARSENAL (already on this PC, zero dollars)
- ComfyUI models: LTX-Video 2B (8.7GB) + LTXV 13B fp8 (14.6GB), ACE-Step
  3.5B, Stable Audio, SDXL + inpainting + NSFW-unlocked checkpoints, IPAdapter,
  HyperSD speed LoRAs, pillbug ball LoRA dataset.
- audio_suite (F:\AI\audio_suite): MusicGen→Bark→RVC full song/voice chain.
- Ollama: qwen3.5, deepseek-r1, llama-3.1, mistral-nemo + abliterated variants
  (Vulkan-accelerated on the B580).
- Hermes Agent Desktop: installed, un-configured.
- Bluehost VPS: n8n + Postiz live.
- Higgsfield: MCP available inside Claude sessions (generate_image /
  generate_video / generate_audio) — free daily credits, no browser needed.

## IMPLEMENTATION ORDER
**Phase A — while Fable is here (by 7/12):**
1. Wire an LTX image-to-video workflow in ComfyUI (API-driven like gen_env.py).
   Smoke test: one enemy walk-cycle clip from a prompt-pack still.
   RISK: LTX nodes on Intel XPU are unproven on this rig — if 13B OOMs, the 2B
   runs in ~6GB. If XPU fights, fall back to Higgsfield MCP for volume video.
2. ACE-Step: generate one Zone-1 synthwave loop candidate (PRD §13 prompt).
3. Bark+RVC: one test Zee voice line ("Let's go!") for John's verdict.
**Phase B — Hermes setup session (any time):** connect Ollama models, give it
the social/content brief templates from master plan §social. John approves via
Telegram per the plan.
**Phase C — when shop rehaul lands:** outfit-video assembly line (Template [B]
variants) through LTX for volume, Gemini quota for flagship skins.

## EXPECTATION SETTING (honest)
- LTX ≠ Gemini quality. Use it where quantity beats beauty (enemies, iteration,
  outfit tests). Hero bosses and flagship skins stay on Gemini quota.
- The B580 does ~14s/SDXL image; LTX clips will take minutes each. That's fine —
  it's a batch-overnight tool, not an interactive one.
- Every local tool is unfiltered. The "Gemini will cry" problem and the "Grok
  thinks everything is porn" problem do not exist on your own GPU.
