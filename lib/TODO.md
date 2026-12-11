- DONE: implement MIDI program change, should be per pattern and only sends when the pattern plays the first time. If it is dequeued and requeued then it sends the program change again. It is only avaialble when a MIDI instrument is assigned to the pattern. 
- FIXED: Oilcan load kit doesnt work
- FIXED: If i touch E2 then it flashes the Oilkit selection screen if I have one instrument with oilcan selected and have pressed CTRL+O in the instrument screen

- TODO: I need a "copy timbre" and "paste timbre" function for oilcan, like was avaialble previously.

- DONE: I need to be able to clone a pattern

- DONE: press SHIFT + CTRL + BACKSPACE it permenantely deletes a pattern.

- DONE: clone instrument!

- DONE: CTRL+SHIFT+RIGHT = unused pattern

- DONE: Revise reverb again... doesnt sound that good for pads lol

- DONE: FX settings with CTRL+K for second time 

- maybe: Same logic with instruments, need to do ctlrshiftright to create new instrument??

- DONE: add master out level in Mixer (OUTPUT level in the LEVELS menu that is default for Norns)
- DONE: Add control for audio in AMPL/R for mixer view (found in params_audioin())

 - DONE: Add syncussion clone into TONIC slot.

 - DONE: CTRL+R in DRUM or MELODIC clades opens up a recording menu. Can record directly from input, either mono or stereo. ENTER enables recording, ENTER stops it again. After recording you can choose start and stop for trimming and then assign it to the clade.

 - DONE: unify control for melodic, drum and recording sample view and adjustment. NEW mapping:
 CTRL+RIGHT/LEFT changes which cursor it is
 SHIFT+RIGHT/LEFT changes the location in big steps
 RIGHT/LEFT changes the location in small steps

- DONE: add help screen that shows the shortcodes when user presses ctrl+H in the pattern screen.

- DONE: MIDI device hot plugging not available, even if I plug in a midi device after starting script and adding it via Norns SYSTEM it doesn't show up as a device in the script. Check feasability but don't do any code changes. 

TODO: DJ style filter for each track
TODO: DJ style filter for the master (or global control for all DJ filters of tracks)
TODO: Add chorus or flanger as FX?
TODO: 
