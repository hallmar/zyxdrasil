-- the FX screen: CTRL+K on the Project screen; CTRL+K again goes back to the project.
-- Edits the shared reverb and the tape delay. The rows are params (PARAMETERS > ZYXVERB and
-- AUDIO OUT), so they're saved with the project like before.
--   UP/DOWN, E2          select a row
--   LEFT/RIGHT, E3       change the value by one step (SHIFT: ten steps)
--   + / _                add / take off one step
--   BACKSPACE            back to the default
local fxview={}

local VISIBLE_ROWS=6

local function hz(v)
  if v>=1000 then
    return string.format("%.1f kHz",v/1000)
  end
  return string.format("%d Hz",math.floor(v+0.5))
end

local function pct(v)
  return string.format("%g%%",v)
end

-- 0.5 -> "0.5", 1 -> "1", 0.333.. -> "0.33"
local function short(v)
  local s=string.format("%.2f",v):gsub("0+$",""):gsub("%.$","")
  return s
end

-- delay time in seconds and in beats at the current tempo
local function delay_time(v)
  local b=v/clock.get_beat_sec()
  return string.format("%.2f s  %s beat%s",v,short(b),math.abs(b-1)<0.005 and "" or "s")
end

-- headings are drawn but never selected. id: the param; fmt: how its value reads (else the param's own text)
local ROWS={
  {heading="reverb"},
  {id="decay",label="decay",fmt=function(v) return string.format("%.1f s",v) end},
  {id="predelay",label="predelay",fmt=function(v) return string.format("%d ms",math.floor(v+0.5)) end},
  {id="shimmer",label="shimmer"},
  {id="damping",label="damping",fmt=hz},
  {id="input_lowpass_cutoff",label="input lowpass",fmt=hz},
  {id="input_highpass_cutoff",label="input highpass",fmt=hz},
  {id="input_diffusion_1",label="diffusion 1",fmt=pct},
  {id="input_diffusion_2",label="diffusion 2",fmt=pct},
  {id="tail_density",label="tail density",fmt=pct},
  {id="modulator_frequency",label="mod rate",fmt=function(v) return string.format("%.2f Hz",v) end},
  {id="modulator_depth",label="mod depth",fmt=function(v) return string.format("%.2f",v) end},
  {id="input_amount",label="input level",fmt=pct},
  {id="compressible",label="ducked by sidechain"},
  {heading="delay"},
  {id="delay_time",label="time",fmt=delay_time},
  {id="delay_feedback",label="feedback time",fmt=function(v) return string.format("%.1f s",v) end},
}
fxview.ROWS=ROWS

function fxview:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function fxview:init()
  self.row=2 -- first row that isn't a heading
  self.top=1
end

function fxview:open()
  self:select_row(0)
end

function fxview:select_row(d)
  local n=util.clamp(self.row,1,#ROWS)
  local step=d~=0 and d or 1 -- d=0 only moves off a heading
  if d~=0 or ROWS[n].heading~=nil then
    repeat
      n=n+step
    until n<1 or n>#ROWS or ROWS[n].heading==nil
  end
  if n>=1 and n<=#ROWS then
    self.row=n
  end
  -- keep the selected row, and its heading where it fits, on screen
  local first=self.row
  if first>1 and ROWS[first-1].heading~=nil then
    first=first-1
  end
  if first<self.top then
    self.top=first
  elseif self.row>self.top+VISIBLE_ROWS-1 then
    self.top=self.row-VISIBLE_ROWS+1
  end
end

function fxview:value(r)
  if r.fmt~=nil then
    return r.fmt(params:get(r.id))
  end
  return params:string(r.id)
end

function fxview:change(r,d)
  if r==nil or r.heading~=nil then
    return
  end
  params:delta(r.id,d)
end

function fxview:reset(r)
  if r==nil or r.heading~=nil then
    return
  end
  local p=params:lookup_param(r.id)
  if p.controlspec~=nil and p.controlspec.default~=nil then
    params:set(r.id,p.controlspec.default)
  end
end

function fxview:keyboard(k,v)
  if v==0 then
    return
  end
  local r=ROWS[self.row]
  if k=="UP" then
    self:select_row(-1)
  elseif k=="DOWN" then
    self:select_row(1)
  elseif k=="LEFT" or k=="SHIFT+MINUS" or k=="KPMINUS" then
    self:change(r,-1)
  elseif k=="RIGHT" or k=="SHIFT+EQUAL" or k=="KPPLUS" then
    self:change(r,1)
  elseif k=="SHIFT+LEFT" then
    self:change(r,-10)
  elseif k=="SHIFT+RIGHT" then
    self:change(r,10)
  elseif k=="BACKSPACE" and v==1 then
    self:reset(r)
  end
end

function fxview:enc(k,d)
  if k==2 then
    self:select_row(d>0 and 1 or -1)
  elseif k==3 then
    self:change(ROWS[self.row],d)
  end
end

function fxview:key(k,z)
end

function fxview:help_rows()
  return help_.fx_rows(),"HELP fx"
end

function fxview:redraw()
  -- header: the screen's name, and whether the reverb runs (it starts when a track sends to it)
  screen.level(5)
  screen.rect(0,0,128,7)
  screen.fill()
  screen.level(0)
  screen.move(1,6)
  screen.text("FX")
  screen.move(127,6)
  screen.text_right(params:get("reverb_on")==1 and "reverb on" or "reverb idle")

  self.row=util.clamp(self.row,1,#ROWS)
  for i=self.top,math.min(#ROWS,self.top+VISIBLE_ROWS-1) do
    local r=ROWS[i]
    local y=8*(i-self.top+1)+7
    if r.heading~=nil then
      screen.level(3)
      screen.move(1,y)
      screen.text(r.heading)
      local x=screen.text_extents(r.heading)+4
      screen.rect(x,y-3,127-x,1)
      screen.fill()
    else
      local selected=i==self.row
      if selected then
        screen.level(2)
        screen.rect(0,y-6,128,8)
        screen.fill()
      end
      screen.level(selected and 15 or 5)
      screen.move(4,y)
      screen.text(r.label)
      screen.move(127,y)
      screen.text_right(self:value(r))
    end
  end
end

return fxview
