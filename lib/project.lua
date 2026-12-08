local Project={}

local gridmatrix_x={} -- create the matrix that has the coordinate grid for X
local gridmatrix_y={} -- create the matrix that has the coordinate grid for Y
local TP_y_rect = 1
local project_view_shift = 0
local last_pattern_no = 1
NOTE_FADE_TIME=0.5 -- seconds a played note takes to fade out of the note column

track_patterns = {}          -- create the matrix that maps patterns to tracks. Just a 2D array with ID numbers. 

-- Magic numbers list:
-- 6 : this is the number of rows shown for the tracker in the display
-- 8 : this is the number of tracks
-- 256 : this is the number of patterns/rows that will be available overall.
-- Gridmatrix magic numbers: These are just hard coded offsets to center stuff and shift the UI around a bit.

function Project:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end
function Project:init()
  self.state=STATE_VTERM
  self.states={}
  self.ctrl_on=false
  self.shift_on=false
  self.alt_on=false
  self.meta_on=false
  self.norns_keyboard=0

  params:add{type="binary",name="play",id="play",behavior="toggle",action=function(v) -- TODO: make this just one global param
    -- reset the clocks if this is the first thing to play
    if v==1 then
      reset_clocks()
    end
    for i=1,8 do 
      -- reset tracks playing.
      tracks[i].PlayIndex = 0 --start at the beginning of pattern!
      tracks[i].CurrentPtn = tracks[i].PtnStart -- reset to start of island
      if v==1 then
        -- a fresh start: nothing left queued from before, the play count starts over
        tracks[i].queuedRow=nil
        tracks[i].queuedPtn=nil
        tracks[i].play_count=0
      end
    end
    check_reverb()
  end}


  local x_resolution = 13
  local y_resolution = 9

  -- TODO: somehow store this track_patterns in the PSET for the script
  for i=1,8 do
    track_patterns[i] = {}     -- create a new row
    for j=1,256 do
      track_patterns[i][j] = 0
    end
  end

  

   for i=1,8 do
    if i == 1 then
    gridmatrix_x[i] = 10
    else
      gridmatrix_x[i] = gridmatrix_x[i-1] + x_resolution --create a new row
    end
    print(gridmatrix_x[i])
  end
  for j=1,6 do
      if j == 1 then
        gridmatrix_y[j] = 11
      else
        gridmatrix_y[j] = gridmatrix_y[j-1] + y_resolution
      end
    end
  self.codes_keyboard={}
  for i,v in pairs(keyboard.codes) do
    self.codes_keyboard[v]=tonumber(i)
  end

end

-- after any key the highlighted slot may have changed: refresh the follow params from its pattern
function Project:keyboard(k,v)
  self:keyboard_inner(k,v)
  if v==1 then
    sync_follow_params()
  end
end

function Project:keyboard_inner(k,v)
    if k=="TAB" then

    do return end
  elseif k=="CTRL+M" then
    if v==1 then
      params:set(TP_x.."mute",1-params:get(TP_x.."mute"))
      show_message((params:get(TP_x.."mute")==1 and "muted" or "unmuted").." track "..TP_x)
    end
    do return end
  elseif k=="SHIFT+M" then
    if v==1 then
      toggle_solo(TP_x)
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
      if track_patterns[TP_x][TP_y] > 1 then 
            track_patterns[TP_x][TP_y] = track_patterns[TP_x][TP_y]-1
            tracks[TP_x]:addPtn(track_patterns[TP_x][TP_y]) --actually assign the pattern
      end
    end
    last_pattern_no = track_patterns[TP_x][TP_y]
    do return end
  elseif k=="CTRL+RIGHT" then
    if v==1 then
      if(track_patterns[TP_x][TP_y] ~= 0) then
            -- patterns run 01-FF (1-255)
            track_patterns[TP_x][TP_y] = math.min(track_patterns[TP_x][TP_y]+1,255)
            tracks[TP_x]:addPtn(track_patterns[TP_x][TP_y]) --actually assign the pattern
        else
            track_patterns[TP_x][TP_y] = last_pattern_no
            tracks[TP_x]:addPtn(last_pattern_no) --assign whatever the last one was
        end
        last_pattern_no = track_patterns[TP_x][TP_y]
        print("Pattern in proj: "..track_patterns[TP_x][TP_y])
    end
    do return end
  elseif k=="BACKSPACE" then
    if v==1 then
      track_patterns[TP_x][TP_y] = 0
    end
    do return end
  elseif k=="DOWN" then
    if v==1 then
      if(TP_y < 255) then -- rows run 01-FF (1-255)
        TP_y = TP_y + 1 --lower we go in tracker, higher the number.
        if(TP_y_rect < 6) then
            TP_y_rect = TP_y_rect+1
        end
        if(TP_y > 6) then --once we get to 7 or any multiple of it then we increase shift by 1.
          project_view_shift = project_view_shift+1
        end
        -- print("TP_Y_rect: "..TP_y_rect)
        -- print("shift: "..project_view_shift)
      end
    end
    do return end
  elseif k=="UP" then
    if v==1 then

      if(TP_y > 1) then
        TP_y = TP_y - 1 --this is the index for track_patterns, in other words the functional.
        --this below is for the UI itself, so the visual.
        if(TP_y_rect > 1) then
            TP_y_rect = TP_y_rect-1
        elseif(TP_y_rect == 1) then
            if(project_view_shift > 0) then
                project_view_shift = project_view_shift-1
            end
        end
      end 

    end
    do return end
  elseif k=="LEFT" then
    if v==1 then
      if(TP_x > 1) then
        TP_x = TP_x - 1
        params:set("track",TP_x)
      end
    end
    do return end
  elseif k=="RIGHT" then
    if v==1 then
      if(TP_x < 8) then
        TP_x = TP_x + 1
        params:set("track",TP_x)
      end
    end
    do return end
  elseif k=="CTRL+SHIFT+C" then
    if v==1 then
    -- Clone pattern
       tracks[TP_x]:clone_pattern(track_patterns[TP_x][TP_y],2) --test
       track_patterns[TP_x][TP_y] = 2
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
  --self.states[self.state]:keyboard(k,v)
