local Project={}

local gridmatrix_x={} -- create the matrix that has the coordinate grid for X
local gridmatrix_y={} -- create the matrix that has the coordinate grid for Y
local TP_y_rect = 1
local project_view_shift = 0
local last_pattern_no = 1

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
  self.ctrl_on=false
  self.shift_on=false
  self.alt_on=false
  self.meta_on=false
  self.norns_keyboard=0
  local x_resolution = 13
  local y_resolution = 9
  self.track_patterns = {}          -- create the matrix that maps patterns to tracks. Just a 2D array with ID numbers. 
  -- TODO: somehow store this track_patterns in the PSET for the script
  for i=1,8 do
    self.track_patterns[i] = {}     -- create a new row
    for j=1,256 do
      self.track_patterns[i][j] = 0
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

function Project:keyboard(k,v)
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
    last_pattern_no = self.track_patterns[TP_x][TP_y]
    do return end
  elseif k=="CTRL+RIGHT" then
    if v==1 then
      if(self.track_patterns[TP_x][TP_y] ~= 0) then
            self.track_patterns[TP_x][TP_y] = self.track_patterns[TP_x][TP_y]+1
        else
            self.track_patterns[TP_x][TP_y] = last_pattern_no
        end
        last_pattern_no = self.track_patterns[TP_x][TP_y]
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

function Project:enc(k,d)
  self:enc(k,d)
end

function Project:key(k,z)
  tracks[TP_x]:key(k,z)
end

function Project:redraw() --TODO: make a sick UI
-- TODO set a moving window for what I am displaying on the grid. Needs to do screen.move or screen.move relative?
-- Then with that moving window I would draw things.
  screen.level(12)
 -- draw tracker columns
--TODO figure out how to do rolling window, requires some math. Or just a simple idea
  if(TP_y_old ~= TP_y) then
    screen.clear() --refresh screen if something has changed!
  end

  for i=1,track_count do
    screen.move(gridmatrix_x[i]+5,7)
    screen.text_center(i)
    for j=1,6 do
      screen.move(0,gridmatrix_y[j]+6) -- draw row numbers
      screen.text(string.format("%02X", j+project_view_shift))
      screen.move(gridmatrix_x[i]+5,gridmatrix_y[j]+6) --adding 5 and 6 to center with rect
      if self.track_patterns[i][j+project_view_shift] ~= 0 then -- if current pattern slot isn't a 0 (no pattern assigned)
        screen.text_center(string.format("%02X", self.track_patterns[i][j+project_view_shift])) --convert id to hex
      else
        screen.text_center("--")
      end
    end
  end
  screen.stroke()
  -- draw indicator
  screen.blend_mode(1) 
  screen.rect(gridmatrix_x[TP_x],gridmatrix_y[TP_y_rect],11,8)
  screen.fill()
  screen.move(115,10)
  local beatpermin = tostring(clock.get_tempo())
  screen.text(beatpermin:sub(1,3))
  TP_y_old = TP_y
end

return Project
