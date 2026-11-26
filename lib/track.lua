local track={}
-- TODO 
-- Write the code that allows the user to scroll through the 2D array and use the current INDICATOR variables (where you are located in the array) 
-- for the Project.lua file which handles the UI for the overview of patterns per track. Okay. Next is to map ctrl+p to the correct patterns and create 
-- functions for those calls. 
-- I need:
-- Play pattern (Ctrl+P) , Stop pattern (Ctrl+P again) , Play all patterns at row x (Ctrl+Space) ,
-- Change pattern for slot (Ctrl+Up/Down), remove pattern (CTRL+R)
-- Navigating slots and tracks is done via the 2D array
STATE_VTERM=1
STATE_SAMPLE=2
STATE_LOADSCREEN=3

TYPE_MXSYNTHS=1
TYPE_DX7=2
TYPE_INFINITEPAD=3
TYPE_ZASSERSBY = 4
TYPE_OILCAN = 5
TYPE_MELODIC=6
TYPE_MXSAMPLES=7
TYPE_TONIC=8
TYPE_DRUM=9
TYPE_CROW=10
TYPE_MIDI=11
TYPE_JF=12
TYPE_WSYN=13

function string.split(pString,pPattern)
  local Table={} -- NOTE: use {n = 0} in Lua-5.0
  local fpat="(.-)"..pPattern
  local last_end=1
  local s,e,cap=pString:find(fpat,1)
  while s do
    if s~=1 or cap~="" then
      table.insert(Table,cap)
    end
    last_end=e+1
    s,e,cap=pString:find(fpat,last_end)
  end
  if last_end<=#pString then
    cap=pString:sub(last_end)
    table.insert(Table,cap)
  end
  return Table
end

function track:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function track:init()
  self.cfgPtn_Clipboard = {} -- placeholder for copying pattern!
  self.cfgPtn = patterns[1] -- start with 1 to test
-- create the dumb ass large 2D array, 8x256. This might make 0 fucking sense.
-- plan is that for each track there is a 2D array that represents each track and its POTENTIAL 256 patterns. 
-- TODO Wondering if it might make more sense to adjust the pattern_count dynamically as you add more patterns. Dunno, lets see how it performs. 
  self.track_patterns = {}          -- create the matrix
  -- TODO: somehow store this track_patterns in the PSET for the script
  for i=1,track_count do
    self.track_patterns[i] = {}     -- create a new row
    for j=1,pattern_count do
      self.track_patterns[i][j] = 0
    end
  end
end

function track:scale_build() --this belongs in pattern?
  if params:get(self.id.."scale_mode")==1 then
    local notes={}
    for i=1,127 do
      table.insert(notes,i)
    end
    self.scale_notes=notes
  else
    self.scale_notes=musicutil.generate_scale_of_length(params:get(self.id.."root_note")%12,params:get(self.id.."scale_mode")-1,127)
  end
end

