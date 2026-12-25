# Remote play on the LCD Steam Deck

- **Question:** "yeah goodish.... but still on like the lowest quality settings in moonlight I could do... taking a step back can you use research skill and look critically on how we have moonlight/sunshine setup and make sure its done right for me to be playing games remotely?"
- **Researched:** 2026-12-25, quick, by Web Agents, with a second pass through the release sources and a read-only check of both machines.

## Where to start

Try **1280×800, 60 fps, 12 Mbps** in Moonlight. Keep automatic codec and
decoder selection, which negotiated hardware HEVC at both ends. Keep frame
pacing off. Leave Moonlight V-Sync on for the first run. For GTA VI,
leave Low Latency on GPU Wait and Frame Generation off for this test.
GPU Wait helped a little. That doesn't explain all the steering delay.

Two settings can make a retest misleading:

- The Deck had automatic bitrate adjustment off. Changing FPS alone would
  leave the slider at 5 Mbps. Set the bitrate explicitly after the frame rate.
- [The launcher](../../hosts/desktop/modules/sunshine.nix) sets both the
  virtual monitor's refresh and GTA's frame cap when it starts the app.
  Save and quit GTA normally, then launch it again. Resume can negotiate a
  new stream without rebuilding the 30 Hz display or changing the game's cap.
  Steam uses the same display setup, but not GTA's game settings.

Check the same drive and a short aim test for more than one five-minute
scan interval. Select + L1 + R1 + X toggles Moonlight's stats. Check for
roughly 60 incoming and rendered fps **in motion**, near-zero network and
jitter drops, and no sustained increase in round-trip time over the prior
30 ms. Check the game separately. Delivered frames need not be unique.
If the controls still feel late, compare the same fast camera movement in
a second game launched through Steam at the same settings. That keeps
the stream unchanged while taking PengVIn out of the test.

If motion still looks blocky and those numbers hold, try 15 Mbps. Leave
at least 1 Mbps spare on the home upload and allow for competing traffic
at both ends. If loss or delay rises, try 10, then 8 Mbps at 60 fps. Those
steps are test points, not measured limits. For late controls on a clean
stream, compare Moonlight V-Sync off at the same bitrate. Revert if motion
gets worse. Don't change the Gamescope limiter at the same time.

## What the machines showed

These are samples from 25 December, not a benchmark. Each row pairs a
completed Moonlight session with the corresponding Sunshine encoder log.
The two 60 fps sessions predate the scan fix. There was no new 60 fps
session to compare afterwards.

| Start (Melbourne) | Moonlight Mbps / fps | Video target Mbps | Rendered fps | Network RTT | Drops, network / jitter | Host / decode / queue / render, ms |
| --- | --- | --- | --- | --- | --- | --- |
| 17:15 | 12 / 60 | 8.908 | 59.34 | 30 ms | 0.81% / 0.29% | 4.7 / 0.54 / 1.01 / 9.14 |
| 17:35 | 8 / 60 | 5.708 | 59.24 | 30 ms | 1.05% / 0.24% | 4.5 / 0.53 / 0.97 / 9.53 |
| 18:35 | 5 / 30 | 3.428 | 29.85 | 31 ms | 0.52% / 0.07% | 3.3 / 0.59 / 0.09 / 2.18 |

Dropping to 8 bought no clear improvement. The different scenes and scan
timings prevent attributing the differences to bitrate. The 5 Mbps run
changed frame rate as well. The logged encoder target is neither the
slider value nor measured throughput. At 5 Mbps the video budget works
out to 5000 × 0.8 − 192 − 380 = 3428 kbps. Sunshine caps the last
deduction at a tenth of the remaining budget, rounded down. At 12 it is
12000 × 0.8 − 192 − 500 = 8908 kbps.

- **Desktop.** The wired host captured the headless Hyprland output with
  wlr and used HEVC VA-API on the RX 7900 XTX, not the integrated GPU.
  The capability warning did not prevent capture. Keep this path rather
  than granting KMS privileges. The suggestion to run the virtual display at
  120 Hz relies on newer capture code than this release has. The live output
  and GTA were both at 30 while the Deck panel was at 60 Hz. The launcher
  also forces native rendering over the saved Quality setting. If GTA
  misses 60, test Quality before sacrificing stream resolution.
