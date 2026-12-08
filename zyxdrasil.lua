-- zyxdrasil 1.0.0
-- based on zyxdrasil 3.0.1
--
--
-- zyxdrasil.norns.online
--
--
--
--    ▼ instructions below ▼
--
-- E1/E2/E3 change parameters
-- K2/K3 change clade
-- K1+K2 mutes
-- K1+K3 plays
--
-- keyboard quickstart
--
-- ctrl+p plays
-- ctrl+<num> change clade
-- tab toggles sample mode
-- ctrl+s saves and parses
--
-- see zyxdrasil.norns.online
--    for further help.
--
if not string.find(package.cpath,"/home/we/dust/code/zyxdrasil/lib/") then
  package.cpath=package.cpath..";/home/we/dust/code/zyxdrasil/lib/?.so"
end
json=require("cjson")
fileselect=require("fileselect")
parse_chain=include("lib/parse_chain")
schema=include("lib/instrument_schema") -- instrument types, fields, defaults, shortcodes, default knobs
instrument_=include("lib/instrument") -- instruments table, get_instrument(n), load/save of one instrument
clade_= include("lib/clade") -- the Instrument screen (CTRL+I)
trackview_=include("lib/trackview") -- the Track screen (CTRL+J)
track_= include("lib/track") -- this is the new track, it's only 8 of them. This is the container for Patterns/TLI and a chosen clade.
pattern_= include("lib/pattern") -- this is the new pattern file, this contains a link to what vterm is used and what clade is used. They can be changed individually per pattern.
vterm_=include("lib/vterm")
sample_=include("lib/sample")
viewselect_=include("lib/viewselect")
installer_=include("lib/installer")
project_=include("lib/project")
tracker_=include("lib/tracker")
mixer_=include("lib/mixer")
lseq_=include("lib/lseq")
tli_=include("lib/tli")
archive_=include("lib/archive")
tli=tli_:new()
lattice=require("lattice")
musicutil=require("musicutil")
lfos_=require("lfo")
UI=require("ui")

test = 1 --test flag
FOLLOW_AFTER_MAX=64 -- most plays before a follow action (follow_after)
zyx_ready=false -- set once params are banged, so knob params don't count as "moved" at startup
shown_sample=nil -- the sample object on screen right now (the engine watches its playhead)
-- globals
engine.name="zyxdrasil" or nil

vterm_clipboard = {} --add general clipboard to enable copy paste between patterns
vterm_clipboard_all ={} --add clipboard for all of the text for a clade

debounce_fn={}
osc_fun={}
dx7_names={}
cpu_usage={}
screen_fade_in=0
norns_keyboard=0

function init()
  -- check if engine file exists
  Needs_Restart=false
  -- rest of init()
  
  -- setup screens
  screens={}
  screen_ind=1
  table.insert(screens,installer_:new())
  table.insert(screens,project_:new())
  table.insert(screens,tracker_:new())
  table.insert(screens,mixer_:new())
  table.insert(screens,clade_:new()) -- 5: Instrument screen
  table.insert(screens,trackview_:new()) -- 6: Track screen

  -- startupclock
  clock.run(function()
    while true do
      debounce_params()
      clock.sleep(1/15)
      redraw()
    end
  end)

  screens[1]:check_install()
end

