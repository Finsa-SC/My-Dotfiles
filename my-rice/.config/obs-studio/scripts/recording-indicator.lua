
obs = obslua

local status_file = os.getenv("HOME") ..
    "/.local/state/quickshell/recording"
local temp_file = status_file .. ".tmp"

local recording = false
local paused = false
local elapsed_seconds = 0
local last_tick = nil
local last_written = nil

local function format_time(seconds)
    seconds = math.max(0, math.floor(seconds))

    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60

    return string.format("%02d:%02d:%02d", hours, minutes, secs)
end

local function write_status()
    local value = string.format(
        "%s|%s|%s",
        recording and "true" or "false",
        format_time(elapsed_seconds),
        paused and "true" or "false"
    )

    if value == last_written then
        return
    end

    local file, err = io.open(temp_file, "w")
    if not file then
        obs.script_log(
            obs.LOG_ERROR,
            "[Recording Indicator] Cannot open status file: " .. tostring(err)
        )
        return
    end

    file:write(value, "\n")
    file:close()

    local ok, rename_err = os.rename(temp_file, status_file)
    if not ok then
        obs.script_log(
            obs.LOG_ERROR,
            "[Recording Indicator] Cannot replace status file: " .. tostring(rename_err)
        )
        os.remove(temp_file)
        return
    end

    last_written = value
end

local function update_elapsed()
    if not recording or paused then
        last_tick = os.time()
        return
    end

    local now = os.time()

    if last_tick then
        elapsed_seconds = elapsed_seconds + math.max(0, now - last_tick)
    end

    last_tick = now
end

local function update_status()
    local active = obs.obs_frontend_recording_active()
    local is_paused = active and obs.obs_frontend_recording_paused() or false

    if active then
        if not recording then
            recording = true
            paused = is_paused
            elapsed_seconds = 0
            last_tick = os.time()
        elseif is_paused ~= paused then
            update_elapsed()
            paused = is_paused
            last_tick = os.time()
        else
            update_elapsed()
        end
    else
        recording = false
        paused = false
        elapsed_seconds = 0
        last_tick = nil
    end

    write_status()
end

local function on_event(event)
    if event == obs.OBS_FRONTEND_EVENT_RECORDING_STARTED then
        recording = true
        paused = false
        elapsed_seconds = 0
        last_tick = os.time()
        write_status()

    elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_PAUSED then
        update_elapsed()
        paused = true
        last_tick = os.time()
        write_status()

    elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_UNPAUSED then
        paused = false
        last_tick = os.time()
        write_status()

    elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_STOPPED then
        recording = false
        paused = false
        elapsed_seconds = 0
        last_tick = nil
        write_status()
    end
end

function script_load(settings)
    local state_dir = os.getenv("HOME") ..
        "/.local/state/quickshell"

    os.execute("mkdir -p " .. string.format("%q", state_dir))

    recording = obs.obs_frontend_recording_active()
    paused = recording and obs.obs_frontend_recording_paused() or false

    elapsed_seconds = 0
    last_tick = os.time()

    obs.obs_frontend_add_event_callback(on_event)

    -- Sync current OBS state immediately.
    update_status()

    -- Poll as a fallback for missed frontend events.
    obs.timer_add(update_status, 250)

    obs.script_log(
        obs.LOG_INFO,
        "[Recording Indicator] Loaded; OBS recording state is being monitored"
    )
end

function script_unload()
    obs.timer_remove(update_status)
    obs.obs_frontend_remove_event_callback(on_event)

    recording = false
    paused = false
    elapsed_seconds = 0
    last_tick = nil

    write_status()

    obs.script_log(
        obs.LOG_INFO,
        "[Recording Indicator] Unloaded"
    )
end
