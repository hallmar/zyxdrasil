-- the start screen: checks that the helper programs are installed and, on a norns, installs them
-- (K3 runs install.sh). On another computer (a desktop norns on a PC) install.sh can't work
-- (apt-get, sudo, programs built for the norns' ARM chip), so it isn't asked for: find_helpers
-- uses each helper that runs there and turns off the feature of each one that doesn't.
local Installer={}

-- which helpers run here (find_helpers): their features are off where they don't
helpers={audiowaveform=true,onsets=true,osccpu=true,oscnotify=true,oscconnect=true}
local FEATURES={{"audiowaveform","waveforms"},{"onsets","auto slices"},{"osccpu","cpu meter"}}
Installer.HINTS="to turn them on: waveforms: install audiowaveform (github.com/bbc/audiowaveform). "..
  "auto slices: sudo apt install aubio-tools. auto slices and cpu meter on a computer that isn't "..
  "an x86_64 PC: build the helpers for it with lib/build-pc.sh (needs Go)."

-- a path in single quotes for the shell
function Installer.q(s)
  return "'"..(tostring(s):gsub("'","'\\''")).."'"
end
local q=Installer.q

function Installer.lib()
  return _path.code.."zyxdrasil/lib/"
end

-- a norns is Linux on a Raspberry Pi (ARM). The helpers in lib/ and install.sh are made for it.
-- Not a norns: a desktop norns, whose launcher sets NORNS_PLATFORM (Skuld, also on a Pi), and a
-- Mac (arm64 on Apple Silicon). HOME and /home/we can't tell: a desktop norns shows Lua /home/we.
function Installer.on_norns()
  if Installer.norns==nil then
    local s=util.os_capture("uname -s") or ""
    local m=util.os_capture("uname -m") or ""
    Installer.norns=os.getenv("NORNS_PLATFORM")==nil and s:match("^Linux")~=nil
      and (m:match("^arm")~=nil or m:match("^aarch64")~=nil)
  end
  return Installer.norns
end

-- a Go helper's program: lib/<name>/<name> is built for the norns; lib/<name>/<name>.<uname -m>
-- (lib/build-pc.sh) for another computer, such as lib/osccpu/osccpu.x86_64 for a PC
function Installer.bin(name)
  local lib=Installer.lib()..name.."/"..name
  if not Installer.on_norns() then
    if Installer.arch==nil then
      Installer.arch=(util.os_capture("uname -m") or ""):gsub("%s","")
    end
    if Installer.arch~="" and util.file_exists(lib.."."..Installer.arch) then
      return lib.."."..Installer.arch
    end
  end
  return lib
end

-- sets the global audiowaveform (the program's command, nil when none runs) and helpers. On a
-- norns all are there (installed before init2 starts). Returns the features that are off.
function Installer.find_helpers()
  local lib=Installer.lib()
  if Installer.on_norns() then
    audiowaveform="audiowaveform"
    if not string.find(util.os_capture(audiowaveform.." --help"),"Options") then
      audiowaveform=lib.."audiowaveform"
    end
    for k,_ in pairs(helpers) do
      helpers[k]=true
    end
    return {}
  end
  local function out(cmd)
    return util.os_capture(cmd.." 2>&1") or ""
  end
  -- the Go helpers print "Usage of ..." for -h; one built for another chip doesn't start
  local function go_runs(name)
    return string.find(out(q(Installer.bin(name)).." -h"),"Usage",1,true)~=nil
  end
  audiowaveform=nil
  if string.find(out("audiowaveform --help"),"Options",1,true) then
    audiowaveform="audiowaveform"
  elseif string.find(out(q(lib.."audiowaveform").." --help"),"Options",1,true) then
    audiowaveform=q(lib.."audiowaveform")
  end
  helpers.audiowaveform=audiowaveform~=nil
  helpers.onsets=string.find(out("aubioonset --help"),"minioi",1,true)~=nil and go_runs("aubiogo")
  helpers.osccpu=go_runs("osccpu")
  helpers.oscnotify=go_runs("oscnotify")
  helpers.oscconnect=go_runs("oscconnect")
  local off={}
  for _,f in ipairs(FEATURES) do
    if not helpers[f[1]] then
      table.insert(off,f[2])
    end
  end
  return off
end

function Installer:new(o)
  o=o or {}
  setmetatable(o,self)
  self.__index=self
  o:init()
  return o
end

function Installer:init()
  self.blinky=0
  self.k3debounce=true
  self.fade_in=0
  show_message("v1.0.0",3000) --todo change back
end

function Installer:do_install()
  self.doing_install=true
  clock.run(function()
    show_message_text="installing..."
    clock.sleep(1)
    local install_results=util.os_capture("cd ".._path.code.."zyxdrasil/lib/ && chmod +x install.sh && ./install.sh")
    clock.sleep(1)
    if string.find(install_results,"dpkg was interrupted") then 
      print("correcting installation...")
      os.execute("sudo dpkg --configure -a")      
      clock.sleep(1)
      os.execute("sudo apt-get install -y --no-install-recommends libavcodec-dev libavformat-dev")
      clock.sleep(1)
    end
    self:check_install()
  end)
end

function Installer:is_installed()
  if not Installer.on_norns() then
    -- not a norns: nothing to install, init2 uses what runs here (find_helpers)
    self.ready_to_go=true
    return true
  end
  -- choose audiowaveform binary
  audiowaveform="audiowaveform"
  local foo=util.os_capture(audiowaveform.." --help")
  if not string.find(foo,"Options") then
    audiowaveform=Installer.lib().."audiowaveform"
  end
  foo=util.os_capture(audiowaveform.." --help")
  if not string.find(foo,"Options") then
    print("INSTALL NEEDED: audiowaveform")
    do return false end
  end

  local foo=util.os_capture("/sbin/ldconfig -p | grep libavcodec")
  if not string.find(foo,"libavcodec.so") then 
    print("INSTALL NEEDED: libavcodec")
    do return false end
  end

  local foo=util.os_capture("/sbin/ldconfig -p | grep libavformat")
  if not string.find(foo,"libavformat.so") then 
    print("INSTALL NEEDED: libavformat")
    do return false end
  end

  foo=util.os_capture("aubioonset --help")
  if not string.find(foo,"-minioi") then
    print("INSTALL NEEDED: aubioonset")
    do return false end
  end

  if not util.file_exists(_path.code.."zyxdrasil/lib/aubiogo/aubiogo") then
    print("INSTALL NEEDED: aubiogo")
    do return false end
  end

  if not util.file_exists(_path.code.."zyxdrasil/lib/acrostic/acrostic") then
    print("INSTALL NEEDED: acrostic")
    do return false end
  end

  if not util.file_exists(_path.code.."zyxdrasil/lib/oscconnect/oscconnect") then
    print("INSTALL NEEDED: oscconnect")
    do return false end
  end

  if not util.file_exists(_path.code.."zyxdrasil/lib/oscnotify/oscnotify") then
    print("INSTALL NEEDED: oscnotify")
    do return false end
  end
  self.ready_to_go=true
  return true
end

function Installer:check_install()
  if self:is_installed() then
    clock.run(function()
      clock.sleep(1.1)
      init2()
    end)
  else
    show_message("press K3 to install",3000)
  end
  self.k3debounce=false
end

function Installer:keyboard(k,v)
end

function Installer:enc(k,d)
end

function Installer:key(k,z)
  if self.doing_install or self.k3debounce then
    do return end
  end
  if k==3 and z==1 then
    if not self.ready_to_go then
      self:do_install()
    end
  end
end

function Installer:redraw()
  self.fade_in=self.fade_in+1
  self.fade_in=self.fade_in>15 and 15 or self.fade_in
  local x=self.fade_in/15
  screen_fade_in=util.clamp(util.round(15*(math.exp(x*x*x)-1)),1,15)
  screen.level(screen_fade_in)
  screen.move(64,20)
  screen.font_face(18)
  screen.font_size(14)
  screen.text_center("zyxdrasil")
  screen.move(64,54)
  screen.font_face(17)
  screen.font_size(12)
  screen.text_center("a tracker for norns.")
  self.blinky=self.blinky-1
  self.blinky=self.blinky>-1 and self.blinky or 20
  screen.move(120,54)
  screen.text(self.blinky>7 and "|" or "")
  screen.font_size(8)
  screen.font_face(1)
  draw_message()
end

return Installer
