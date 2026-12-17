-- recording notes into a pattern: the grid's note page (REC) or CTRL+R on the Pattern screen arms the
-- selected track's slot; recording starts when that pattern next starts, runs one pass, and writes
-- the notes played on the track (grid, MIDI keyboard) into the pattern's text, on a grid of STEP
-- pulses: one line per beat, chords together (c4e4g4), held notes as -, velocity as v in dB. The old
-- text goes into the editor's history first, so CTRL+Z on the Pattern screen brings it back.
--   armed      REC blinks; an empty slot gets a new pattern, an empty pattern a bar of rests, so it
--              plays; the slot is queued unless it's already playing
--   recording  REC lit; REC (or CTRL+R) again ends it now, else it ends when the track's next
--              pattern starts
local NoteRec={}

NoteRec.STEP=6 -- pulses per recorded step: 16ths
NoteRec.state=nil -- nil, "armed" or "recording"

local NAMES={"c","c#","d","d#","e","f","f#","g","g#","a","a#","b"}
local EMPTY_BAR=". . . . p24\n. . . .\n. . . .\n. . . .\n" -- one bar of rests in 16ths

local rec={} -- t, row, n (pattern), start (beats), len (pulses), events, open (note -> event)

local function pattern_at(t,row)
  local n=track_patterns[t][row]
  return n,(n~=nil and n~=0) and patterns[n] or nil
end

local function is_hex(ptn)
  local it=ptn:instrument_type()
  return it==TYPE_DRUM or it==TYPE_OILCAN
end

-- REC on the grid, CTRL+R on the Pattern screen: arm, or cancel the arming, or end the recording
function NoteRec.toggle(t,row)
  if NoteRec.state=="recording" then
    NoteRec.finish()
  elseif NoteRec.state=="armed" then
    NoteRec.state=nil
    show_message("record off")
  else
    NoteRec.arm(t,row)
  end
end

function NoteRec.arm(t,row)
  local n,ptn=pattern_at(t,row)
  if ptn==nil then
    project_.new_slot_pattern(t,row)
    n,ptn=pattern_at(t,row)
    if ptn==nil then
      return -- no free pattern (the message is shown)
    end
  end
  if ptn.tli==nil or (ptn.tli.pulses or 0)<=0 then
    ptn:load_text(EMPTY_BAR) -- an empty pattern doesn't play: give it a bar to record over
  end
  rec={t=t,row=row,n=n}
  NoteRec.state="armed"
  local tr=tracks[t]
  if not (params:get("play")==1 and tr.CurrentPtn==row) then
    queue_slot(t,row,true)
  end
  show_message(string.format("rec armed: T%d P%02X",t,n))
end

-- track:pattern_start: the armed pattern starting begins the recording; the track's next pattern
-- start ends it
function NoteRec.pattern_started(tr,ptn)
  if NoteRec.state=="armed" and tr.id==rec.t and ptn.id==rec.n and tr.CurrentPtn==rec.row then
    NoteRec.state="recording"
    rec.start=clock.get_beats()
    rec.len=ptn.tli.pulses
    rec.events={}
    rec.open={}
    show_message(string.format("recording P%02X",rec.n))
  elseif NoteRec.state=="recording" and tr.id==rec.t then
    NoteRec.finish()
  end
end

-- the pulse in the pattern now, from the recording's start
local function now_pulse()
  return (clock.get_beats()-rec.start)*24
end

-- a note played on track t (grid or MIDI keyboard), as a pattern writes it
function NoteRec.note_on(t,note,vel)
  if NoteRec.state~="recording" or t~=rec.t or note==nil then
    return
  end
  local e={note=note,vel=vel or 127,on=now_pulse()}
  if e.on>=rec.len then
    return
  end
  table.insert(rec.events,e)
  if rec.open[note]~=nil then
    rec.open[note].off=e.on
  end
  rec.open[note]=e
end

function NoteRec.note_off(t,note)
  if NoteRec.state~="recording" or t~=rec.t or rec.open[note]==nil then
    return
  end
  rec.open[note].off=math.min(now_pulse(),rec.len)
  rec.open[note]=nil