end

function Project:enc(k,d)
  tracks[TP_x]:enc(k,d)
end

function Project:key(k,z)
  tracks[TP_x]:key(k,z)
end

function Project:redraw() --TODO: make a sick UI
  screen.level(12)
 
 -- draw tracker columns
  if(TP_y_old ~= TP_y) then
    screen.clear() --refresh screen if something has changed!
  end
  -- to get the current status of how far the pattern has played I need to call
  -- tracks[TP_x].cfgPtn.track[i] where i is the note number. Figure out what how many indices are in the table.
  for i=1,track_count do
    screen.move(gridmatrix_x[i]+5,7)
    screen.text_center(i)
    screen.stroke()
    for j=1,6 do
      screen.level(15)
      screen.move(0,gridmatrix_y[j]+6) -- draw row numbers
      screen.text(string.format("%02X", j+project_view_shift))
      screen.move(gridmatrix_x[i]+5,gridmatrix_y[j]+6) --adding 5 and 6 to center with rect
      if track_patterns[i][j+project_view_shift] ~= 0 then -- if current pattern slot isn't a 0 (no pattern assigned)
        screen.text_center(string.format("%02X", track_patterns[i][j+project_view_shift])) --convert id to hex
      else
        screen.text_center("--")
      end
      
    end
    
  end
  -- draw indicators
  screen.stroke()
  screen.blend_mode(1)
  screen.rect(gridmatrix_x[TP_x]+1,gridmatrix_y[TP_y_rect],10,8)
  screen.stroke()
  for i=1,track_count do --draw progress bar for the pattern playing, when its row is on screen
    local row=tracks[i].CurrentPtn
    local ptn=row~=nil and patterns[track_patterns[i][row]] or nil
    local visible_row=row~=nil and row-project_view_shift or 0
    if ptn~=nil and visible_row>=1 and visible_row<=6 then
      screen.level(15)
      screen.rect(gridmatrix_x[i],gridmatrix_y[visible_row],11*ptn.play_percent,7)
    end
  end
  -- a queued slot blinks on the beat (lit for the first half of each beat).
  -- With the transport stopped, the slot each track will start from blinks too.
  if clock.get_beats()%1<0.5 then
    for i=1,track_count do
      local t=tracks[i]
      local row=t.queuedRow
      if row==nil and params:get("play")==0 then
        row=t.CurrentPtn
      end
      local visible_row=row~=nil and row-project_view_shift or 0
      if row~=nil and track_patterns[i][row]~=0 and visible_row>=1 and visible_row<=6 then
        screen.level(15)
        screen.rect(gridmatrix_x[i],gridmatrix_y[visible_row],11,7)
      end
    end
  end
  screen.fill()
  screen.blend_mode(0)

  -- play state in the top-left corner, above the row numbers
  screen.level(15)
  if params:get("play")==1 then
    screen.move(1,1)
    screen.line(1,7)
    screen.line(5,4)
    screen.close()
    screen.fill()
  else
    screen.rect(1,2,4,4)
    screen.fill()
  end

  -- right edge: the last note played on each track, fading out. Muted tracks show nothing.
  -- Starts below the CPU readout in the top-right corner, 7px per track (y=14..63).
  local now=util.time()
  for i=1,track_count do
    local t=tracks[i]
    if t.note_shown~=nil and params:get(i.."mute")==0 then
      local level=math.floor(15*(1-(now-t.note_shown_time)/NOTE_FADE_TIME))
      if level>0 then
        screen.level(level)
        screen.move(127,14+(i-1)*7)
        screen.text_right(t.note_shown)
      end
    end
  end
  TP_y_old = TP_y
end

return Project
