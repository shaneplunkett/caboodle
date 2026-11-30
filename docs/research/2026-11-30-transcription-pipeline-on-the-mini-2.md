# Transcription pipeline on the mini, Tavily cross-check

- **Question:** "RBW is unlocked can you use tavily this time to cross check your proposal please"
- **Researched:** 2026-11-30, deep (Tavily pro run `aa22c1cb-059c-47df-bc14-25f55c81367e`, checked by one verifier)
- **Ticket:** SHA-282, "Run a speech-to-text server on the Mac mini"
- **First pass:** [2026-11-30-transcription-pipeline-on-the-mini.md](2026-11-30-transcription-pipeline-on-the-mini.md)

The proposal under test, from the first pass: Parakeet TDT 0.6b v2 on mlx-audio, a custom shim in
front of it for the OpenAI API, timestamps, an API key and speaker labels, FluidAudio for
diarisation with pyannote as the fallback, Speakr as the web UI, and yt-dlp for fetching.

The headline: both passes missed OpenASR (`QuintinShaw/openasr`) until the Tavily report named it.
Speakr's `openasr` connector is written for that server, and it already does what the shim was
for.

## Sub-questions

1. A, an existing server that removes the shim: answered, not run
2. B, whether the mlx-audio gotchas are right for v0.6.8: answered
3. C, whether Parakeet v2 is still the best trade-off: partly answered; the rankings rest on secondary sources
4. D, the best diarisation on Apple Silicon: answered, nothing measured on one shared scoring basis
5. E, what Speakr's connector expects, and any better UI: answered
6. F, whether the yt-dlp plan fails: partly answered; PO token and SABR claims weren't read at source

## Claims

### A. A server that removes the shim

- OpenASR is a Rust server with "CPU and Apple Metal support", an OpenAI-compatible API, `verbose_json` by default with word timestamps, SRT and VTT, `diarize=true`, `speakers=N` and API keys
  - **Source:** https://github.com/QuintinShaw/openasr (`skills/openasr/references/http-api.md`)
  - **Date:** 2026-10-30
  - **Verdict:** confirmed from the owner's docs, not run
- OpenASR is Apache-2.0, 307 stars, created 2026-07-02, with one author on 518 of 520 commits; latest release v0.1.41, last push 2026-10-30
  - **Source:** https://github.com/QuintinShaw/openasr
  - **Date:** 2026-09-11 (release), 2026-10-30 (push)
  - **Verdict:** confirmed through the GitHub API
- OpenASR installs with Homebrew (`quintinshaw/tap/openasr`) or a curl installer, and never downloads a model by itself
  - **Source:** https://github.com/QuintinShaw/openasr (README)
  - **Date:** 2026-10-30
  - **Verdict:** confirmed
- OpenASR's Parakeet TDT pack is 0.6b v3 only, with no v2
  - **Source:** https://github.com/QuintinShaw/openasr (`model-registry/models`)
  - **Date:** 2026-10-30
  - **Verdict:** confirmed
- OpenASR's Parakeet TDT code has an explicit Metal backend
  - **Source:** https://github.com/QuintinShaw/openasr (`crates/openasr-core/src/models/parakeet_tdt`)
  - **Date:** 2026-10-30
  - **Verdict:** confirmed that it exists; whether a Mac picks Metal by default is unconfirmed
- OpenASR's diarisation is segmentation-3.0 plus ReDimNet2-B6 embeddings plus clustering, not pyannote community-1
  - **Source:** https://github.com/QuintinShaw/openasr/blob/main/docs/FAQ.md
  - **Date:** 2026-10-30
  - **Verdict:** confirmed
- `achetronic/parakeet` returns `segments[].speaker` with `diarize=true` over an OpenAI-compatible API with bearer auth
  - **Source:** https://github.com/achetronic/parakeet
  - **Date:** 2026-11-17
  - **Verdict:** confirmed