end

-- the transport or the track stopped while recording: keep what was played
function NoteRec.check()
  if NoteRec.state=="recording" then
    local tr=tracks[rec.t]
    if params:get("play")==0 or tr.CurrentPtn==nil then
      NoteRec.finish()
    end
  end
end

-- the text for the notes: events {note,vel,on,off} in pulses, len pulses long, hex for drum and
-- oilcan (note = digit+1)
function NoteRec.text(events,len,hex)
  local step=NoteRec.STEP
  for _,s in ipairs({6,4,3,2,1}) do
    if len%s==0 then
      step=s
      break
    end
  end
  local n=math.max(math.floor(len/step),1)
  local starts={} -- step -> {notes={note=true}, vel=max}
  local held_to={} -- step -> true: a note is held over this step
  for _,e in ipairs(events) do
    local s=math.floor(e.on/step+0.5)%n -- a note just before the end goes to the start
    local steps=math.max(math.floor(((e.off or len)-e.on)/step+0.5),1)
    local last=math.min(s+steps,n)-1
    starts[s]=starts[s] or {notes={},vel=0}
    starts[s].notes[e.note]=true
    starts[s].vel=math.max(starts[s].vel,e.vel)
    for i=s+1,last do
      held_to[i]=true
    end
  end
  local cells={}
  for i=0,n-1 do
    local st=starts[i]
    if st~=nil then
      local list={}
      for note,_ in pairs(st.notes) do
        table.insert(list,note)
      end
      table.sort(list)
      local name=""
      for _,note in ipairs(list) do
        if hex then
          name=name..string.format("%x",util.clamp(note-1,0,15))
        else
          name=name..NAMES[note%12+1]..(note//12-1)
        end
      end
      local db=math.floor(20*math.log(util.clamp(st.vel,1,127)/127,10)+0.5)
      cells[#cells+1]=db~=0 and (name.." v"..db) or name
    elseif held_to[i] and not hex then
      cells[#cells+1]="-"
    else
      cells[#cells+1]="."
    end
  end
  -- one line per beat; the first line sets the pulses per line, a short last line its own
  local per=math.max(math.floor(24/step),1)
  local lines={}
  for i=1,#cells,per do
    local line=table.concat(cells," ",i,math.min(i+per-1,#cells))
    local count=math.min(per,#cells-i+1)
    if i==1 then
      line=line.." p"..(per*step)
    end
    if count<per then
      line=line.." p"..(count*step)
    end
    table.insert(lines,line)
  end
  return table.concat(lines,"\n").."\n"
end

-- write the recording into the pattern; the old text stays in the editor's history (CTRL+Z)
function NoteRec.finish()
  local was=NoteRec.state
  NoteRec.state=nil
  if was~="recording" then
    return
  end
  for _,e in pairs(rec.open) do
    e.off=rec.len
  end
  local ptn=patterns[rec.n]
  if ptn==nil then
    return
  end
  if #rec.events==0 then
    show_message("nothing recorded")
    return
  end
  local text=NoteRec.text(rec.events,rec.len,is_hex(ptn))
  local vt=ptn.states[STATE_VTERM]
  local old=vt:get_text()
  for i=vt.history_pos+1,#vt.history do
    vt.history[i]=nil
  end
  if vt.history[#vt.history]~=old then
    table.insert(vt.history,old)
  end
  vt:load_text(text)
  table.insert(vt.history,text)
  vt.history_pos=#vt.history
  vt.history_dirty=false
  ptn:parse_tli()
  show_message(string.format("recorded P%02X: %d notes",rec.n,#rec.events))
end

-- the row armed or recording on track t, else nil (track:live_row)
function NoteRec.armed_row(t)
  if NoteRec.state~=nil and rec.t==t then
    return rec.row
  end
  return nil
end

-- for the grid's REC pad
function NoteRec.level(blink)
  if NoteRec.state=="recording" then
    return 15
  elseif NoteRec.state=="armed" then
    return blink and 12 or 2
  end
  return 4
end

return NoteRec
