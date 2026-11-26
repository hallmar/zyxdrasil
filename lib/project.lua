local Project={}

local gridmatrix_x={} -- create the matrix that has the coordinate grid for X
local gridmatrix_y={} -- create the matrix that has the coordinate grid for Y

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
  tracks[TP_x]:keyboard(k,v)
end

function Project:enc(k,d)
  tracks[TP_x]:enc(k,d)
end

function Project:key(k,z)
  tracks[TP_x]:key(k,z)
end

function Project:redraw() --TODO: make a sick UI
-- TODO set a moving window for what I am displaying on the grid. Needs to do screen.move or screen.move relative?
-- Then with that moving window I would draw things.
  screen.level(12)
 -- draw tracker columns
  
  for i=1,track_count do
    screen.move(gridmatrix_x[i]+5,7)
    screen.text_center(i)
    local start
    if(TP_y < 7) then
      start = 1
    else
      start = 1+TP_y%6
    end
    for j=start,TP_y%6+6 do
      screen.move(0,gridmatrix_y[j]+6) -- draw row numbers
      screen.text(string.format("%02X", j))
      screen.move(gridmatrix_x[i]+5,gridmatrix_y[j]+6) --adding 5 and 6 to center with rect
      if tracks[i].track_patterns[i][j] ~= 0 then -- if current pattern slot isn't a 0 (no pattern assigned)
        screen.text_center(string.format("%02X", tracks[i].track_patterns[i][j])) --convert id to hex
      else
        screen.text_center("--")
      end
    end
  end
  screen.stroke()
  -- draw indicator
  screen.blend_mode(1) --set XOR mode
  screen.rect(gridmatrix_x[TP_x],gridmatrix_y[TP_y],11,8)
  screen.fill()
  screen.move(115,10)
  local beatpermin = tostring(clock.get_tempo())
  screen.text(beatpermin:sub(1,3))
end

return Project