- `achetronic/parakeet` runs ONNX Runtime on CPU or CUDA, with no Metal or CoreML
  - **Source:** https://github.com/achetronic/parakeet
  - **Date:** 2026-11-17
  - **Verdict:** confirmed, so it's CPU only on the mini
- `whispermlx-asr-service` runs MLX Whisper on the GPU with pyannote on MPS and an OpenAI-compatible endpoint; alpha, 4 stars, no Parakeet
  - **Source:** https://github.com/KalebJS/whispermlx-asr-service
  - **Date:** 2026-10-12
  - **Verdict:** confirmed
- AsrServe uses the Mac GPU
  - **Source:** https://github.com/Quantatirsk/AsrServe
  - **Date:** 2026-10-14
  - **Verdict:** contradicted: its macOS path is documented as Rust on the CPU, and its model isn't Parakeet
- `dokterbob/macos-speech-server` returns segments in `verbose_json`, has no SRT or VTT, no API key and no documented diarisation
  - **Source:** https://github.com/dokterbob/macos-speech-server
  - **Date:** 2026-11-18
  - **Verdict:** confirmed, matching the first pass
- speaches has a recent release with an Apple GPU backend
  - **Source:** https://github.com/speaches-ai/speaches
  - **Date:** 2025-12-27
  - **Verdict:** superseded: the release the report calls recent is from 2025, and no Apple GPU backend was found

### B. mlx-audio v0.6.8

- v0.6.8 is the latest release
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/releases/latest
  - **Date:** 2026-11-23
  - **Verdict:** confirmed
- `response_format` defaults to `ndjson`
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/blob/v0.6.8/mlx_audio/server.py
  - **Date:** 2026-11-23
  - **Verdict:** confirmed
- Parakeet's `verbose_json` returns text only, because its result has `sentences` and no `segments`
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/blob/v0.6.8/mlx_audio/stt/models/nemo/alignment.py
  - **Date:** 2026-11-23
  - **Verdict:** confirmed
- The server has no API key handling and no `diarize` or speaker handling
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/blob/v0.6.8/mlx_audio/server.py
  - **Date:** 2026-11-23
  - **Verdict:** confirmed as absent from the source
- Requests run one at a time on a single broker worker thread
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/blob/v0.6.8/mlx_audio/server_inference.py
  - **Date:** 2026-11-23
  - **Verdict:** confirmed
- PR #594's asyncio lock is what serialises requests
  - **Source:** https://github.com/Blaizzy/mlx-audio/pull/594
  - **Date:** undated
  - **Verdict:** contradicted: that PR was closed unmerged
- PRs #1240 and #1241 are open and unmerged
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/pull/1241
  - **Date:** 2026-11-23
  - **Verdict:** confirmed; nothing says they're about to merge
- Issue #1060, Parakeet v3 emitting lowercase text with no punctuation
  - **Source:** https://github.com/Neywa-Labs/mlx-audio/issues/1060
  - **Date:** 2026-10-24
  - **Verdict:** superseded: a maintainer couldn't reproduce it, and the reporter called the original report partly wrong the next day. The issue is still open

### C. Models

- Parakeet v2 handles up to 24 minutes in one pass
  - **Source:** https://huggingface.co/nvidia/parakeet-tdt-0.6b-v2
  - **Date:** undated
  - **Verdict:** confirmed
- Open ASR leaderboard English ranking: Qwen3-ASR-1.7B 5.40%, Parakeet v2 6.02%
  - **Source:** https://huggingface.co/spaces/hf-audio/open_asr_leaderboard
  - **Date:** 2026-10-21
  - **Verdict:** unconfirmed: from a blog, and it disagrees with the first pass's reading of the Space (6.15% and 6.93%)
- Long-form ranking: Cohere 9.73%, Parakeet v3 10.7%, Whisper large-v3-turbo 11.0%
  - **Source:** secondary blog
  - **Date:** 2026-09-09
  - **Verdict:** unconfirmed
