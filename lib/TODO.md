- TODO: implement MIDI program change, should be per pattern and only sends when the pattern plays the first time. If it is dequeued and requeued then it sends the program change again. It is only avaialble when a MIDI instrument is assigned to the pattern. 
- FIXED: Oilcan load kit doesnt work
- FIXED: If i touch E2 then it flashes the Oilkit selection screen if I have one instrument with oilcan selected and have pressed CTRL+O in the instrument screen

- TODO: I need a "copy timbre" and "paste timbre" function for oilcan, like was avaialble previously.

- TODO: I need to be able to clone a pattern and an instrument!!

- TODO: press SHIFT + CTRL + BACKSPACE it permenantely deletes a pattern.
 
- TODO: add master out level in Mixer (OUTPUT level in the LEVELS menu that is default for Norns)
- TODO: Add control for audio in AMPL/R for mixer view (found in params_audioin())

- TODO: check feasability for adding Mutable Braids as a clade, preferably without external libraries and if too complex then just add the FOLD and SYNC square engines. 

- DONE: add help screen that shows the shortcodes when user presses ctrl+H in the pattern screen.

- TODO QOL: MIDI device hot plugging not available, even if I plug in a midi device after starting script and adding it via Norns SYSTEM it doesn't show up as a device in the script. Check feasability but don't do any code changes. 


FOR LATER once the script has matured:
TODO: For step 8 (project save and load) I need the basic project save and load to just keep the samples where they are located on norns. 

TODO: For step 8 WHen I select ARCHIVE (rename it to BUNDLE) then it bundles the project, with samples and their .cursor files into a zip  that I can move between Norns devices and load into a project. When I load a Bundle it extracts it and moves the project, samples and cursors to the same location as it was on the Norns that did the bundle. 






- - ON HOLD (2026-12-08): live synth parameters. Changes to instrument settings (knobs, Instrument screen, LFOs, shortcodes)
  only reach the engine for 7 fields (volume, pan, filter, drive, compression, reverb/delay send) on 5 types
  (LIVE_FIELDS / LIVE_TYPES in lib/track.lua); everything else waits for the next note. Plan:
    - per-type live map (field -> engine arg name + conversion) replacing LIVE_FIELDS/LIVE_TYPES; track:set pushes
      every mapped field via engine.synth_set, so shortcodes, knobs, edits and LFOs all go live at once
    - add Lag to settable SynthDef args (filter, amp, ...) against zipper noise
    - dx7_set changes every DX7 voice on all tracks: make it per track (DX7.scd)
    - MIDI type: send midi_cc as soon as it changes
    - not live by nature: synth/preset/sample choice, slicing, bpm/stretch, envelope type, attack once passed
    - check retriggered notes are registered with synthWatch
  Open questions: should shortcodes also change notes already ringing? include the DX7 fix? all types at once or a
  few first? mark live fields on the Instrument screen? Engine changes need SYSTEM > RESTART.