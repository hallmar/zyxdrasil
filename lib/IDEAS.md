# zyxdrasil ideas

- ON ICE (2026-12-09): render a project to a stem bundle, like the Dirtywave M8 render. One .wav per track,
  plus master, with the patterns played in the order the Project view gives.
  Feasible as a real-time render only: sequencing lives in the Lua clock, so no faster-than-real-time/NRT render.
  What exists:
    - every track already has its own stereo bus in the engine (bus1-bus10, Engine_zyxdrasil.sc); most synths
      write to it via \outtrack, but today it only feeds the mixer meters
    - recording = one small SynthDef with DiskOut per track bus + master, all started in one server bundle so the
      files are sample-aligned; 9 stereo files at 48 kHz/24-bit is about 2.6 MB/s (~160 MB per song minute)
    - transport_pulse / launch quantize give a clean start: reset, launch, start recording on the same pulse
  What needs work:
    - track buses are a meter tap, not a stem: no reverb, delay, master compressor or sidechain ducking
    - inconsistent levels: sample players (slice0/slice1/playerInOut) send snd/10 before volume, other synths
      send after volume; make every synth send the same post-volume signal
    - oilcan and mx.samples never write to the track bus (their mixer meters are probably dead too)
    - MIDI and crow tracks make no audio, nothing to render
    - shared reverb/delay: either render reverb.wav + delay.wav as extra stems (cheap), or one pass per track
      soloed recording the master (exact incl. ducking, 8x the song length)
    - no fixed song order like M8 song rows: follow actions decide the next pattern (chance/any/other are
      random), so a render is one take of live playback. Needs a start (row 1 or SPACE marks), an end (all
      tracks stopped, plus a max length in bars as a safety) and a few seconds of tail
    - optional "song mode" (all tracks step down one row together) if exact M8 behaviour is wanted
    - CPU glitches get recorded; engine changes need SYSTEM > RESTART
  Files: in the project folder (roadmap step 8), e.g. <project>/render-<date>/T1-<instrument>.wav ... master.wav,
  so this fits after step 8.

## ON ICE (2026-12-10): SH-101-style mono synth clade

Only built-in SuperCollider UGens, no external libraries (mi-UGens/Braids was dropped as too complex).
- VCO: band-limited Saw.ar + Pulse.ar (PWM: manual / LFO / env), sub as Pulse.ar at 1/2 or 1/4 pitch
  (square -1 oct, square -2 oct, 25% pulse -2 oct), WhiteNoise, range 16'/8'/4'/2'
- VCF: MoogFF (core 24 dB ladder) + a little tanh drive; env amount, LFO amount, keyboard follow
- ENV: one ADSR (snappy curves); VCA from env or gate; trigger gate / gate+trig / LFO
- LFO: tri, square, random (Latch on noise), noise; to pitch, PWM, filter
- portamento off / on / auto (only when notes overlap), Lag on pitch
- one persistent voice per track (notes set pitch/gate) for true legato, glide and env retrigger modes;
  frees itself after a while of silence. Helps live params/LFOs too: one set per change.
- type number 2 (old DX7 slot); neutral name in the script, not "SH-101" (Roland's name)
- ~28 fields; knobs cutoff, resonance, env amount, decay; shortcodes i cutoff, j resonance, k attack,
  l release, N glide, h gate. Script arps/chains replace the 101's arp/sequencer.
- caveats: not an exact analogue match (tune by ear on norns); limiter/soft clip for high resonance;
  monophonic (chords play one note); ~100 lines engine + ~60 Lua; engine change needs SYSTEM > RESTART.
- open questions: persistent voice ok? name? all fields or a core set first? self-oscillating resonance
  (with limiter) or capped?