- **Deck.** Moonlight used VA-API on X11 under Gamescope. Decode took
  well under a millisecond. The Deck's own `vainfo` listed HEVC Main and
  AV1 Profile 0 decode. Advertising a profile does not establish reliable
  decoding. No reason to force AV1 or switch to software.
- **Network.** Tailscale was direct. Moonlight identified the virtual
  interface and its 1280 MTU. Leave packet size on automatic. A measured
  Wi-Fi scan lasted 3.24 seconds. Gateway ping peaked at 326 ms during it.
  With background scanning temporarily stopped for that association,
  the next scheduled window peaked at 11.6 ms and there was no new scan
  for over 30 minutes. Some isolated delayed control messages remained.
  A lasting fix should handle reconnects and restore roaming after play.
- **Input.** Eleven right-stick movements took about 15 to 20 ms from the
  Steam virtual controller to Sunshine's controller. Releases took about
  15 to 17 ms. This excludes physical input, the game and the picture.
  Do not add that leg to Moonlight's round trip as another delay.
  The launcher doesn't disable keyboard and mouse for the Deck, despite
  [the desktop notes](../desktop/README.md#game-streaming). The saved value
  was on. There is no evidence it caused the lag.

## Searched

1. Question, shown to Shane: "How should Moonlight Qt 6.2.0 and Sunshine 2026.914.233613 be configured for responsive remote gaming with a clear picture on a 1280×800 60 Hz Steam Deck over the internet from a Linux AMD host, as of 2026-12-25? Cite primary sources for each answer. 1. What bitrate, headroom and codec make sense for 800p60, and how should they be tested? 2. What client sync, frame pacing, decoding and Gamescope settings affect latency? 3. What should be checked on a Hyprland headless output using wlroots capture and VA-API, including game FPS versus stream FPS? 4. How do Moonlight stats distinguish input, host, network and display delays on a direct VPN path? 5. Which common tweaks or version-specific issues are supported by evidence rather than folklore?"
2. Second round: check the tagged wlr capture loop against newer code, the 1.5× refresh condition and the boundaries of the host timing measurement. Check Deck-specific sync, pacing and limiter advice for X11 with VA-API, plus hardware codec support. Compare those claims with the local driver, negotiated formats and logs.

## Asked

1. Bitrate, headroom and codec: answered for a starting point. The ceiling is a gap.
2. Client sync, pacing and decoding: answered. The fastest Gamescope combination is a gap.
3. Capture, encoder and game timing: answered for the installed builds.
4. Reading the stats: answered. End-to-end latency is a gap.
5. Version-specific advice: answered for the changes considered here.

## Claims

The local observations above come from the Moonlight and Sunshine journals,
the live display mode, the Deck's driver profiles, Tailscale status and the
controller and gateway timing samples. They describe these sessions only.
Dates for tagged source below use the release date.

| Claim | Source | Date | Verdict |
| --- | --- | --- | --- |
| The installed client is Moonlight Qt 6.2.0. Fresh settings default to 1080p rather than the 720p in the desktop notes. | [Release](https://github.com/moonlight-stream/moonlight-qt/releases/tag/v6.2.0), [defaults](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/settings/streamingpreferences.cpp#L125-L129) and Deck executable | 2026-10-04 | confirmed |
| The installed host is Sunshine 2026.914.233613. | [Release](https://github.com/LizardByte/Sunshine/releases/tag/v2026.914.233613) and desktop executable | 2026-09-15 | confirmed |
| Moonlight's 800p60 bitrate default for 4:2:0 is 11 Mbps. It estimates from pixels and fps, not available bandwidth. | [Bitrate function](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/settings/streamingpreferences.cpp#L367-L421) | 2026-10-04 | confirmed. Interpolated factor 5.444 × 2, rounded to 11. |
| Manual bitrate sticks across an FPS change. Use Default restores automatic adjustment. | [FPS control](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/gui/SettingsView.qml#L442-L459), [slider](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/gui/SettingsView.qml#L696-L726) | 2026-10-04 | confirmed |
| V-Sync off risks tearing. Pacing can delay frames. Select + L1 + R1 + X toggles stats. | [Settings](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/gui/SettingsView.qml#L819-L849), [overlay](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/gui/SettingsView.qml#L1808-L1812) | 2026-10-04 | confirmed |
| The logged X11 EGL/GLES path requests swap interval 1 with sync, 0 without. The separate pacer has no X11 sync source. | [EGL](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/streaming/video/ffmpeg-renderers/eglvid.cpp#L576-L609), [pacer](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/streaming/video/ffmpeg-renderers/pacer/pacer.cpp#L268-L304) | 2026-10-04 | confirmed |
| Auto ranks AV1 lower when HEVC has hardware decode here. | [Codec selection](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/streaming/session.cpp#L790-L825) | 2026-10-04 | confirmed |
| A Steam Link developer says the Deck lacks AV1 decode. This driver advertises it. | [Steam Link issue](https://github.com/flathub/com.valvesoftware.SteamLink/issues/79), local VA-API query | 2024-11-06 | confirmed for the comment and local advertisement only. Actual playback untested. |
| Moonlight treats the virtual 1280 MTU link as a VPN and selects 1024-byte video packets on automatic. | [Detection](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/backend/nvcomputer.cpp#L390-L412), [packet choice](https://github.com/moonlight-stream/moonlight-qt/blob/v6.2.0/app/streaming/session.cpp#L1654-L1685) | 2026-10-04 | confirmed |
| Allow at least 1 Mbps below home upload and aim for near-zero network drops. Network latency is round trip. The overlay misses parts of the input and display path. | [Moonlight FAQ](https://github.com/moonlight-stream/moonlight-docs/wiki/Frequently-Asked-Questions) | 2024-03-06 (page edit) | confirmed |
| wlr supports virtual Hyprland outputs. VA-API supports AMD. KMS needs extra privilege. | [Capture and encoder](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/docs/configuration.md#capture) | 2026-09-15 | confirmed |
| Sunshine reserves bandwidth for error correction, audio and overhead. With 20% FEC and normal stereo the three targets match the logs. | [Negotiation](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/rtsp.cpp#L1253-L1277), [FEC default](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/docs/configuration.md#fec_percentage) | 2026-09-15 | confirmed |
| Resume skips the app and its prep commands. A blanket claim that it skips all setup is wrong. | [Launch and resume](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/nvhttp.cpp#L1414-L1536), [app preparation](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/process.cpp#L167-L217) | 2026-09-15 | confirmed for the app only. With no active sessions Sunshine still runs its own display configuration and encoder probe. |
| Caboodle sets refresh and the GTA cap from requested fps, forces native at Deck size and inherits keyboard/mouse and frame generation there. | [Launcher](../../hosts/desktop/modules/sunshine.nix), [notes](../desktop/README.md#game-streaming) at 7a137d06 | 2026-12-24 | confirmed |
| Sunshine 2026.914.233613 uses timed capture. A 120 Hz virtual display won't activate the newer capture path at 60 fps. | [Tagged loop](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/platform/linux/wlgrab.cpp#L367-L380), [later change](https://github.com/LizardByte/Sunshine/pull/5883) | 2026-09-15 and 2026-10-10 | confirmed. Applying the newer 1.5× advice to the installed version is contradicted by the tagged source. |
| Host processing starts at screencopy ready and ends in the sender before transmission. It misses game rendering before that timestamp. | [Ready](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/platform/linux/wayland.cpp#L532-L548), [sender](https://github.com/LizardByte/Sunshine/blob/v2026.914.233613/src/stream.cpp#L1585-L1595) | 2026-09-15 | confirmed |
| Clearing bgscan via D-Bus on the connected network stops the timer live. | [wpa_supplicant source](https://w1.fi/releases/wpa_supplicant-2.12.2.tar.gz), dbus/dbus_new_handlers.c and wpa_supplicant.c | 2026-12-07 | confirmed. Persistence unconfirmed by upstream. Locally the saved profile file still predated the change. |

## Gaps

- The upstream bitrate estimate and sessions before the Wi-Fi fix don't
  establish the sustainable upload or the remote network's capacity.
  No saturation test was run during play.
- The release code shows what Moonlight asks Gamescope to present.
  Neither that nor [the limiter discussion](https://github.com/ValveSoftware/gamescope/issues/474)
  establishes which toggle feels faster here. No measurement captured
  thumb movement through to visible pixels. Traffic sizes can't identify
  the first frame that responded to a stick.
- No controlled run has compared native with Quality at 60 fps, or tested
  a game cap above a lower stream rate. Decoupling the two is worth a trial
  if 30 fps streaming is necessary, not a proven fix.