function track:note_in_scale(note)
  local key=string.format("%d_%d_%d",params:get(self.id.."scale_mode"),params:get(self.id.."root_note"),note)
  if self.note_cache[key]==nil then
    if note>self.scale_notes[#self.scale_notes] then
      note=note%#self.scale_notes
    end
    self.note_cache[key]=musicutil.snap_note_to_array(note,self.scale_notes)
  end
  return self.note_cache[key]
end

-- need to change this so it calls functions for the clade currently assigned to the pattern
function track:emit(beat)
  -- activate any lseq notes
  self.cfgPtn.cfgClade.lseq:emit(beat)

  -- turn off any midi notes
  if next(self.cfgPtn.cfgClade.midi_notes)~=nil then
    local to_remove={}
    for note,v in pairs(self.cfgPtn.cfgClade.midi_notes) do
      v.duration=v.duration-1
      if v.duration==0 then
        -- note off
        midi_device[v.device].note_off(note,0,params:get(self.cfgPtn.cfgClade.id.."midi_ch"))
        table.insert(to_remove,note)
      end
    end
    for _,note in ipairs(to_remove) do
      self.cfgPtn.cfgClade.midi_notes[note]=nil
    end
  end
  if params:get(self.cfgPtn.cfgClade.id.."play")==0 then
    do return end
  end
  if self.cfgPtn.cfgClade.tli~=nil and self.cfgPtn.cfgClade.clade~=nil and self.cfgPtn.cfgClade.tli.pulses>0 then
    local i=(beat-1)%self.tli.pulses+1
    if i==1 then
      if self.cfgPtn.cfgClade.loop.arm_play then
        print("track: disarming play")
        self.cfgPtn.cfgClade.loop.arm_play=false
        engine.loop_start(self.cfgPtn.cfgClade.id,params:get("ambisonics")-1)
      elseif self.cfgPtn.cfgClade.loop.arm_rec then
        print("track: disarming rec")
        self.cfgPtn.cfgClade.loop.arm_rec=false
        if self.cfgPtn.cfgClade.tli~=nil and self.cfgPtn.cfgClade.tli.pulses~=nil then
          local duration=self.cfgPtn.cfgClade.tli.pulses/24.0*clock.get_beat_sec()
          local crossfade=duration>0.1 and 0.1 or duration/2
          print("recording "..self.cfgPtn.cfgClade.tli.pulses.." pulses ".." for "..duration.." seconds")
          engine.loop_record(self.cfgPtn.cfgClade.id,duration,crossfade,params:get(self.cfgPtn.cfgClade.id.."clade_type")<TYPE_CROW and 3 or 2)
          -- something with jf / wsyn here?
          self.cfgPtn.cfgClade.loop.arm_play=true
          self.cfgPtn.cfgClade.loop.send_tape=1
        end
      end
    end
    local t=self.cfgPtn.cfgClade.clade[i]
    if t==nil then
      do return end
    end
    -- print("beati",beat,i,self.tli.pulses,json.encode(t))
    for k,d in ipairs(t) do
      -- print(k,json.encode(d))
      local mods={}
      if next(d.mods)~=nil then
        for _,vvv in ipairs(d.mods) do
          k=vvv[1]
          v=vvv[2]
          mods[k]=tli.numdashcomr(v) or v
          if self.cfgPtn.cfgClade.mods[k]~=nil and mods[k]~=nil then
            pcall(
              function()
                self.cfgPtn.cfgClade.mods[k](k=="m" and vvv[2] or mods[k])
              end
            )
          end
        end
      end
      if self.cfgPtn.cfgClade.flag_parsed then
        self.cfgPtn.cfgClade.flag_parsed=nil
      end
      d.duration_scaled=d.duration*(clock.get_beat_sec()/24)
      --print("d.duration_scaled",d.duration_scaled,"d.duration",d.duration)
      local note_to_emit=d.m
      if note_to_emit~=nil then
        -- add transposition to note before getting scale
        note_to_emit=self.cfgPtn.cfgClade:note_in_scale(note_to_emit+params:get(self.cfgPtn.cfgClade.id.."transpose"))
        -- also add check if clade should scroll notes or hex numbers on the left side of screen :)
        self.cfgPtn.cfgClade:scroll_add((params:get(self.cfgPtn.cfgClade.id.."clade_type")==TYPE_DRUM or params:get(self.cfgPtn.cfgClade.id.."clade_type")==TYPE_SOFTSAMPLE 
        or params:get(self.cfgPtn.cfgClade.id.."clade_type")==TYPE_OILCAN) and note_to_emit or string.lower(musicutil.note_num_to_name(note_to_emit)))
      end
      if note_to_emit==nil or params:get(self.id.."mute")==1 then
        do return end
      end
      if math.random(0,100)<=params:get(self.cfgPtn.cfgClade.id.."probability") then
        d.note_to_emit=note_to_emit
        self.play_fn[params:get(self.cfgPtn.cfgClade.id.."clade_type")].note_on(d,mods)
      end
    end
  end
end

-- function track:select(selected) -- I THINK this can be just in the clade file tbh
--   self.selected=selected
--   -- first hide params
--   for k,ps in pairs(self.params) do
--     for _,p in ipairs(ps) do
--       if selected and (k=="shared" or k==params:string(self.id.."clade_type")) then
--       else
--         params:hide(self.id..p)
--       end
--     end
--   end
--   --hide oilcan params first
--   params:hide(self.id.."select_timbre")
--   params:hide(self.id.."trig")
--   for j=1,OILCAN_NUM_TIMBERS do
--     for _,pram in ipairs(params_menu_oilcan) do
--       params:hide(self.id..pram.id..'_'..j)
--     end
--   end
--   --show params specific for oilcan 
--   if(selected and params:string(self.id.."clade_type") == "oilcan") then
--     params:show(self.id.."select_timbre")
--     params:show(self.id.."trig")
--     local p = params:get(self.id.."select_timbre")
--     for _,pram in ipairs(params_menu_oilcan) do
--       params:show(self.id..pram.id..'_'..p)
--     end
--   end

--   -- then show all other params (so that some things can share the same parameters)
--   for k,ps in pairs(self.params) do
--     for _,p in ipairs(ps) do
--       if selected and (k=="shared" or k==params:string(self.id.."clade_type")) then
--         params:show(self.id..p)
--       end
--     end
--   end

  

--   debounce_fn["menu"]={
--     1,function()
--       _menu.rebuild_params()
--     end
--   }
-- end

