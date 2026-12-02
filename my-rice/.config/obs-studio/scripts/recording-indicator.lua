
obs = obslua

local status_file = os.getenv("HOME") ..
    "/.local/state/quickshell/recording"

local function write_status(value)
    local file = io.open(status_file, "w")
    if file then
        file:write(value)
        file:close()
    end
end

function on_event(event)
    if event == obs.OBS_FRONTEND_EVENT_RECORDING_STARTED then
        write_status("true")
    elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_STOPPED then
        write_status("false")
    end
end

function script_load(settings)
    os.execute("mkdir -p " ..
        os.getenv("HOME") .. "/.local/state/quickshell")

    write_status(
        obs.obs_frontend_recording_active() and "true" or "false"
    )

    obs.obs_frontend_add_event_callback(on_event)
end

function script_unload()
    write_status("false")
end