- A Mac MLX benchmark has Parakeet v3 at 73x real time with 3.8% WER, and Qwen3-ASR-1.7B 8-bit at 11x with 2.2%
  - **Source:** https://github.com/Casper015/mlx-asr-benchmark
  - **Date:** 2026-09-22
  - **Verdict:** confirmed as stated, and weak: one author, no stars, short voice-agent turns
- Nemotron 3.5 Transcribe scores 5.33% and has no Mac path
  - **Source:** secondary sites
  - **Date:** 2026-10-28
  - **Verdict:** unconfirmed, and the first pass found an mlx-audio port
- Evidence on Australian English
  - **Source:** none found
  - **Date:** undated
  - **Verdict:** unconfirmed: only Qwen3's internal accent set turned up

### D. Diarisation

- FluidAudio offline on AMI: 10.6% average DER, 5.1% to 26.0% per meeting, about 323x real time
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md
  - **Date:** 2026-07-03
  - **Verdict:** confirmed; the report misread 10.6% as the top of the range. The first pass's 60x to 70x came from a different FluidAudio doc
- That table predates two changes to FluidAudio's scoring and output
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md
  - **Date:** 2026-07-03
  - **Verdict:** superseded, by the doc's own note
- Scored the way pyannote scores, with overlap, FluidAudio gets 20.3% on AMI IHM against pyannote community-1's published 17.0%
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md
  - **Date:** 2026-07-03
  - **Verdict:** confirmed, and it contradicts the report's claim that pyannote is less accurate
- FluidAudio's chunked configs score 38.2% to 55.9% average DER
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Benchmarks.md
  - **Date:** 2026-07-03
  - **Verdict:** confirmed for a chunk-size sweep, not the offline default
- FluidAudio's offline pipeline fails with an IOSurface allocation error
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Diarization/Nemotron3.md
  - **Date:** undated
  - **Verdict:** contradicted: the note is about the Nemotron route, with a different message
- Streaming Sortformer scores 26.4% DER streaming and 56.7% on whole files, and isn't for long multi-speaker audio
  - **Source:** https://github.com/FluidInference/FluidAudio/blob/main/Documentation/Diarization/Sortformer.md
  - **Date:** undated
  - **Verdict:** confirmed
- pyannote community-1's published DER: AMI SDM 19.9, AMI IHM 17.0, DIHARD 3 20.2, CALLHOME 26.7, VoxConverse 11.2
  - **Source:** https://huggingface.co/pyannote/speaker-diarization-community-1
  - **Date:** 2025-09
  - **Verdict:** confirmed
- pyannote on MPS is 1.17x faster, taking 40.8 s for half an hour of audio
  - **Source:** https://github.com/pyannote/pyannote-audio/pull/1992
  - **Date:** 2026-03-12
  - **Verdict:** confirmed as stated, in an unmerged PR; release 4.1.1 doesn't include it
- Nemotron 3 Diarization only reaches a Mac through ONNX servers on the CPU
  - **Source:** https://github.com/achetronic/parakeet
  - **Date:** 2026-11-17
  - **Verdict:** confirmed, though the first pass found an MLX port inside mlx-audio with no server route
- Merge speakers with words, not sentences
  - **Source:** https://github.com/KalebJS/whispermlx-asr-service (CHANGELOG)
  - **Date:** 2026-10-12
  - **Verdict:** unconfirmed

### E. Speakr

- Speakr's README recommends self-hosted WhisperX, and voice profiles need it
  - **Source:** https://github.com/murtaza-nasir/speakr
  - **Date:** 2026-11-26
  - **Verdict:** confirmed
- Speakr's README lists OpenASR as a self-hosted engine with built-in diarisation and no voice profiles
  - **Source:** https://github.com/murtaza-nasir/speakr
  - **Date:** 2026-11-26
  - **Verdict:** confirmed