function track:scroll_add(m)
  for i=1,6 do
    self.scroll[i]=self.scroll[i+1]
  end
  self.scroll[7]=m
end

function track:set_position(pos)
  self.states[STATE_SAMPLE]:set_position(pos)
end


-- base functions
-- TODO: change these so they reflect what the Track.lua file actually does, this should be the functional layer of the Tracker/project UI

function track:keyboard(k,v)
  if k=="TAB" then
    -- if v==1 and (params:get(self.id.."clade_type")==TYPE_DRUM or params:get(self.id.."clade_type")==TYPE_MELODIC) then
    --   if self.state==STATE_VTERM then
    --     self.state=STATE_SAMPLE
    --   else
    --     self.state=STATE_VTERM
    --   end
    -- elseif v==1 and params:get(self.id.."clade_type")==TYPE_SOFTSAMPLE then
    --   if self.state>1 then
    --     self.state=1
    --     softcut.phase_quant(params:get(self.id.."sc"),2)
    --     softcut.phase_quant(params:get(self.id.."sc")+3,2)
    --   else
    --     self.state=STATE_SOFTSAMPLE
    --     softcut.phase_quant(params:get(self.id.."sc"),0.1)
    --     softcut.phase_quant(params:get(self.id.."sc")+3,0.1)
    --   end
    -- end
    do return end
  elseif k=="CTRL+M" then
    if v==1 then
      params:set(self.id.."mute",1-params:get(self.id.."mute"))
      show_message((params:get(self.id.."mute")==1 and "muted" or "unmuted").." clade "..self.id)
    end
    do return end
  elseif k=="CTRL+UP" then
    if v==1 then
    -- change clade for the slot/pattern?
    end
    do return end
  elseif k=="CTRL+DOWN" then
    if v==1 then
    -- change clade? 
    end
    do return end
  elseif k=="CTRL+LEFT" then
    if v==1 then
      if self.track_patterns[TP_x][TP_y] > 1 then 
        self.track_patterns[TP_x][TP_y] = self.track_patterns[TP_x][TP_y]-1
      end
    end
    print(self.TP_y)
    do return end
  elseif k=="DOWN" then
    if(self.TP_y > 1) then
      self.TP_y = self.TP_y - 1
    end
    do return end
  elseif k=="LEFT" then
    if(self.TP_y > 1) then
      self.TP_y = self.TP_y - 1
    end
    do return end
  elseif k=="RIGHT" then
    if(self.TP_y < 8) then
      self.TP_y = self.TP_x + 1
    end
    do return end
  elseif k=="CTRL+SHIFT+C" then
    -- copy pattern in Project view 
    do return end
  elseif k=="CTRL+SHIFT+P" then
    -- paste pattern in Project view
    do return end
  elseif k=="CTRL+RIGHT" then
    if v==1 then
      if self.track_patterns[TP_x][TP_y]< 256 then 
        self.track_patterns[TP_x][TP_y] = self.track_patterns[TP_x][TP_y]+1
      end
    end
    do return end
  elseif k=="BACKSPACE" then
    if v==1 then
      self.track_patterns[TP_x][TP_y] = 0
    end
    do return end
  elseif k=="DOWN" then
    if v==1 then
      if(TP_y < 256) then
        TP_y = TP_y + 1 --lower we go in tracker, higher the number.
            print(TP_y%7)
    print(TP_y%6)
    print(TP_y+6)
      end
    end
    do return end
  elseif k=="UP" then
    if v==1 then
      if(TP_y > 1) then
        TP_y = TP_y - 1
            print(TP_y%7)
    print(TP_y%6)
    print(TP_y+6)
      end 
    end
    do return end
  elseif k=="LEFT" then
    if v==1 then
      if(TP_x > 1) then
        TP_x = TP_x - 1
      end
    end
    do return end
  elseif k=="RIGHT" then
    if v==1 then
      if(TP_x < 8) then
        TP_x = TP_x + 1
      end
    end
    do return end
  elseif k=="CTRL+SHIFT+C" then
    if v==1 then
    -- copy pattern in Project view 
    end
    do return end
  elseif k=="CTRL+SHIFT+P" then
    if v==1 then
    -- paste pattern in Project view
    end
    do return end
  elseif k=="SHIFT+ENTER" then
    if v==1 then
    -- select pattern for playing
    end
    do return end
  elseif k=="SHIFT+P" then
    if v==1 then
    -- play/stop selected patterns
    end
    do return end
  end
  
  self.states[self.state]:keyboard(k,v)
end

function track:enc(k,d)
  self.states[self.state]:enc(k,d)
end

function track:key(k,z)
  self.states[self.state]:key(k,z)
end

function track:redraw()
  self.states[self.state]:redraw()
end

function track:add_pattern()
end

function track:remove_pattern()
end

return track