function init2()
  -- setup keyboard stuff
  ctrl_on=false
  shift_on=false
  alt_on=false
  meta_on=false

  codes_keyboard={}
  for i,v in pairs(keyboard.codes) do
    codes_keyboard[v]=tonumber(i)
  end

  screen_ind=2
  show_message("zyxdrasil ready.",2)
  osc.event=osc_received
  -- make the default pages
  os.execute("mkdir -p ".._path.data.."zyxdrasil/meta")
  os.execute("mkdir -p ".._path.data.."zyxdrasil/pages")
  os.execute(_path.code.."zyxdrasil/lib/oscnotify/run.sh &")
  os.execute(_path.code.."zyxdrasil/lib/oscconnect/run.sh &")
  os.execute(_path.code.."zyxdrasil/lib/osccpu/run.sh &")

  -- load dx7 names
  load_dx7()

  -- choose audiowaveform binary
  audiowaveform="audiowaveform"
  local foo=util.os_capture(audiowaveform.." --help")
  if not string.find(foo,"Options") then
    audiowaveform="/home/we/dust/code/zyxdrasil/lib/audiowaveform"
  end

  -- get the mx.samples availability
  local foo=util.os_capture("find ".._path.audio.."mx.samples/ -mindepth 1 -maxdepth 1 -type d -printf '%f\n'")
  mx_sample_options={"none"}
  for _,v in ipairs(tli.string_split(foo)) do
    table.insert(mx_sample_options,v)
  end

  -- add major parameters
  params:add_separator("zyxdrasil","zyxdrasil") --add separator if some mod is adding menu items
  params_meta()
  add_midi_devs()
  params_midi()
  params_audioin()
  params_sidechain()
  params_reverb()
  params_kick()
  params_mixer()
  params_follow()

  local charset={} do -- [0-9a-zA-Z]
    for c=48,57 do table.insert(charset,string.char(c)) end
    for c=65,90 do table.insert(charset,string.char(c)) end
    for c=97,122 do table.insert(charset,string.char(c)) end
  end

  random_string=function (length)
    if not length or length<=0 then return '' end
    math.randomseed(os.clock()^5)
    return random_string(length-1)..charset[math.random(1,#charset)]
  end
  params:add_text("random_string","random_string",random_string(8))
  params:hide("random_string")
  print("RANDOM STRING",params:string("random_string"))

  -- tracks. Instruments are created on demand (get_instrument), never up front.
  track_count = 8
  params:add_number("track","track",1,track_count,1)
  params:set_action("track",function(x)
    TP_x=x -- CTRL+1..8 and the Project screen select the same track
  end)
  pattern_count = 256 -- init patterns before tracks since tracks requires the patterns global var 
  patterns={} --initiate patterns table. 
  -- the patterns table is a dynamically updating table with patterns. Each time the user presses ctrl+right then
  -- I check if the pattern no. in the track_patterns array exists in this table, if it does then do nothing. If it
  -- doesn't then create a new pattern object in the patterns array. (see addPtn in track.lua)
  TP_x = 1 --indicator positions for 2D array for knowing which pattern and track is selected.
  TP_y = 1 --indicator positions for 2D array for knowing which pattern and track is selected.
  tracks={} -- new track definition, reduce to 8. Immutable number!!!
 
  for i=1,track_count do
    table.insert(tracks,track_:new{id=i})
  end
if (test == 1) then
    track_patterns[1][1] = 1
    track_patterns[1][2] = 2
    track_patterns[1][4] = 3
    tracks[1]:addPtn(1) --add test patterns
    tracks[1]:addPtn(2) --add test patterns
    tracks[1]:addPtn(3)
    patterns[track_patterns[1][1]]:load_text([[c d e f
    ]])
    patterns[track_patterns[1][2]]:load_text([[g g f e
    ]])
    patterns[track_patterns[1][4]]:load_text([[Cmaj7;3
    ]])
  end
  -- define param actions
  params_action()

  -- add lookups
  params.id_to_name={}
  params.name_to_id={}
  for i,p in ipairs(params.params) do
    -- matrix_depth_1_cell  nil
    if p.name~=nil then
      params.id_to_name[p.id]=p.name
      params.name_to_id[p.name]=p.id
    end
  end

  -- bang params
  params:bang()
  zyx_ready=true

  if util.file_exists(_path.data.."zyxdrasil/meta/load_default") then
    print(_path.data.."zyxdrasil/pset-last.txt")
    local f=io.open(_path.data.."zyxdrasil/pset-last.txt","rb")
    local content=f:read("*all")
    f:close()
    print(content)
    if content~=nil and tonumber(content)~=nil then
      print("zyxdrasil: loading default")
      local default_file=string.format("%zyxdrasil/zyxdrasil-%02d.pset",_path.data,tonumber(content))
      print("default loading: "..default_file)
      params:read(default_file)
      params:set("load_default",3)
    end
  end

  -- setup clock
   clock_pulse=0
   new_clock_pulse=-1
  -- start lattice
  current_tempo=clock.get_tempo()
  clock_pulse_sync=math.random(24*12,24*48)
  clock.run(function()
    while true do
      for _,track in ipairs(tracks) do
        track:emit() --call the emit function that outputs notes for the tracks pattern that is playing.
      end
      if params:get("play")==1 then
        transport_pulse=transport_pulse+1 -- the shared grid queued patterns launch on
      end
          clock_pulse_sync=math.random(24*12,24*48)
      clock.sync(1/24)
    end
  end)

  -- setup polls
  pitch_polls={}
  pitch_poll_on=false
  pitch_polls_sma={sma(20),sma(20)}
  for i,v in ipairs({"pitch_in_l","pitch_in_r"}) do
    pitch_polls[i]=poll.set(v)
    pitch_polls[i].callback=function(val)
      if val>10 then
        val=pitch_polls_sma[i](val)
        if debounce_fn[v]==nil then
          debounce_fn[v]={1,function() return val end}
        else
          debounce_fn[v]={debounce_fn[v][1]>=15 and 15 or (debounce_fn[v][1]+1),function() return val end}
        end
      end
    end
    pitch_polls[i].time=0.05
    pitch_polls[i]:stop()
  end

  -- softcut removed
  audio.level_adc_cut(1)
  audio.level_eng_cut(0)
  audio.level_tape_cut(1)

  if util.file_exists(_path.data.."zyxdrasil/first") then
    params:read(_path.data.."zyxdrasil/zyxdrasil-01.pset")
    os.execute("rm ".._path.data.."zyxdrasil/first")
    params:set("clock_tempo",150)
  end

  -- setup grid
 -- g_=grid_:new()

  -- DEBUG DEBUG
  -- params:set("1play",1 )
  --   params:set("4track_type",2)
  --   params:set("track",4)
  -- params:set("4play",1)
  -- params:set("audioinpanL",0)
  -- params:set("1scale_mode",2)

  --create oilcan folder and move files if it doesn't exist already
  if (util.file_exists(_path.data.."zyxdrasil/oilcan")) == false then
    util.make_dir(_path.data .. 'zyxdrasil/oilcan')
    print("copying oilcan presets")
    os.execute('cp '.. _path.code .. 'zyxdrasil/lib/oilcan_presets/*.oilkit '.. _path.data .. 'zyxdrasil/oilcan/')
  end
  
end

function load_dx7()
  filename=_path.code.."zyxdrasil/lib/dx7.json"
  if not util.file_exists(filename) then
    print("could not find "..filename)
    do return end
  end
  local f=io.open(filename,"rb")
  local content=f:read("*all")
  f:close()
  if content==nil then
    print("no content in dx7")
    do return end
  end
  dx7_names=json.decode(content)
end

function sma(period)
  local t={}
  function sum(a,...)
    if a then return a+sum(...) else return 0 end
  end
  function average(n)
    if #t==period then table.remove(t,1) end
    t[#t+1]=n
    return sum(table.unpack(t))/#t
  end
  return average
end

function rerun()
  norns.script.load(norns.state.script)
end

function cleanup()
  os.execute("pkill -f oscnotify")
  os.execute("pkill -f oscconnect")
  os.execute("pkill -f osccpu")
end

function reset_clocks()
  --clock_pulse=0
  tli:reset()
end

function keyboard.code(k,v) --here lots of stuff happens, for example switching screens!!
  -- print(codes_keyboard[k])
  --print(alt_on)
  if string.find(k,"CTRL") then
    ctrl_on=v>0
    -- if norns_keyboard>0 then
    --   osc.send({other_norns[norns_keyboard],10111},"/remote/brd",{codes_keyboard[k],v})
    -- end
    do return end
  elseif string.find(k,"SHIFT") then
    shift_on=v>0
    -- if norns_keyboard>0 then
    --   osc.send({other_norns[norns_keyboard],10111},"/remote/brd",{codes_keyboard[k],v})
    -- end
    do return end
  elseif string.find(k,"ALT") then
    alt_on=v>0
    -- if norns_keyboard>0 then
    --   osc.send({other_norns[norns_keyboard],10111},"/remote/brd",{codes_keyboard[k],v})
    -- end
    do return end
  elseif string.find(k,"META") then
    meta_on=v>0
    do return end
  end
  if meta_on and tonumber(k)~=nil and tonumber(k)>=0 and tonumber(k)<=9 then
    norns_keyboard=tonumber(k)-1
    -- if norns_keyboard==0 then
    --   show_message("keyboard->local",3)
    -- else
    --   if norns_keyboard>#other_norns then
    --     norns_keyboard=0
    --   else
    --     show_message("keyboard->"..other_norns[norns_keyboard],3)
    --   end
    -- end
    do return end
  end
  if norns_keyboard>0 then
    -- osc.send({other_norns[norns_keyboard],10111},"/remote/brd",{codes_keyboard[k],v})
    -- do return end
  end
  if alt_on and tonumber(k)~=nil and tonumber(k)>=0 and tonumber(k)<=9 then
    if v==1 then
      -- mute group
      print(k)
      print("mathtoint: "..math.tointeger(k))
      local mute_group=tonumber(k)
      if mute_group==0 then
        mute_group=10
      end
      local do_mute=-1
      for i,_ in ipairs(tracks) do
        if params:get(i.."mute_group")==mute_group then
          if do_mute<0 then
            do_mute=1-params:get(i.."mute")
            break
          end
        end
      end
      for i,_ in ipairs(tracks) do
        if params:get(i.."mute_group")==mute_group then
          params:set(i.."mute",do_mute)
        end
      end
      print("MUTE",alt_on,tonumber(k),mute_group,do_mute)
      if do_mute>-1 then
        show_message((do_mute==1 and "muted" or "unmuted").." group "..mute_group)
      end
    end
    do return end
  end
  k=shift_on and "SHIFT+"..k or k
  k=ctrl_on and "CTRL+"..k or k
  k=alt_on and "ALT+"..k or k
  if k:sub(1,5)=="CTRL+" and tonumber(k:sub(6))~=nil then
    if v==1 then
      local track=tonumber(k:sub(6))
      if track==0 then
        track=8
      end
      params:set("track",track)
      do return end
    end
    -- I want this to switch from pattern view to Clade view
  -- elseif k=="CTRL+I" then
  --   if v==1 then
  --     for i,k in ipairs({"pitch_in_l","pitch_in_l"}) do
  --       if pitch_poll_on then
  --         print("stopping poll")
  --         pitch_polls[i]:stop()
  --       else
  --         print("starting poll")
  --         pitch_polls[i]:start()
  --       end
  --     end
  --     pitch_poll_on=not pitch_poll_on
  --   end
  --   do return end
  elseif k=="CTRL+K" then -- Project screen
    if v==1 and screen_ind>=2 then
      goto_screen(2)
    end
    do return end
  elseif k=="CTRL+I" then -- Instrument screen, showing the highlighted pattern's instrument
    if v==1 and screen_ind>=2 and screen_ind~=5 then
      screens[5]:open()
      goto_screen(5)
    end
    do return end
  elseif k=="CTRL+J" then -- Track screen, showing the highlighted track's params
    if v==1 and screen_ind>=2 and screen_ind~=6 then
      screens[6]:open()
      goto_screen(6)
    end
    do return end
  elseif k=="CTRL+P" then -- Pattern screen, showing the highlighted pattern
    if v==1 and screen_ind>=2 and screen_ind~=3 then
      if track_patterns[TP_x][TP_y]~=0 then
        goto_screen(3)
        sync_follow_params()
      else
        show_message("no pattern here")
      end
    end
    do return end
  elseif k=="CTRL+SPACE" then -- queue the slots marked with SPACE, or else queue/unqueue the highlighted pattern
    if v==1 and next(queue_marks)~=nil then
      local n=queue_marked()
      show_message(" queued "..n.." track"..(n==1 and "" or "s"))
    elseif v==1 then
      tracks[TP_x]:playPtn(TP_y)
      if track_patterns[TP_x][TP_y]~=0 then
        show_message(" track "..TP_x.." ptn "..string.format("%02X",track_patterns[TP_x][TP_y]).." queued")
      elseif tracks[TP_x].queuedRow~=nil then
        show_message(" track "..TP_x.." stop queued")
      else
        show_message(" dequeue "..TP_x)
      end
    end
    do return end
  elseif k=="CTRL+SHIFT+SPACE" then -- queue the whole row
    if v==1 then
      for i=1,8 do
        tracks[i]:playPtn(TP_y)
      end
      show_message("queueing whole row")
    end
    do return end
  elseif k=="CTRL+ENTER" then -- play or stop everything
    if v==1 then
      if params:get("play")==1 then
        stop()
      else
        play()
      end
    end
    do return end
  elseif k=="CTRL+L" then -- mixer; CTRL+L again returns
    if v==1 then
      if screen_ind==4 then
        goto_screen(mixer_came_from or 2)
      elseif screen_ind>=2 then
        mixer_came_from=screen_ind
        goto_screen(4)
      end
    end
    do return end
  end
  screens[screen_ind]:keyboard(k,v)
end

-- switch screens. The engine's mixer metering runs only while the Mixer screen is shown.
function goto_screen(n)
  if n==screen_ind then
    return
  end
  if screen_ind==4 then
    engine.mixer(0)
  end
  if n==4 then
    engine.mixer(1)
  end
  if screen_ind==6 then
    screens[6]:release_hold() -- a retrig hold started on the Track screen ends when you leave it
  end
  screen_ind=n
end

function has_value (tab, val)
  for index, value in ipairs(tab) do
      if value == val then
          return true
      end
  end
  return false
end

-- OSC messages from the helper programs. aubiogo (onset detection for drum samples) sends
-- /progressbar while it works and /aubiodone with the result.
function osc_received(path,args,from)
  if path=="/aubiodone" then
    -- args: the request id (instrument number + 1000 * request number), the result as json
    local id=math.floor(tonumber(args[1]) or 0)
    local inst=instruments[id%1000]
    local smp=inst~=nil and inst.sample_obj or nil
    if smp~=nil then
      smp:got_onsets(args[2],id//1000)
    else
      print("onsets for instrument "..(id%1000)..", which has no sample")
    end
  elseif path=="/osccpu" then
    cpu_usage[args[1]]=tonumber(args[2]) -- from lib/osccpu: process name, CPU %
  elseif path=="amplitude" then
    screens[4]:set_levels(args) -- mixer meters, sent while the Mixer screen is shown
  elseif path=="/progressbar" then
    show_message("determining onsets",2)
    show_progress(tonumber(args[2]) or 0)
  end
end

function show_progress(val)
  show_message_progress=util.clamp(val,0,100)
end

function show_message(message,seconds)
  seconds=seconds or 2
  show_message_clock=10*seconds
  show_message_text=message
end

function play(sync_receive)
  local dev_list_temp = {} --temp array
  local dev_temp = {}
  local nb_check
  local midi_device_name
  params:set("play",1)
  for i=1,8 do
    --tracks[i]:playPtn(TP_y) --start all patterns in row
    if tracks[i]:type()==TYPE_MIDI and sync_receive ~= 1 then
      dev_temp = tracks[i]:val("midi_dev")
      midi_device_name = midi_device[dev_temp] and midi_device[dev_temp].name or "none"
      nb_check = string.find(midi_device_name,"nb")
      if(has_value(dev_list_temp,dev_temp) == false and nb_check == nil and dev_temp ~= params:get("midi_dev_sync") ) then
        dev_list_temp[i] = dev_temp
        midi_device[dev_temp].start()
      end
    end
  end
  dev_list_temp = {} --temp array
  show_message("start")
end

function stop(sync_receive)
  local dev_list_temp = {} --temp array
  local dev_temp = {}
  local nb_check
  local midi_device_name
  show_message("stop")
  params:set("play",0)
  for i=1,8 do
    if tracks[i]:type()==TYPE_MIDI and sync_receive ~= 1 then
      dev_temp = tracks[i]:val("midi_dev")
      midi_device_name = midi_device[dev_temp] and midi_device[dev_temp].name or "none"
      nb_check = string.find(midi_device_name,"nb")
      if(has_value(dev_list_temp,dev_temp) == false and nb_check == nil and dev_temp ~= params:get("midi_dev_sync") ) then 
        dev_list_temp[i] = dev_temp
        midi_device[dev_temp].stop()
      end
    end
  end
  dev_list_temp = {} --temp array
end


function draw_message()
  if show_message_clock~=nil and show_message_text~=nil and show_message_clock>0 and show_message_text~="" then
    show_message_clock=show_message_clock-1
    screen.blend_mode(0)
    local x=64
    local y=28
    local w=screen.text_extents(show_message_text)+8
    screen.rect(x-w/2,y,w+2,10)
    screen.level(0)
    screen.fill()
    screen.rect(x-w/2,y,w+2,10)
    screen.level(screen_fade_in)
    screen.stroke()
    screen.move(x,y+7)
    screen.level(math.floor(screen_fade_in*2/3))
    screen.text_center(show_message_text)
    if show_message_progress~=nil and show_message_progress>0 then
      -- screen.update()
      screen.blend_mode(13)
      screen.rect(x-w/2,y,w*(show_message_progress/100)+2,9)
      screen.level(math.floor(screen_fade_in*2/3))
      screen.fill()
      screen.blend_mode(0)
    else
      -- screen.update()
      screen.blend_mode(13)
      screen.rect(x-w/2,y,w+2,9)
      screen.level(math.floor(screen_fade_in*2/3))
      screen.fill()
      screen.blend_mode(0)
      screen.level(0)
      screen.rect(x-w/2,y,w+2,10)
      screen.stroke()
    end
    if show_message_clock==0 then
      show_message_text=""
      show_message_progress=0
    end
  end
end

function debounce_params()
  for k,v in pairs(debounce_fn) do
    if v~=nil and v[1]~=nil and v[1]>0 then
      v[1]=v[1]-1
      if v[1]~=nil and v[1]==0 then
        if v[2]~=nil then
          local status,err=pcall(v[2])
          if err~=nil then
            print(status,err)
          end
        end
        debounce_fn[k]=nil
      else
        debounce_fn[k]=v
      end
    end
  end
end

function enc(k,d)
  screens[screen_ind]:enc(k,d)
end

function key(k,z)
  screens[screen_ind]:key(k,z)
end

function redraw()
  if Needs_Restart then
    screen.clear()
    Restart_Message:redraw()
    screen.update()
    return
  end
  screen.clear()
  shown_sample=nil
  screens[screen_ind]:redraw()
  draw_message()

  if debounce_fn["pitch_in_r"]~=nil then
    local freq=debounce_fn["pitch_in_r"][2]()
    local note_num=musicutil.freq_to_note_num(freq)
    local note_exact=math.log(freq/440)/math.log(2)*12+69
    local note_diff=util.round(100*(note_exact-note_num))
    local note_name=musicutil.note_num_to_name(note_num,true)
    screen.level(debounce_fn["pitch_in_r"][1])
    screen.move(127,62)
    screen.font_size(16)
    screen.text_right(note_name)
    local text_width=screen.text_extents(note_name)
    screen.font_size(8)
    screen.move(127-text_width-3,62)
    screen.text_right((note_diff>0 and "+" or "")..math.floor(note_diff))
  end

  if debounce_fn["pitch_in_l"]~=nil then
    local freq=debounce_fn["pitch_in_l"][2]()
    local note_num=musicutil.freq_to_note_num(freq)
    local note_exact=math.log(freq/440)/math.log(2)*12+69
    local note_diff=util.round(100*(note_exact-note_num))
    local note_name=musicutil.note_num_to_name(note_num,true)
    screen.level(debounce_fn["pitch_in_l"][1])
    screen.move(8,62)
    screen.font_size(16)
    screen.text(note_name)
    local text_width=screen.text_extents(note_name)
    screen.font_size(8)
    screen.move(8+text_width+3,62)
    screen.text((note_diff>0 and "+" or "")..math.floor(note_diff))
  end

  -- screen.level(15)
  -- screen.move(127,62)
  -- screen.font_size(16)
  -- screen.text_right("Fb")
  -- local text_width=screen.text_extents("Fb")
  -- screen.font_size(8)
  -- screen.move(127-text_width-2,62)
  -- screen.text_right("+10")

  -- SuperCollider's CPU use, top-right of the Project screen (the other screens have a header bar there).
  -- Dim while it's low, brightening from 50% to full at 90%.
  local cpu=cpu_usage["scsynth"]
  if screen_ind==2 and cpu~=nil and cpu>0 then
    screen.move(127,6)
    screen.level(math.floor(util.linlin(50,90,4,15,cpu)))
    screen.text_right(string.format("%d%%",cpu))
  end
  screen.update()
end

-- PSET save/load. Until project folders exist (step 8), patterns, track_patterns and instruments
-- ride along in the PSET's .json file.
function params_action()
  params.action_write=function(filename,name)
    print("write",filename,name)
    local data={tracks={},track_patterns=track_patterns,patterns={},instruments={}}
    for i,track in ipairs(tracks) do
      data.tracks[i]=track:dumps()
    end
    -- patterns and instruments are sparse (keyed by number), so save them as lists
    for n,ptn in pairs(patterns) do
      table.insert(data.patterns,{
        id=n,
        vterm=ptn.states[STATE_VTERM]:dumps(),
        instrument=ptn.instrument or 0,
        follow=ptn.follow,
      })
    end
    -- only instruments that were edited, named or assigned
    for _,inst in pairs(instruments) do
      if instrument_.should_save(inst) then
        table.insert(data.instruments,instrument_.dumps(inst))
      end
    end

    filename=filename..".json"
    local file=io.open(filename,"w+")
    io.output(file)
    io.write(json.encode(data))
    io.close(file)
  end

  params.action_read=function(filename,silent)
    print("read",filename,silent)
    -- load all the patterns
    filename=filename..".json"
    if not util.file_exists(filename) then
      do return end
    end
    local f=io.open(filename,"rb")
    local content=f:read("*all")
    f:close()
    if content==nil then
      do return end
    end
    local data=json.decode(content)
    if data==nil then
      do return end
    end
    -- instruments first: patterns need their types to parse (drum and oilcan read hex)
    instruments={}
    for _,d in ipairs(data.instruments or {}) do
      instrument_.loads(d)
    end
    if data.track_patterns~=nil then
      for i=1,track_count do
        for j=1,256 do
          track_patterns[i][j]=(data.track_patterns[i] and data.track_patterns[i][j]) or 0
        end
      end
    end
    if data.patterns~=nil then
      patterns={}
      for _,p in ipairs(data.patterns) do
        local follow=pattern_.default_follow()
        for k,v in pairs(p.follow or {}) do
          follow[k]=v
        end
        local ptn=pattern_:new{id=p.id,instrument=p.instrument or 0,follow=follow}
        patterns[p.id]=ptn
        ptn.states[STATE_VTERM]:loads(p.vterm)
      end
    end
    for i,s in ipairs(data.tracks) do
      tracks[i]:loads(s)
      tracks[i]:resetlfos()
    end
    -- load the instruments' samples now, not at their first note
    for _,inst in pairs(instruments) do
      instrument_.sample(inst)
    end
    sync_follow_params()
  end
end

-- the one file picker, used by the Instrument screen's CTRL+O
function get_file_picker()
  if file_picker==nil then
    file_picker=viewselect_:new{id=0}
  end
  return file_picker
end

-- follow actions: 6 global params that always show the settings of the pattern in the highlighted slot
local follow_syncing=false
local follow_rows_shown={}

local function index_of(list,value)
  for i,v in ipairs(list) do
    if v==value then
      return i
    end
  end
end

local function highlighted_pattern()
  if track_patterns==nil or TP_x==nil or TP_y==nil or track_patterns[TP_x]==nil then
    return nil
  end
  return patterns[track_patterns[TP_x][TP_y]]
end

-- jump rows only show when their action is jump
function update_follow_visibility()
  local shown={a=params:string("follow_a")=="jump",b=params:string("follow_b")=="jump"}
  if shown.a==follow_rows_shown.a and shown.b==follow_rows_shown.b then
    return
  end
  follow_rows_shown=shown
  for _,ab in ipairs({"a","b"}) do
    if shown[ab] then
      params:show("follow_"..ab.."_row")
    else
      params:hide("follow_"..ab.."_row")
    end
  end
  debounce_fn["menu"]={1,function() _menu.rebuild_params() end}
end

-- fill the follow params from the highlighted pattern without triggering their actions
function sync_follow_params()
  if params.lookup["follow_a"]==nil then
    return
  end
  local ptn=highlighted_pattern()
  if ptn~=nil then
    local f=ptn.follow
    follow_syncing=true
    params:set("follow_a",index_of(FOLLOW_ACTIONS,f.a) or 1,true)
    params:set("follow_a_row",f.a_row or 1,true)
    params:set("follow_b",index_of(FOLLOW_ACTIONS,f.b) or 10,true)
    params:set("follow_b_row",f.b_row or 1,true)
    params:set("follow_chance",f.chance or 100,true)
    params:set("follow_after",f.after or 1,true)
    follow_syncing=false
  end
  update_follow_visibility()
end

function params_follow()
  local hex=function(param) return string.format("%02X",param:get()) end
  params:add_group("PATTERN",7)
  params:add_option("follow_a","follow action A",FOLLOW_ACTIONS,1)
  params:add_number("follow_a_row","A: jump to row",1,255,1,hex)
  params:add_option("follow_b","follow action B",FOLLOW_ACTIONS,index_of(FOLLOW_ACTIONS,"none"))
  params:add_number("follow_b_row","B: jump to row",1,255,1,hex)
  params:add_number("follow_chance","chance of A",0,100,100,function(param) return param:get().."%" end)
  params:add_number("follow_after","plays before acting",1,FOLLOW_AFTER_MAX,1,function(param) return "x"..param:get() end)
  params:add_option("show_follow_summary","follow summary line",{"off","on"},2)
  -- changing one writes it to the highlighted pattern
  local writers={
    follow_a=function(x) return "a",FOLLOW_ACTIONS[x] end,
    follow_a_row=function(x) return "a_row",x end,
    follow_b=function(x) return "b",FOLLOW_ACTIONS[x] end,
    follow_b_row=function(x) return "b_row",x end,
    follow_chance=function(x) return "chance",x end,
    follow_after=function(x) return "after",x end,
  }
  for id,writer in pairs(writers) do
    params:set_action(id,function(x)
      if follow_syncing or not zyx_ready then
        return
      end
      local ptn=highlighted_pattern()
      if ptn~=nil then
        local key,value=writer(x)
        ptn.follow[key]=value
      end
      update_follow_visibility()
    end)
  end
  params:hide("follow_a_row")
  params:hide("follow_b_row")
  follow_rows_shown={a=false,b=false}
end

function params_mixer()
  -- the Mixer screen's page (TAB): volume, knob 1-4
  params:add_option("mixer_param","mixer_param",{"db","knob1","knob2","knob3","knob4"})
  params:hide("mixer_param")
end

-- solo (SHIFT+M on Project and Mixer): mutes every other track.
-- Clearing it restores the mute states from before the solo.
solo_track=nil
local solo_saved=nil
function toggle_solo(i)
  if solo_track==i then
    for j=1,#tracks do
      params:set(j.."mute",solo_saved[j])
    end
    solo_track=nil
    solo_saved=nil
    show_message("solo off")
    return
  end
  if solo_track==nil then
    solo_saved={}
    for j=1,#tracks do
      solo_saved[j]=params:get(j.."mute")
    end
  end
  solo_track=i
  for j=1,#tracks do
    params:set(j.."mute",j==i and 0 or 1)
  end
  show_message("solo track "..i)
end

function params_kick()

  -- kick
  local params_menu={
    {id="db",name="db adj",min=-96,max=16,exp=false,div=1,default=0.0,unit="db"},
    {id="preamp",name="preamp",min=0,max=4,exp=false,div=0.01,default=1,unit="amp"},
    {id="basenote",name="base note",min=10,max=200,exp=false,div=1,default=24,formatter=function(param) return musicutil.note_num_to_name(param:get(),true)end},
    {id="ratio",name="ratio",min=1,max=20,exp=false,div=1,default=6},
    {id="sweeptime",name="sweep time",min=0,max=200,exp=false,div=1,default=50,unit="ms"},
    {id="decay1",name="decay1",min=5,max=2000,exp=false,div=10,default=300,unit="ms"},
    {id="decay1L",name="decay1L",min=5,max=2000,exp=false,div=10,default=800,unit="ms"},
    {id="decay2",name="decay2",min=5,max=2000,exp=false,div=10,default=150,unit="ms"},
    {id="clicky",name="clicky",min=0,max=100,exp=false,div=1,default=0,unit="%"},
    {id="compressing",name="compressing",min=0,max=1,exp=false,div=1,default=1.0,response=1,formatter=function(param) return param:get()==1 and "yes" or "no" end},
    {id="compressible",name="compressible",min=0,max=1,exp=false,div=1,default=0.0,response=1,formatter=function(param) return param:get()==1 and "yes" or "no" end},
  }
  params:add_group("KICK",#params_menu)
  for _,pram in ipairs(params_menu) do
    params:add{
      type="control",
      id="kick_"..pram.id,
      name=pram.name,
      controlspec=controlspec.new(pram.min,pram.max,pram.exp and "exp" or "lin",pram.div,pram.default,pram.unit or "",pram.div/(pram.max-pram.min)),
      formatter=pram.formatter,
    }
  end
end

function params_meta()

  params:add_group("META",5)
  --params:add_option("norns_sync","norns sync",{"follower","follower+leader","leader"},2)
  params:add_option("load_default","load default on startup",{"n/a","no","yes"},1)
  params:set_action("load_default",function(x)
    if x==2 then
      os.execute("rm ".._path.data.."zyxdrasil/meta/load_default")
    elseif x==3 then
      os.execute("touch ".._path.data.."zyxdrasil/meta/load_default")
    end
  end)
  archive_:new()
end

function params_audioin()
  local params_menu={
    {id="amp",name="amp",min=0,max=2,exp=false,div=0.01,default=1.0},
    {id="pan",name="pan",min=-1,max=1,exp=false,div=0.01,default=-1,response=1},
    {id="compressing",name="compressing",min=0,max=1,exp=false,div=1,default=0.0,response=1,formatter=function(param) return param:get()==1 and "yes" or "no" end},
    {id="compressible",name="compressible",min=0,max=1,exp=false,div=1,default=0.0,response=1,formatter=function(param) return param:get()==1 and "yes" or "no" end},
    {id="sendreverb",name="reverb send",min=0,max=1,exp=false,div=0.01,default=0,response=1},
    {id="senddelay",name="delay send",min=0,max=1,exp=false,div=0.01,default=0,response=1},
  }
  params:add_group("AUDIO IN",#params_menu*2+1)
  params:add_option("audioin_linked","audio in",{"mono+mono","stereo"},2)
  local lrs={"L","R"}
  for _,pram in ipairs(params_menu) do
    for lri,lr in ipairs(lrs) do
      params:add{
        type="control",
        id="audioin"..pram.id..lr,
        name=pram.name.." "..lr,
        controlspec=controlspec.new(pram.min,pram.max,pram.exp and "exp" or "lin",pram.div,pram.default,pram.unit or "",pram.div/(pram.max-pram.min)),
        formatter=pram.formatter,
      }
      params:set_action("audioin"..pram.id..lr,function(v)
        engine.audionin_set(lr,pram.id,v)
        if params:get("audioin_linked")==2 then
          if pram.id~="pan" then
            params:set("audioin"..pram.id..lrs[3-lri],v,true)
            engine.audionin_set(lrs[3-lri],pram.id,v)
          else
            params:set("audioin"..pram.id..lrs[3-lri],-v,true)
            engine.audionin_set(lrs[3-lri],pram.id,-1*v)
          end
        end
      end)
    end
  end
  params:set("audioinpanR",1)
  params:set("audioinpanL",-1)
end

function check_reverb()
  local reverb_should_be_on=false
  if tracks==nil or params.lookup["play"]==nil then
    return
  end
  for i=1,8 do
    if params:get("play")==1 and tracks[i]~=nil and (tracks[i].v.send_reverb or 0)>0 then
      reverb_should_be_on=true
      break
    end
  end
  print("reverb_should_be_on",reverb_should_be_on)
  if params:get("reverb_on")==0 and reverb_should_be_on then
    print("check_reverb on")
    params:set("reverb_on",1)
  elseif params:get("reverb_on")==1 and not reverb_should_be_on then
    print("check_reverb off")
    params:set("reverb_on",0)
  end
end

function params_reverb()

  -- predelay: 20,
  -- input_amount: 100,
  -- input_lowpass_cutoff: 10000,
  -- input_highpass_cutoff: 100,
  -- input_diffusion_1: 75,
  -- input_diffusion_2: 62.5,
  -- tail_density: 70,
  -- decay: 50,
  -- damping: 5500,
  -- modulator_frequency: 1,
  -- modulator_depth: 0.1,
  local params_menu={
    {id="reverb_on",name="reverb",min=0,max=1,exp=false,div=1,default=0,formatter=function(param) return param:get()==1 and "ON" or "OFF" end},
    {id="decay",name="decay time",min=0.4,max=100,exp=false,div=0.1,default=4,unit="s"},
    {id="shimmer",name="shimmer",min=0,max=2,exp=false,div=0.01,default=0.15,formatter=function(param) return string.format("%2.0f%%",param:get()*100) end},
    {id="predelay",name="predelay",min=0,max=1000,exp=false,div=1,default=20.0,unit="ms"},
    {id="input_amount",name="input amount",min=0,max=100,exp=false,div=1,default=100.0,unit="%"},
    {id="input_lowpass_cutoff",name="lpf",min=10,max=18000,exp=true,div=10,default=10000,unit="Hz"},
    {id="input_highpass_cutoff",name="hpf",min=10,max=5000,exp=true,div=5,default=100,unit="Hz"},
    {id="input_diffusion_1",name="diffuser 1",min=0,max=100,exp=false,div=0.5,default=75,unit="%"},
    {id="input_diffusion_2",name="diffuser 2",min=0,max=100,exp=false,div=0.5,default=62.5,unit="%"},
    {id="tail_density",name="tail density",min=0,max=100,exp=false,div=0.5,default=70,unit="%"},
    {id="damping",name="damping",min=10,max=15000,exp=true,div=100,default=5500,unit="Hz"},
    {id="modulator_frequency",name="mod freq",min=0.01,max=4.0,exp=false,div=0.01,default=1.0,unit="Hz"},
    {id="modulator_depth",name="mod depth",min=0.0,max=10.0,exp=false,div=0.01,default=1.2},
    {id="compressible",name="compressible",min=0,max=1,exp=false,div=1,default=0.0,response=1,formatter=function(param) return param:get()==1 and "yes" or "no" end},
  }
  params:add_group("ZYXVERB",#params_menu)
  for _,pram in ipairs(params_menu) do
    params:add{
      type="control",
      id=pram.id,
      name=pram.name,
      controlspec=controlspec.new(pram.min,pram.max,pram.exp and "exp" or "lin",pram.div,pram.default,pram.unit or "",pram.div/(pram.max-pram.min)),
      formatter=pram.formatter,
    }
    params:set_action(pram.id,function(v)
      if pram.id=="reverb_on" then
        engine.reverb(v)
        if v==1 then
          for _,ppram in ipairs(params_menu) do
            v=params:get(ppram.id)
            if ppram.id=="decay" then
              v=util.clamp(100*math.exp(-1.1/v),0,100)
            end
            engine.reverb_set(ppram.id,v)
          end
        end
        do return end
      elseif params:get("reverb_on")==1 then
        if pram.id=="decay" then
          v=util.clamp(100*math.exp(-1.1/v),0,100)
        end
        engine.reverb_set(pram.id,v)
      end
    end)
  end
end

function params_sidechain()
  local params_menu={
    {id="sidechain_mult",name="amount",min=0,max=8,exp=false,div=0.1,default=2.0},
    {id="compress_thresh",name="threshold",min=0,max=1,exp=false,div=0.01,default=0.1},
    {id="compress_level",name="level",min=0,max=1,exp=false,div=0.01,default=0.1},
    {id="compress_attack",name="attack",min=0,max=1,exp=false,div=0.001,default=0.01,formatter=function(param) return (param:get()*1000).." ms" end},
    {id="compress_release",name="release",min=0,max=2,exp=false,div=0.01,default=0.2,formatter=function(param) return (param:get()*1000).." ms" end},
    {id="lpshelf",name="lp boost freq",min=12,max=127,exp=false,div=1,default=23,formatter=function(param) return musicutil.note_num_to_name(math.floor(param:get()),true)end,fn=function(x) return musicutil.note_num_to_freq(x) end},
    {id="lpgain",name="lp boost db",min=-48,max=36,exp=false,div=1,default=0,unit="dB"},
    {id="delay_feedback",name="tape feedback time",min=0.001,max=12,exp=false,div=0.1,default=1,unit="s"},
    {id="delay_time",name="tape delay time",min=0.01,max=4,exp=false,div=clock.get_beat_sec()/16,default=clock.get_beat_sec(),unit="s"},
    {id="tape_slow",name="tape slow",min=0,max=2,exp=false,div=0.01,default=0.0,formatter=function(param) return string.format("%2.0f%%",param:get()*100) end},
  }
  params:add_group("AUDIO OUT",#params_menu)
  for _,pram in ipairs(params_menu) do
    params:add{
      type="control",
      id=pram.id,
      name=pram.name,
      controlspec=controlspec.new(pram.min,pram.max,pram.exp and "exp" or "lin",pram.div,pram.default,pram.unit or "",pram.div/(pram.max-pram.min)),
      formatter=pram.formatter,
    }
    params:set_action(pram.id,function(v)
      engine.main_set(pram.id,pram.fn~=nil and pram.fn(v) or v)
    end)
  end
end


function params_midi()
  params:add_group("MIDI",4)
  params:add_separator("midi_sync_sep","midi start stop receive")
  params:add_option("midi_dev_sync","",midi_device_list,1)
  params:add_separator("midi_sync_sep2","midi note receive")
  params:add_option("midi_dev_note","",midi_device_list,1)
end

function add_midi_devs()
      -- midi
      midi_device={{name="none",note_on=function()end,note_off=function()end,start=function()end,stop=function()end,}}
      midi_device_list={"none"}
      for i,dev in pairs(midi.devices) do
        if dev.port~=nil then
          local connection=midi.connect(dev.port)
          local name=string.lower(dev.name).." "..i
          local dev_name = string.lower(dev.name)
          print("adding "..name.." as midi device")
          table.insert(midi_device_list,name)
          table.insert(midi_device,{
            name=name,
            dev_name=dev_name,
            note_on=function(note,vel,ch) connection:note_on(math.floor(note),math.floor(vel),ch) end,
            note_off=function(note,vel,ch) connection:note_off(math.floor(note),math.floor(vel),ch) end,
            start = function() connection:start() end, 
            stop = function() connection:stop() end,
            cc = function(cc,val,ch) connection:cc(math.floor(cc), math.floor(val), ch) end,
          })
          connection.event=function(data)
            local msg=midi.to_msg(data)
            local msg_ch = msg.ch
            if msg_ch == nil then
              msg_ch = 1
            end
            local name = string.lower(connection.device.name)
            local i = util.clamp(msg_ch,1,10)
            local note = msg.note
            local d = { ["duration"] = 96,["duration_scaled"] = 1.6,["start"] = 193,["mods"] = { } ,["note_to_emit"] = note,["m"] = note,}
            local mods = {}
            d.duration_scaled=d.duration*(clock.get_beat_sec()/24)
            if msg.type=="clock" then
              do return end
            end
            if msg.type=='start' or msg.type=='continue' then
              if(midi_device[params:get("midi_dev_sync")].dev_name == name) then
                play(1)
              end
              -- OP-1 fix for transport
              --why reset()? produces error
              --reset() 
            elseif msg.type=="stop" then
              if(midi_device[params:get("midi_dev_sync")].dev_name == name) then
                stop(1)
              end
            elseif msg.type=="note_on" then
              if(midi_device[params:get("midi_dev_note")].dev_name == name) then
                local i=util.clamp(msg_ch,1,8)
                local fn=tracks[i].play_fn[tracks[i]:type()]
                if fn~=nil then
                  fn.note_on(d,mods)
                end
              end
            elseif msg.type=="note_off" then
              if(midi_device[params:get("midi_dev_note")].dev_name == name) then
                local i=util.clamp(msg_ch,1,8)
                note = note + params:get(i.."pitch")
                engine.note_off(i,note)
              end
            end
          end
        end
      end
end


