-- the Mixer screen (CTRL+L). 8 strips, one per track: a value bar and a left/right level meter.
--   LEFT/RIGHT, E2       select track 1-8
--   UP/DOWN, E3          change the selected strip's value (SHIFT: big steps)
--   TAB                  page: volume > knob 1 > knob 2 > knob 3 > knob 4
--   M, CTRL+M            mute or unmute the selected track
--   SHIFT+M              solo the selected track; again clears it
--   1-8 / Q-I            quick keys: raise / lower track 1-8 (SHIFT: big steps)
--   ALT+digit            mute groups (handled in zyxdrasil.lua)
local Mixer={}

local PAGE_NAMES={"VOL","K1","K2","K3","K4"}
-- steps in param quanta: volume 0.5 dB (big: 3 dB), knobs 2% (big: 10%)
local STEP={db={5,30},knob={2,10}}
local LOWER={"Q","W","E","R","T","Y","U","I"}
local STRIP_W=16

function Mixer:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function Mixer:init()
  self.levels={}
  for i=1,8 do
    self.levels[i]={-48,-48}
  end
end

-- from the engine's "amplitude" message: left/right dB per channel (10 channels, 8 used)
function Mixer:set_levels(levels)
  for i=1,8 do
    local l,r=tonumber(levels[2*i-1]),tonumber(levels[2*i])
    if l~=nil and r~=nil then
      self.levels[i]={l,r}
    end
  end
end

function Mixer:param_id(i)
  return i..params:string("mixer_param")
end

function Mixer:change(i,d,coarse)
  local s=params:get("mixer_param")==1 and STEP.db or STEP.knob
  params:delta(self:param_id(i),d*(coarse and s[2] or s[1]))
end

function Mixer:select(d)
  params:set("track",util.clamp(TP_x+d,1,8))
end

-- the help page (hold CTRL+H): this screen's keys
function Mixer:help_rows()
  return help_.mixer_rows(),"HELP mixer"
end

function Mixer:keyboard(k,v)
  if v==0 then
    return
  end
  local coarse=k:sub(1,6)=="SHIFT+"
  local base=coarse and k:sub(7) or k
  for i=1,8 do
    if base==tostring(i) or base==LOWER[i] then
      params:set("track",i)
      self:change(i,base==LOWER[i] and -1 or 1,coarse)
      return
    end
  end
  if k=="LEFT" then
    self:select(-1)
  elseif k=="RIGHT" then
    self:select(1)
  elseif k=="UP" or k=="SHIFT+UP" then
    self:change(TP_x,1,coarse)
  elseif k=="DOWN" or k=="SHIFT+DOWN" then
    self:change(TP_x,-1,coarse)
  elseif k=="TAB" and v==1 then
    params:set("mixer_param",params:get("mixer_param")%#PAGE_NAMES+1)
  elseif (k=="M" or k=="CTRL+M") and v==1 then
    params:set(TP_x.."mute",1-params:get(TP_x.."mute"))
    show_message((params:get(TP_x.."mute")==1 and "muted" or "unmuted").." track "..TP_x)
  elseif k=="SHIFT+M" and v==1 then
    toggle_solo(TP_x)
  end
end

function Mixer:enc(k,d)
  if k==2 then
    self:select(d>0 and 1 or -1)
  elseif k==3 then
    self:change(TP_x,d>0 and 1 or -1,false)
  end
end

function Mixer:key(k,z)
end

function Mixer:redraw()
  -- header: page, selected track, its exact value
  screen.level(5)
  screen.rect(0,0,128,7)
  screen.fill()
  screen.level(0)
  screen.move(1,6)
  screen.text(PAGE_NAMES[params:get("mixer_param")].."  T"..TP_x)
  screen.move(127,6)
  screen.text_right(params:string(self:param_id(TP_x)))

  local top,bottom=9,56 -- bar area
  local h=bottom-top
  for i=1,8 do
    local x=(i-1)*STRIP_W+4
    local muted=params:get(i.."mute")==1
    local selected=i==TP_x
    if selected then
      screen.level(1)
      screen.rect((i-1)*STRIP_W,8,STRIP_W,56)
      screen.fill()
    end
    -- value bar
    screen.level(muted and 2 or (selected and 15 or 9))
    local y=bottom-params:get_raw(self:param_id(i))*h
    screen.rect(x,y,2,bottom-y)
    screen.fill()
    -- left/right meters
    screen.level(muted and 1 or 4)
    for c=1,2 do
      local db=self.levels[i][c] or -48
      y=bottom-util.linlin(-48,12,0,1,db)*h
      screen.rect(x+3*c,y,2,bottom-y)
      screen.fill()
    end
    -- track number: soloed is boxed, muted dim
    if solo_track==i then
      screen.level(15)
      screen.rect(x-1,57,9,7)
      screen.fill()
      screen.level(0)
    else
      screen.level(muted and 2 or (selected and 15 or 5))
    end
    screen.move(x+4,63)
    screen.text_center(i)
  end
end

return Mixer
