-- bounce (CTRL+B on a slot of the Project screen), one slot at a time.
--
-- A slot of a sound the norns makes: the slot plays once from its pattern's start and its track is
-- recorded for the pattern's length, dry (before the reverb, the delay and the flanger it sends to,
-- and before the sidechain; the engine's rec_track_start / rec_track_stop, as the Record page's
-- "track" source). The take becomes the sample of a new clip instrument, and a new, empty pattern
-- with that clip takes the pattern's place in the slot. The pattern and its instrument stay in the
-- project: the slot can go back to the old pattern's number. In real time, 60 seconds at most.
--
-- A slot of a MIDI instrument: the pattern is written as a .mid file (format 0) in
-- data/zyxdrasil/midi/, at once, and the slot stays as it is. Notes as the track would play them
-- (transpose, scale, swing, the note's v, n, y, x and its j<cc>!<value>), the pattern's program
-- change, and the instrument's cc rows as they stand (an LFO on a row is not in the file). A note's
-- chance (q) is rolled once: the file is one pass.
-- A MIDI instrument with its audio input on: asks each time, M the .mid file, A the audio.
--
-- ESC (or CTRL+B again) ends a bounce that waits or records; nothing is kept.
local Bounce={}

Bounce.MAX_SECONDS=60
local PPQ=96 -- ticks a quarter note in the file: 4 a pulse
local st=nil -- {state="ask"|"armed"|"recording"|"writing",t=,row=,ptn=,pulses=,...}

local function hex2(n)
  return string.format("%02X",n)
end

function Bounce.active()
  return st~=nil
end

function Bounce.state()
  return st~=nil and st.state or nil
end

-- the instrument a slot's pattern plays: its own, or the one its track has loaded
local function slot_instrument(t,ptn)
  if ptn.instrument~=nil and ptn.instrument>0 and instruments[ptn.instrument]~=nil then
    return instruments[ptn.instrument]
  end
  return instruments[tracks[t].loaded_inst]
end

local function project_name()
  return (projectfile_~=nil and projectfile_.current) or "untitled"
end

-- the .mid file ---------------------------------------------------------------

function Bounce.midi_folder()
  return _path.data.."zyxdrasil/midi/"
end

-- a note's codes, the ones that change what goes out as MIDI
local function note_mods(d)
  local mods={}
  for _,m in ipairs(d.mods or {}) do
    local letter,val=m[1],m[2]
    if letter=="j" and type(val)=="string" and val:find("!") then
      local cc,x=val:match("^(%d+)!(.+)$")
      local v=x~=nil and (tli.numdashcomr(x) or tonumber(x)) or nil
      if cc~=nil and tonumber(v)~=nil and tonumber(cc)<=127 then
        mods.cc=mods.cc or {}
        table.insert(mods.cc,{tonumber(cc),util.clamp(math.floor(tonumber(v)),0,127)})
      end
    elseif letter=="q" and type(val)=="string" and val:find("!") then
      local chance=val:match("^(.-)!%d+$")
      mods.q=(chance~=nil and chance~="") and (tli.numdashcomr(chance) or tonumber(chance)) or 100
    elseif letter~="m" then
      mods[letter]=tli.numdashcomr(val) or val
    end
  end
  return mods
end

-- the song of a pattern on track t: what MidiFile.encode takes. inst: the MIDI instrument
function Bounce.midi_song(t,ptn,inst)
  local tr=tracks[t]
  local get=function(f) return instrument_.value(inst,f) end
  local ch=util.clamp(math.floor(tonumber(get("midi_ch")) or 1),1,16)
  local gate=tonumber(get("gate_note")) or 0
  -- with audio on, volume is the input's level: the velocity only follows the note's v
  local audio=(tonumber(get("midi_audio")) or 1)>1
  local vol_db=audio and 0 or (params:get(t.."db")+(tonumber(get("volume")) or 0))
  local n=ptn:pulses(tr)
  local tick=PPQ/24
  local events={}
  local function ev(at,kind,a,b)
    table.insert(events,{t=at*tick,kind=kind,a=a,b=b,ch=ch})
  end
  local pc=ptn.midi_pc
  if pc~=nil and (pc.program or 0)>=1 then
    if (pc.msb or -1)>=0 then ev(0,"cc",0,pc.msb) end
    if (pc.lsb or -1)>=0 then ev(0,"cc",32,pc.lsb) end
    ev(0,"pc",pc.program-1)
  end
  if get("midi_cc_enable")==1 then
    for k=1,4 do
      local num=tonumber(get("midi_cc"..k)) or -1
      local value=util.clamp(tonumber(get("midi_cc"..k.."_val")) or 64,0,127)
      if num==MIDI_CC_BEND then
        ev(0,"bend",value<=64 and math.floor(value/64*8192+0.5) or math.floor(8192+(value-64)/63*8191+0.5))
      elseif num==MIDI_CC_AFTERTOUCH then
        ev(0,"pressure",value)
      elseif num>=0 then
        ev(0,"cc",num,value)
      end
    end
  end
  local notes=0
  for i=1,n do
    local at=(i-1)+swing_delay(i)
    for _,d in ipairs((ptn.track or {})[i] or {}) do
      local mods=note_mods(d)
      local note=d.m
      if note~=nil then
        note=tr:note_in_scale(note+(tonumber(mods.y) or params:get(t.."transpose")))
      end
      if note~=nil and math.random(0,100)<=(tonumber(mods.q) or params:get(t.."probability")) then
        note=util.clamp(math.floor(note+(tonumber(mods.n) or params:get(t.."pitch"))+0.5),0,127)
        if get("midi_cc_enable")==1 then
          for _,c in ipairs(mods.cc or {}) do
            ev(at,"cc",c[1],c[2])
          end
        end
        local dur=gate>0 and gate or (d.duration or 1)
        local trigs=math.max(1,math.floor(tonumber(mods.x) or 1))
        for k=1,trigs do
          local vel=util.linlin(-48,12,0,127,vol_db+(tonumber(mods.v) or 0)*(k>1 and (k+1) or 1))
          if vel>0 then
            local on=at+(k-1)*dur/trigs
            if on<n then
              ev(on,"note_on",note,math.max(1,math.floor(vel+0.5)))
              ev(math.min(on+dur/trigs,n),"note_off",note)
              notes=notes+1
            end
          end
        end
      end
    end
  end
  return {ppq=PPQ,tempo=clock.get_tempo(),length=n*tick,events=events},notes
end

function Bounce.write_mid(t,row)
  local pn=track_patterns[t][row]
  local ptn=patterns[pn]
  local song,notes=Bounce.midi_song(t,ptn,slot_instrument(t,ptn))
  if notes==0 then
    show_message("no notes: no file")
    return false
  end
  util.make_dir(Bounce.midi_folder())
  local name=string.format("%s-P%s.mid",project_name(),hex2(pn))
  local ok,why=midifile_.write(Bounce.midi_folder()..name,song)
  show_message(ok and string.format("%s: %d notes, in data/zyxdrasil/midi",name,notes) or why,4)
  return ok
end

-- the audio ---------------------------------------------------------------------

function Bounce.audio_folder()
  local name=projectfile_~=nil and projectfile_.current or nil
  if name~=nil then
    return projectfile_.samples_dir(name) -- with the project: a bundle takes it along
  end
  return _path.audio.."zyxdrasil/bounces/"
end

-- sample players write to their track's bus 20 dB down (as lib/recorder.lua allows for); the
-- track's own volume is taken out, since the clip plays on the same track, at that volume again
local function record_gain(t)
  local ty=tracks[t].v_type
  local g=(ty==TYPE_DRUM or ty==TYPE_MELODIC or ty==TYPE_CLIP) and 10 or 1
  local db=params:get(t.."db")
  return g*10^(util.clamp(-db,-24,30)/20)
end

function Bounce.arm(t,row)
  local pn=track_patterns[t][row]
  local ptn=patterns[pn]
  local tr=tracks[t]
  if recorder~=nil and recorder:busy() then
    show_message("the record page is busy")
    return
  end
  local n=ptn:pulses(tr)
  local secs=n*clock.get_beat_sec()/24
  if n<=0 then
    show_message("empty pattern: nothing to bounce")
    return
  elseif secs>Bounce.MAX_SECONDS then
    show_message(string.format("%d s: over %d, not bounced",util.round(secs),Bounce.MAX_SECONDS))
    return
  end
  st={state="armed",t=t,row=row,ptn=pn,pulses=n}
  local playing=params:get("play")==1 and tr.CurrentPtn==row
  if not playing then
    tr:playPtn(row)
  end
  if params:get("play")==0 then
    play()
  end
  show_message("bounce: waits for the pattern's start",3)
end

function Bounce.cancel(quiet)
  if st~=nil and st.state=="recording" then
    engine.rec_track_stop("",0)
  end
  if st~=nil and not quiet then
    show_message("bounce ended: nothing kept")
  end
  st=nil
end

local function begin()
  engine.rec_track_start(tostring(st.t),record_gain(st.t),0)
  st.state="recording"
  st.start_pulse=transport_pulse
  st.tempo=clock.get_tempo()
  show_message(string.format("bouncing P%s...",hex2(st.ptn)),st.pulses*clock.get_beat_sec()/24)
end

-- the take is a file: a clip instrument with it, and a pattern with that clip into the slot
function Bounce.done(s)
  local n=instrument_.free_number()
  local pn=pattern_.free_number()
  if n==nil or pn==nil then
    show_message(n==nil and "no free instrument: the file is kept" or "no free pattern: the file is kept",4)
    return false
  end
  local old=patterns[s.ptn]
  local inst=get_instrument(n)
  instrument_.set_type(inst,TYPE_CLIP)
  inst.name="bounce"..hex2(s.ptn)
  instrument_.set_value(inst,"bpm",s.tempo) -- the loop is the pattern's length, and follows the tempo
  instrument_.load_sample(inst,s.path,json.encode({cursors={0,s.secs}}))
  patterns[pn]=pattern_:new{id=pn}
  patterns[pn].instrument=n
  if old~=nil and type(old.follow)=="table" then
    -- the slot goes on to the same rows as before
    patterns[pn].follow={}
    for k,v in pairs(old.follow) do
      patterns[pn].follow[k]=v
    end
  end
  if track_patterns[s.t][s.row]==s.ptn then
    track_patterns[s.t][s.row]=pn
    local tr=tracks[s.t]
    if params:get("play")==1 and tr.CurrentPtn==s.row then
      tr:playPtn(s.row) -- it plays the slot: the clip takes over at the next launch
    end
  end
  if autosave_touch~=nil then
    autosave_touch()
  end
  show_message(string.format("bounced: P%s is now P%s, clip I%s",hex2(s.ptn),hex2(pn),instrument_.hex(n)),4)
  return true
end

local function finish()
  local s=st
  s.secs=util.clamp(s.pulses*60/s.tempo/24,0,Bounce.MAX_SECONDS)
  util.make_dir(Bounce.audio_folder())
  s.path=string.format("%s%s-P%s-%s.wav",Bounce.audio_folder(),project_name(),hex2(s.ptn),os.date("%H%M%S"))
  os.remove(s.path)
  engine.rec_track_stop(s.path,s.secs)
  s.state="writing"
  -- the engine writes in the background: the file is whole once its size stops changing
  clock.run(function()
    local size,tries=nil,0
    while st==s do
      clock.sleep(0.2)
      tries=tries+1
      local f=io.open(s.path,"rb")
      local now=f~=nil and f:seek("end") or nil
      if f~=nil then
        f:close()
      end
      if now~=nil and now>44 and now==size then
        st=nil
        Bounce.done(s)
        return
      end
      size=now
      if tries>75 then
        st=nil
        show_message("bounce: the file was not written")
        return
      end
    end
  end)
end

-- a track's pattern starts (again) (track:emit, before its first notes)
function Bounce.pattern_edge(t)
  if st==nil or t~=st.t or params:get("play")==0 then
    return
  end
  if st.state=="armed" and tracks[t].CurrentPtn==st.row and track_patterns[t][st.row]==st.ptn then
    begin()
  elseif st.state=="recording" then
    finish()
  end
end

-- the clock loop, every pulse, after the tracks
function Bounce.pulse()
  if st==nil or (st.state~="armed" and st.state~="recording") then
    return
  end
  if params:get("play")==0 then
    Bounce.cancel() -- the transport stopped
  elseif st.state=="recording" and transport_pulse-st.start_pulse>=st.pulses then
    finish() -- the track stopped or went elsewhere before its pattern came round again
  elseif st.state=="armed" and track_patterns[st.t][st.row]~=st.ptn then
    Bounce.cancel() -- the slot was changed while it waited
  end
end

-- the keys --------------------------------------------------------------------

-- CTRL+B on slot (t,row)
function Bounce.key(t,row)
  if st~=nil then
    if st.state=="writing" then
      show_message("bounce: writing the file")
    else
      Bounce.cancel()
    end
    return
  end
  local pn=track_patterns[t][row] or 0
  local ptn=patterns[pn]
  if pn==0 or ptn==nil then
    show_message("no pattern in the slot")
    return
  end
  local inst=slot_instrument(t,ptn)
  local ty=inst~=nil and inst.type or tracks[t]:type()
  if ty==TYPE_CROW then
    show_message("crow: nothing to bounce")
  elseif ty==TYPE_MIDI and inst~=nil then
    if (tonumber(instrument_.value(inst,"midi_audio")) or 1)>1 then
      st={state="ask",t=t,row=row,ptn=pn}
      show_message("bounce: M .mid file, A audio clip, ESC",8)
    else
      Bounce.write_mid(t,row)
    end
  else
    Bounce.arm(t,row)
  end
end

-- true when the key was the bounce's
function Bounce.keyboard(k,v)
  if st==nil then
    return false
  end
  if st.state=="ask" then
    if v==1 then
      local t,row=st.t,st.row
      if k=="M" then
        st=nil
        Bounce.write_mid(t,row)
      elseif k=="A" then
        st=nil
        Bounce.arm(t,row)
      elseif k=="ESC" or k=="CTRL+B" then
        st=nil
        show_message("not bounced")
      end
    end
    return true
  end
  if k=="ESC" and st.state~="writing" then
    if v==1 then
      Bounce.cancel()
    end
    return true
  end
  return false
end

return Bounce