- Speakr's latest release is v0.11.4
  - **Source:** https://github.com/murtaza-nasir/speakr/releases/latest
  - **Date:** 2026-11-26
  - **Verdict:** contradicted: it's v0.11.7
- The `openasr` connector sends `verbose_json`, `diarize=true`, `speakers=N`, defaults the model to `qwen3-asr-0.6b` and reads `segments[].speaker`
  - **Source:** https://github.com/murtaza-nasir/speakr/blob/master/src/services/transcription/connectors/openasr.py
  - **Date:** 2026-11
  - **Verdict:** confirmed
- Speakr's limit on speaker embedding size breaks OpenASR's 192-number embeddings (issue #380)
  - **Source:** https://github.com/murtaza-nasir/speakr/issues/380
  - **Date:** 2026-09-30
  - **Verdict:** superseded: closed as completed
- Speakr's `whisperx-asr-service` is NVIDIA CUDA in Docker
  - **Source:** https://github.com/murtaza-nasir/whisperx-asr-service
  - **Date:** 2026-11-13
  - **Verdict:** confirmed, so it can't use the mini's GPU
- CTranslate2 has no Metal support
  - **Source:** https://github.com/OpenNMT/CTranslate2
  - **Date:** 2026-11-22
  - **Verdict:** superseded: 4.9.1 lists experimental Metal in its Apple Silicon wheels. This also dates October's note on speaches
- WhisperX falls back to the CPU on Apple Silicon
  - **Source:** https://github.com/attevon-llc/OpenTranscribe/issues/48
  - **Date:** 2025-07-07
  - **Verdict:** confirmed, self-reported
- Speakr signs in through any OIDC provider, Pocket ID included
  - **Source:** https://github.com/murtaza-nasir/speakr
  - **Date:** 2026-11-26
  - **Verdict:** confirmed

### F. yt-dlp

- The latest yt-dlp release is 2026.11.23
  - **Source:** https://github.com/yt-dlp/yt-dlp/releases/latest
  - **Date:** 2026-11-23
  - **Verdict:** confirmed; the report worked from 2026.10.26
- Deno 2.3 or newer is the default runtime, and Node 22 or newer needs `--js-runtimes node`
  - **Source:** https://github.com/yt-dlp/yt-dlp/wiki/EJS
  - **Date:** 2026-11-30 (fetched)
  - **Verdict:** confirmed
- yt-dlp pins yt-dlp-ejs 0.8.0, the latest
  - **Source:** https://github.com/yt-dlp/ejs/releases/latest
  - **Date:** 2026-03-17
  - **Verdict:** confirmed
- Podcast RSS ids are broken (issue #2424)
  - **Source:** https://github.com/yt-dlp/yt-dlp/issues/2424
  - **Date:** 2022-01-21
  - **Verdict:** superseded: old and closed
- Issue #16932 shows `-x` changing the default format
  - **Source:** https://github.com/yt-dlp/yt-dlp/issues/16932
  - **Date:** 2026-06-11
  - **Verdict:** contradicted: it's about help text
- YouTube's PO token and SABR behaviour, with clients switching to `tv`
  - **Source:** secondary blogs
  - **Date:** undated
  - **Verdict:** unconfirmed; the first pass read the 2026.11.23 source for this
- `-f ba/b` is the safer selector
  - **Source:** not checked
  - **Date:** undated
  - **Verdict:** unconfirmed

## Gaps

- OpenASR wasn't run. Whether it picks Metal for Parakeet on the mini, how fast it is next to
  mlx-audio, how it queues requests, and how good its speaker labels are all need the mini.
- OpenASR has had no release since 2026-09-11 and no push since 2026-10-30, after a very busy four
  months. One person wrote nearly all of it.
- No shared scoring basis across FluidAudio, pyannote and OpenASR's diarisation.
- The leaderboard numbers differ between the two passes, and neither was checked against the
  results file.
- Still no evidence on Australian English or long meetings for any model.
