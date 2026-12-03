local Tracker={}

function Tracker:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function Tracker:init()
  self.ctrl_on=false
  self.shift_on=false
  self.alt_on=false
  self.meta_on=false
  self.norns_keyboard=0

  self.codes_keyboard={}
  for i,v in pairs(keyboard.codes) do
    self.codes_keyboard[v]=tonumber(i)
  end
end

function Tracker:keyboard(k,v)
  tracks[TP_x]:keyboard(k,v)
end

function Tracker:enc(k,d)
  tracks[TP_x]:enc(k,d)
end

function Tracker:key(k,z)
  tracks[TP_x]:key(k,z)
end

function Tracker:redraw()
  tracks[TP_x]:redraw() --this calls whatever view is present for the track, for example sample selection or Vterm (writing in melodies)
  screen.level(5)
  screen.rect(0,8,6,66)
  screen.fill()
  screen.level(params:get(TP_x.."play")==0 and 5 or 12)
  screen.rect(0,0,6,7)
  screen.fill()
  screen.level(params:get(TP_x.."play")==0 and 1 or 0)
  screen.move(3,6)
  --project object is stored in the screens table in zyxdrasil.lua
  -- track clade description is displayed with vterm.lua for some reason.
  screen.text_center(TP_x)
    screen.level(params:get(TP_x.."play")==0 and 3 or 0)
  for i,v in ipairs(tracks[TP_x].scroll) do
    screen.move(3,6+(i*8))
    screen.text_center(v)
  end
  -- screen.blend_mode(1) 
  -- screen.level(15)
  -- screen.move(3,15)
  -- screen.text_center("P")
  -- screen.move(3,22)
  -- screen.text_center(patterns[screens[2].track_patterns[TP_x][TP_y]].id)
  -- screen.move(3,40)
  -- screen.text_center("I")
  -- screen.move(3,47)
  -- screen.text_center(patterns[screens[2].track_patterns[TP_x][TP_y]].cfgClade.id)
  -- screen.stroke()
end

return Tracker
