-- Settings.app (Klink) controller — Full 9-Plug Switchboard Suite (Kahlua Lua 5.5)
-- Genuine 1:1 elementary OS 8 visual & behavioral parity over Ruby / Emerald / Milotic.

local MOD_CTRL = 0x04
local MOD_ALT  = 0x08

local active_page = "page-home"
local desktop_active_tab = 0
local search_query = ""
local last_search_matches = {}
local is_syncing = false
local show_tech = false

-- Authoritative live desktop state (synced from ui_sys_info / on_appearance_changed / on_prefs_changed)
local current_theme = 0
local current_accent = 0
local current_scale_idx = 0
local night_light_enabled = false
local night_light_warmth = 50
local hot_corners_enabled = false
local dock_intellihide = 1
local dock_icon_size = 48
local dock_show_ws = true
local panel_trans = true
local dim_wallpaper = false
local text_scale = 0
local clock_24h = 1
local dnd_enabled = 0
local natural_scroll = 0
local reduce_motion = 0
local win_ctrl_side = 0
local win_ctrl_order = 0

local win_order_labels = {
    "Close · Minimize · Maximize",
    "Minimize · Maximize · Close",
    "Close · Maximize · Minimize",
    "Maximize · Minimize · Close",
    "Minimize · Close · Maximize",
    "Maximize · Close · Minimize"
}

local wc_order_slots = {
    [0] = { "close", "min", "max" },
    [1] = { "min", "max", "close" },
    [2] = { "close", "max", "min" },
    [3] = { "max", "min", "close" },
    [4] = { "min", "close", "max" },
    [5] = { "max", "close", "min" },
}

local wc_btn_meta = {
    close = { full = "Close" },
    min   = { full = "Minimize" },
    max   = { full = "Maximize" },
}

local wc_drag = {
    active = false,
    left_pending = false,
    timer_armed = false,
    btn = nil,
    orig_side = 0,
    orig_order = 0,
    preview_side = 0,
    preview_slots = nil,
}

-- Live hardware EDID display telemetry (synced from ui_sys_info)
local disp_name = "Primary Display"
local disp_w = 0
local disp_h = 0
local disp_hz = 0
local disp_mm_w = 0
local disp_mm_h = 0
local disp_ppi = 0
local disp_has_edid = false

-- Wallpaper gallery, hero & progressive thumbnail state
local wp_items = {}
local wp_active_id = "auto"
local wp_active_target = "default:auto"
local wp_active_label = "Auto (Follows Style)"
local wp_fill_mode = 0
local wp_is_solid = false
local wp_solid_idx = -1
local wp_thumb_queue_idx = 0
local wp_thumb_timer_active = false
local wp_media_loaded = false
local wp_loaded_slots = {}

local wp_solids = {
    { name = "Accent",     spec = "default:solid",  cls = "wp-solid-accent",     hex = "Accent",  argb = 0 },
    { name = "Slate",      spec = "solid:#1E2430",  cls = "wp-solid-slate",      hex = "#1E2430", argb = 0xFF1E2430 },
    { name = "Midnight",   spec = "solid:#121826",  cls = "wp-solid-midnight",   hex = "#121826", argb = 0xFF121826 },
    { name = "Ocean",      spec = "solid:#1B4965",  cls = "wp-solid-ocean",      hex = "#1B4965", argb = 0xFF1B4965 },
    { name = "Forest",     spec = "solid:#1E3A2F",  cls = "wp-solid-forest",     hex = "#1E3A2F", argb = 0xFF1E3A2F },
    { name = "Plum",       spec = "solid:#3B234A",  cls = "wp-solid-plum",       hex = "#3B234A", argb = 0xFF3B234A },
    { name = "Terracotta", spec = "solid:#7C3A2D",  cls = "wp-solid-terracotta", hex = "#7C3A2D", argb = 0xFF7C3A2D },
    { name = "Sand",       spec = "solid:#C8B8A2",  cls = "wp-solid-sand",       hex = "#C8B8A2", argb = 0xFFC8B8A2 },
    { name = "Mist",       spec = "solid:#94A3B8",  cls = "wp-solid-mist",       hex = "#94A3B8", argb = 0xFF94A3B8 }
}
local wp_fit_targets = { "fit:zoom", "fit:centered", "fit:spanned" }
local wp_fit_keys    = { "zoom", "centered", "spanned" }
local wp_fit_names   = { "Zoom", "Centered", "Spanned" }
local wp_fit_descs   = { "Zoom to fill display", "Centered at native resolution", "Spanned across display" }
local nl_media_loaded = false

-- System Font picker state
local font_items = {}
local font_active_path = ""
local font_custom_path = ""

-- Installed apps & capability inspector state
local scanned_apps = {}
local selected_app_name = "Settings.app"

-- Per-app notification preferences & Sound/Power state
local notif_apps = {}
local selected_notif_idx = 1
local sound_power = {
    volume = 75,
    muted = false,
    alert_sound = true,
    power_mode = 1,
    display_sleep = 1,
    power_btn = 0
}

local accent_names = {
    "Blue", "Purple", "Pink", "Red",
    "Orange", "Yellow", "Green", "Graphite"
}

local scale_values   = { 65536, 81920, 98304, 131072 }
local scale_labels   = { "100% (1.0x)", "125% (1.25x)", "150% (1.5x)", "200% (2.0x)" }
local scale_pcts     = { "100%", "125%", "150%", "200%" }
local scale_pct_nums = { 100, 125, 150, 200 }

local desktop_tab_ids  = { "dtab-appearance", "dtab-wallpaper", "dtab-dock", "dtab-multitasking" }
local displays_tab_ids = { "disptab-displays", "disptab-nightlight" }
local keyboard_tab_ids = { "kbtab-layout", "kbtab-behavior", "kbtab-shortcuts" }
local mouse_tab_ids    = { "mstab-clicking", "mstab-mouse", "mstab-touchpad" }
local apps_tab_ids     = { "appstab-defaults", "appstab-installed" }
local system_tab_ids   = { "systab-os", "systab-hw" }

-- Hot corners wire values match Porygon (TL | TR<<8 | BL<<16 | BR<<24; 0=None, 1=Multitasking View)
local corner_actions = {
    "Do Nothing",
    "Multitasking View",
    "Applications Menu",
    "Maximize Window"
}
-- 1-indexed into corner_actions (wire value = state - 1); default BL = 1 (Multitasking View)
local corner_state = { tl = 1, tr = 1, bl = 2, br = 1 }
local hc_demo_corner = "bl"

-- Deep Switchboard Search Index: Plug -> Section -> Setting (jumps directly to plug + sub-tab)
local search_index = {
    -- Plug 1: Desktop
    { title = "Desktop", crumb = "Personal → Desktop", keywords = "desktop appearance style wallpaper dock panel multitasking", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Light Style", crumb = "Desktop → Appearance → Style", keywords = "default light theme appearance bright day white style", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Dark Style", crumb = "Desktop → Appearance → Style", keywords = "dark theme night mode black style appearance", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Dim Wallpaper With Dark Style", crumb = "Desktop → Appearance → Style", keywords = "dim wallpaper dark scrim", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Accent Color", crumb = "Desktop → Appearance → Accent Color", keywords = "accent color aqua blue purple pink red orange yellow green graphite palette tint", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Window Controls", crumb = "Desktop → Appearance → Window Controls", keywords = "window controls buttons close minimize maximize traffic lights header bar left right", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Position", crumb = "Desktop → Appearance → Window Controls", keywords = "window controls position side left right header bar buttons", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Button Order", crumb = "Desktop → Appearance → Window Controls", keywords = "window controls button order close minimize maximize traffic lights", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Text Size", crumb = "Desktop → Appearance → Text & Motion", keywords = "text size scale default large larger accessibility readability", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "System Font", crumb = "Desktop → Appearance → System Font", keywords = "system font typeface typography family inter ttf otf woff glyf custom font file", icon = "preferences-desktop-font", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Reduce Motion", crumb = "Desktop → Appearance → Text & Motion", keywords = "reduce motion animations accessibility", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Always Show Scrollbars", crumb = "Desktop → Appearance → Text & Motion", keywords = "scrollbars overlay accessibility", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-appearance", tabs_id = "desktop-tabs", tab_idx = 0 },
    { title = "Wallpaper", crumb = "Desktop → Wallpaper", keywords = "wallpaper background photo image picture solid color zoom centered spanned import", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-wallpaper", tabs_id = "desktop-tabs", tab_idx = 1 },
    { title = "Import Photo Wallpaper", crumb = "Desktop → Wallpaper → Import Photo", keywords = "import photo chooser wallpaper file", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-wallpaper", tabs_id = "desktop-tabs", tab_idx = 1 },
    { title = "Hide Dock (Intellihide)", crumb = "Desktop → Dock & Panel → Hide Dock", keywords = "dock intellihide autohide hide panel maximize", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-dock", tabs_id = "desktop-tabs", tab_idx = 2 },
    { title = "Dock Icon Size", crumb = "Desktop → Dock & Panel → Dock Icon Size", keywords = "dock icon size scale", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-dock", tabs_id = "desktop-tabs", tab_idx = 2 },
    { title = "Dynamic Top Bar Transparency", crumb = "Desktop → Dock & Panel → Top Panel", keywords = "panel transparency translucent top bar workspace switcher", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-dock", tabs_id = "desktop-tabs", tab_idx = 2 },
    { title = "Hot Corners", crumb = "Desktop → Multitasking → Hot Corners", keywords = "hot corner corners multitasking view overview screen edge top bottom left right", icon = "preferences-desktop", page = "page-desktop", page_title = "Desktop", stack_id = "desktop-stack", tab_id = "dtab-multitasking", tabs_id = "desktop-tabs", tab_idx = 3 },

    -- Plug 2: Displays
    { title = "Displays", crumb = "Hardware → Displays", keywords = "displays monitor screen resolution arrangement", icon = "preferences-desktop-display", page = "page-displays", page_title = "Displays", stack_id = "displays-stack", tab_id = "disptab-displays", tabs_id = "displays-tabs", tab_idx = 0 },
    { title = "Display Scale", crumb = "Displays → Displays → Display Scale", keywords = "display scale scaling hidpi dpi 100 125 150 200 zoom factor", icon = "preferences-desktop-display", page = "page-displays", page_title = "Displays", stack_id = "displays-stack", tab_id = "disptab-displays", tabs_id = "displays-tabs", tab_idx = 0 },
    { title = "Detect Displays", crumb = "Displays → Displays → Mirror & Detect", keywords = "detect displays mirror monitor primary", icon = "preferences-desktop-display", page = "page-displays", page_title = "Displays", stack_id = "displays-stack", tab_id = "disptab-displays", tabs_id = "displays-tabs", tab_idx = 0 },
    { title = "Night Light", crumb = "Displays → Night Light", keywords = "night light redshift eye strain blue light evening", icon = "preferences-desktop-display", page = "page-displays", page_title = "Displays", stack_id = "displays-stack", tab_id = "disptab-nightlight", tabs_id = "displays-tabs", tab_idx = 1 },
    { title = "Color Temperature Warmth", crumb = "Displays → Night Light → Color Temperature", keywords = "warm warmth kelvin temperature night light amber", icon = "preferences-desktop-display", page = "page-displays", page_title = "Displays", stack_id = "displays-stack", tab_id = "disptab-nightlight", tabs_id = "displays-tabs", tab_idx = 1 },

    -- Plug 3: Keyboard
    { title = "Keyboard", crumb = "Hardware → Keyboard", keywords = "keyboard typing layout repeat shortcuts hotkeys", icon = "preferences-desktop-keyboard", page = "page-keyboard", page_title = "Keyboard", stack_id = "keyboard-stack", tab_id = "kbtab-layout", tabs_id = "keyboard-tabs", tab_idx = 0 },
    { title = "Keyboard Layout", crumb = "Keyboard → Layout → English (US)", keywords = "layout keymap english us compose caps lock super test", icon = "preferences-desktop-keyboard", page = "page-keyboard", page_title = "Keyboard", stack_id = "keyboard-stack", tab_id = "kbtab-layout", tabs_id = "keyboard-tabs", tab_idx = 0 },
    { title = "Key Repeat", crumb = "Keyboard → Behavior → Key Repeat", keywords = "key repeat delay speed interval typing cursor blink sticky bounce slow keys", icon = "preferences-desktop-keyboard", page = "page-keyboard", page_title = "Keyboard", stack_id = "keyboard-stack", tab_id = "kbtab-behavior", tabs_id = "keyboard-tabs", tab_idx = 1 },
    { title = "Keyboard Shortcuts", crumb = "Keyboard → Shortcuts", keywords = "shortcut shortcuts hotkeys bindings super alt tab f4 terminal copy paste", icon = "preferences-desktop-keyboard", page = "page-keyboard", page_title = "Keyboard", stack_id = "keyboard-stack", tab_id = "kbtab-shortcuts", tabs_id = "keyboard-tabs", tab_idx = 2 },

    -- Plug 4: Mouse & Touchpad
    { title = "Mouse & Touchpad", crumb = "Hardware → Mouse & Touchpad", keywords = "mouse touchpad trackpad pointer cursor clicking gestures", icon = "preferences-desktop-peripherals", page = "page-mouse", page_title = "Mouse & Touchpad", stack_id = "mouse-stack", tab_id = "mstab-clicking", tabs_id = "mouse-tabs", tab_idx = 0 },
    { title = "Primary Mouse Button", crumb = "Mouse & Touchpad → Clicking → Primary Button", keywords = "primary button left right handed double click speed middle paste", icon = "preferences-desktop-peripherals", page = "page-mouse", page_title = "Mouse & Touchpad", stack_id = "mouse-stack", tab_id = "mstab-clicking", tabs_id = "mouse-tabs", tab_idx = 0 },
    { title = "Pointer Speed & Natural Scrolling", crumb = "Mouse & Touchpad → Mouse", keywords = "pointer speed acceleration natural scrolling wheel mouse sensitivity", icon = "preferences-desktop-peripherals", page = "page-mouse", page_title = "Mouse & Touchpad", stack_id = "mouse-stack", tab_id = "mstab-mouse", tabs_id = "mouse-tabs", tab_idx = 1 },
    { title = "Touchpad Tap to Click & Gestures", crumb = "Mouse & Touchpad → Touchpad & Gestures", keywords = "touchpad tap click drag two finger edge scroll swipe gestures ignore typing", icon = "preferences-desktop-peripherals", page = "page-mouse", page_title = "Mouse & Touchpad", stack_id = "mouse-stack", tab_id = "mstab-touchpad", tabs_id = "mouse-tabs", tab_idx = 2 },

    -- Plug 5: Notifications
    { title = "Notifications", crumb = "Personal → Notifications", keywords = "notifications alerts banners bell bubbles sounds center", icon = "preferences-system-notifications", page = "page-notifications", page_title = "Notifications" },
    { title = "Do Not Disturb", crumb = "Notifications → Do Not Disturb", keywords = "dnd do not disturb quiet silence mute banner purple", icon = "preferences-system-notifications", page = "page-notifications", page_title = "Notifications" },
    { title = "Send Test Notification", crumb = "Notifications → Notification Preview", keywords = "test notify preview banner alert", icon = "preferences-system-notifications", page = "page-notifications", page_title = "Notifications" },
    { title = "Application Alerts", crumb = "Notifications → Application Alerts", keywords = "bubbles sounds notification center per app alerts", icon = "preferences-system-notifications", page = "page-notifications", page_title = "Notifications" },

    -- Plug 6: Network
    { title = "Network", crumb = "Network → Wired Ethernet", keywords = "network ethernet wired internet connection dhcp", icon = "preferences-system-network", page = "page-network", page_title = "Network" },
    { title = "IPv4 Configuration & DNS", crumb = "Network → Wired Ethernet → Connection Details", keywords = "ip ipv4 dhcp gateway router dns tcp tls traffic", icon = "preferences-system-network", page = "page-network", page_title = "Network" },

    -- Plug 10: Sound
    { title = "Sound", crumb = "Hardware → Sound", keywords = "sound audio volume speaker headphones mute alert output", icon = "preferences-desktop-sound", page = "pane-sound", page_title = "Sound" },
    { title = "Output Volume & Mute", crumb = "Sound → Output Volume", keywords = "volume loudness mute silence speakers audio", icon = "preferences-desktop-sound", page = "pane-sound", page_title = "Sound" },
    { title = "Alert Sound & Output Device", crumb = "Sound → Alerts & Output Device", keywords = "alert sound chime device built-in audio", icon = "preferences-desktop-sound", page = "pane-sound", page_title = "Sound" },

    -- Plug 11: Power
    { title = "Power", crumb = "Hardware → Power", keywords = "power battery energy sleep suspend shutdown performance saver balanced", icon = "preferences-system-power", page = "pane-power", page_title = "Power" },
    { title = "Power Mode", crumb = "Power → Power Mode", keywords = "power mode saver balanced performance cpu energy", icon = "preferences-system-power", page = "pane-power", page_title = "Power" },
    { title = "Turn Off Display & Power Button", crumb = "Power → Sleep & Power Button", keywords = "display sleep screen off inactive power button shut down suspend ask", icon = "preferences-system-power", page = "pane-power", page_title = "Power" },

    -- Plug 7: Applications
    { title = "Applications", crumb = "Personal → Applications", keywords = "applications apps bundles defaults permissions", icon = "preferences-desktop-applications", page = "page-applications", page_title = "Applications", stack_id = "apps-stack", tab_id = "appstab-defaults", tabs_id = "apps-tabs", tab_idx = 0 },
    { title = "Default Applications", crumb = "Applications → Default Apps", keywords = "default terminal code editor files image viewer monitor", icon = "preferences-desktop-applications", page = "page-applications", page_title = "Applications", stack_id = "apps-stack", tab_id = "appstab-defaults", tabs_id = "apps-tabs", tab_idx = 0 },
    { title = "Installed Apps", crumb = "Applications → Installed Apps", keywords = "installed apps capabilities permissions sandbox slots inspector app.toml security", icon = "preferences-desktop-applications", page = "page-applications", page_title = "Applications", stack_id = "apps-stack", tab_id = "appstab-installed", tabs_id = "apps-tabs", tab_idx = 1 },

    -- Plug 8: Date & Time
    { title = "Date & Time", crumb = "System → Date & Time", keywords = "date time clock calendar utc", icon = "preferences-system-time", page = "page-datetime", page_title = "Date & Time" },
    { title = "Time Format (12-Hour / 24-Hour)", crumb = "Date & Time → Time Format", keywords = "clock format 12h 24h am pm hour top bar panel", icon = "preferences-system-time", page = "page-datetime", page_title = "Date & Time" },
    { title = "Show Date & Day of Week", crumb = "Date & Time → Panel Date & Calendar", keywords = "show date weekday week numbers panel top bar calendar", icon = "preferences-system-time", page = "page-datetime", page_title = "Date & Time" },

    -- Plug 12: Users & Accounts
    { title = "Users & Accounts", crumb = "System → Users & Accounts", keywords = "users accounts password lock screen login administrator standard profile", icon = "system-users", page = "pane-users", page_title = "Users & Accounts" },
    { title = "Change Password & Screen Lock", crumb = "Users & Accounts → Change Password", keywords = "change password lock screen super+l security authentication", icon = "system-users", page = "pane-users", page_title = "Users & Accounts" },
    { title = "Add User Account", crumb = "Users & Accounts → Accounts", keywords = "add create user account administrator standard multi-user", icon = "system-users", page = "pane-users", page_title = "Users & Accounts" },

    -- Plug 9: System
    { title = "System & Operating System", crumb = "System → Operating System", keywords = "system about ruby os version", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-os", tabs_id = "system-tabs", tab_idx = 0 },
    { title = "Run Welcome Onboarding", crumb = "System → Operating System → System Actions", keywords = "onboarding welcome setup first run wizard", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-os", tabs_id = "system-tabs", tab_idx = 0 },
    { title = "Open System Monitor", crumb = "System → Operating System → System Actions", keywords = "system monitor processes cpu usage", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-os", tabs_id = "system-tabs", tab_idx = 0 },
    { title = "Restore Default Settings", crumb = "System → Operating System → Restore Defaults", keywords = "restore reset factory defaults", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-os", tabs_id = "system-tabs", tab_idx = 0 },
    { title = "Hardware, CPU & Memory (RAM)", crumb = "System → Hardware", keywords = "hardware cpu cores processor ram memory architecture x86_64 aarch64 graphics", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-hw", tabs_id = "system-tabs", tab_idx = 1 },
    { title = "Storage", crumb = "System → Hardware → Storage", keywords = "storage disk capacity volume space", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-hw", tabs_id = "system-tabs", tab_idx = 1 },
    { title = "Show Technical Details", crumb = "System → Hardware → Technical Details", keywords = "technical details architecture kernel filesystem clock source runtime slots capabilities", icon = "computer", page = "page-system", page_title = "System", stack_id = "system-stack", tab_id = "systab-hw", tabs_id = "system-tabs", tab_idx = 1 }
}

-- Known metadata for built-in system apps (plain-English permissions + technical metadata)
local perm_labels = {
    storage_folder   = "Access files and folders",
    system_settings  = "Change system settings",
    console_stream   = "Terminal shell access",
    system_telemetry = "View system activity",
    shell_control    = "Desktop control"
}

local function format_plain_perms(perm_keys)
    if perm_keys == nil or #perm_keys == 0 then
        return "No extra permissions"
    end
    local out = {}
    for i = 1, #perm_keys do
        local k = perm_keys[i]
        table.insert(out, perm_labels[k] or k)
    end
    return table.concat(out, ", ")
end

local known_apps = {
    ["Settings.app"]    = { title = "System Settings", icon = "preferences-system",       runtime = "Kahlua", raw_caps = "system_settings, storage_folder", perm_keys = { "system_settings", "storage_folder" }, elevated = true,  desc = "Configure system preferences, wallpapers, fonts, and installed apps." },
    ["Files.app"]       = { title = "Files",           icon = "system-file-manager",      runtime = "Kahlua", raw_caps = "storage_folder, system_settings", perm_keys = { "storage_folder", "system_settings" }, elevated = true,  desc = "Browse your files and folders, and set desktop wallpapers." },
    ["Terminal.app"]    = { title = "Terminal",        icon = "utilities-terminal",       runtime = "Native", raw_caps = "console_stream",                  perm_keys = { "console_stream" },                    elevated = true,  desc = "Run commands in an interactive terminal shell." },
    ["Code.app"]        = { title = "Code",            icon = "accessories-text-editor",  runtime = "Native", raw_caps = "storage_folder",                  perm_keys = { "storage_folder" },                    elevated = true,  desc = "Open, edit, and save text and source code files." },
    ["Onboarding.app"]  = { title = "Onboarding",      icon = "system-software-install",  runtime = "Kahlua", raw_caps = "system_settings",                 perm_keys = { "system_settings" },                   elevated = true,  desc = "Set up your preferred style, accent color, display scale, and dock." },
    ["Showcase.app"]    = { title = "Showcase",        icon = "applications-development", runtime = "Kahlua", raw_caps = "None (Slots 3–6 only)",           perm_keys = {},                                      elevated = false, desc = "Preview standard interface controls and layouts." },
    ["Calculator.app"]  = { title = "Calculator",      icon = "accessories-calculator",   runtime = "Kahlua", raw_caps = "None (Slots 3–6 only)",           perm_keys = {},                                      elevated = false, desc = "Perform everyday arithmetic calculations." },
    ["Monitor.app"]     = { title = "System Monitor",  icon = "utilities-system-monitor", runtime = "Kahlua", raw_caps = "system_settings, storage_folder", perm_keys = { "system_settings", "storage_folder" }, elevated = true,  desc = "View system performance, memory, storage, and installed apps." },
    ["ImageViewer.app"] = { title = "Image Viewer",    icon = "multimedia-photo-viewer",  runtime = "Kahlua", raw_caps = "storage_folder",                  perm_keys = { "storage_folder" },                    elevated = true,  desc = "Open and view images and artwork from your folders." }
}

local default_app_order = {
    "Terminal.app",
    "Code.app",
    "Files.app",
    "Settings.app",
    "Showcase.app",
    "Onboarding.app",
    "Calculator.app",
    "Monitor.app",
    "ImageViewer.app"
}

local GFS_TOTAL_BYTES = 16 * 1024 * 1024

-- ============================================================================
-- Freestanding Kahlua Helpers (No table.sort / string.format / string.gsub)
-- ============================================================================

local function format_bytes(bytes)
    if bytes == nil or bytes <= 0 then
        return "0 B"
    end
    if bytes >= 1048576 then
        local mib = math.floor(bytes / 1048576)
        local tenths = math.floor(((bytes - (mib * 1048576)) * 10) / 1048576)
        return tostring(mib) .. "." .. tostring(tenths) .. " MiB"
    elseif bytes >= 1024 then
        return tostring(math.floor(bytes / 1024)) .. " KiB"
    end
    return tostring(bytes) .. " B"
end

local function trim_str(s)
    if s == nil then return "" end
    local n = string.len(s)
    local a = 1
    while a <= n and string.sub(s, a, a) == " " do a = a + 1 end
    local b = n
    while b >= a and string.sub(s, b, b) == " " do b = b - 1 end
    if a > b then return "" end
    return string.sub(s, a, b)
end

local function base_name(path)
    if path == nil then return "" end
    local n = string.len(path)
    local i = n
    while i >= 1 do
        if string.sub(path, i, i) == "/" then
            return string.sub(path, i + 1, n)
        end
        i = i - 1
    end
    return path
end

local function is_app_bundle_entry(ent)
    if ent == nil or ent.name == nil then return false end
    if ent.is_app then return true end
    local nm = tostring(ent.name)
    local n = string.len(nm)
    return n > 4 and string.lower(string.sub(nm, n - 3, n)) == ".app"
end

local function app_display_name(bundle_name)
    local meta = known_apps[bundle_name]
    if meta ~= nil and meta.title ~= nil then
        return meta.title
    end
    local n = string.len(bundle_name)
    if n > 4 and string.lower(string.sub(bundle_name, n - 3, n)) == ".app" then
        return string.sub(bundle_name, 1, n - 4)
    end
    return bundle_name
end

-- Insertion sort for ranked search matches (tier ascending, then lowercase title ascending)
local function sort_ranked_matches(arr)
    for i = 2, #arr do
        local cur = arr[i]
        local j = i - 1
        while j >= 1 do
            local prev = arr[j]
            local swap = false
            if cur.tier < prev.tier then
                swap = true
            elseif cur.tier == prev.tier and cur.sort_key < prev.sort_key then
                swap = true
            end
            if not swap then break end
            arr[j + 1] = prev
            j = j - 1
        end
        arr[j + 1] = cur
    end
end

-- Forward declarations for plug refreshers
local refresh_apps_list
local refresh_sys_info
local refresh_wallpapers
local refresh_fonts
local refresh_notif_apps
local apply_search_filter
local sync_appearance_from_desktop
local refresh_users_pane
local start_wp_media_loading
local load_desktop_preview_media
local release_wp_media
local load_displays_media
local release_displays_media
local update_style_previews
local update_wp_hero_preview
local update_wp_hero_meta
local load_wp_hero_media
local sync_wallpaper_from_toml
local update_dock_preview
local update_hc_preview
local update_display_card
local update_night_light_preview
local apply_win_ctrl_ui

-- ============================================================================
-- History-Aware Yosemite Navigation & Deep Search Engine
-- ============================================================================

local NAV_HISTORY_CAP = 32
local nav_back_stack = {}
local nav_fwd_stack = {}
local current_route = { page = "page-home", title = "System Preferences" }

local function push_nav_stack(stack, route)
    if route == nil then return end
    if #stack >= NAV_HISTORY_CAP then
        table.remove(stack, 1)
    end
    table.insert(stack, route)
end

local function sync_nav_chrome()
    ui_set_disabled("btn-nav-back", #nav_back_stack == 0)
    ui_set_disabled("btn-nav-fwd", #nav_fwd_stack == 0)
    ui_set_disabled("btn-show-all", active_page == "page-home")
end

local function prepare_pane(page_id, tab_idx)
    if page_id == "page-applications" then
        refresh_apps_list()
    elseif page_id == "page-system" then
        refresh_sys_info()
    elseif page_id == "page-desktop" then
        refresh_wallpapers()
        refresh_fonts()
        load_desktop_preview_media()
        update_style_previews()
        update_dock_preview()
        update_hc_preview()
        local eff_tab = (tab_idx ~= nil) and tab_idx or desktop_active_tab
        if eff_tab == 1 then
            start_wp_media_loading()
        end
    elseif page_id == "page-notifications" then
        refresh_notif_apps()
    elseif page_id == "page-displays" then
        sync_appearance_from_desktop()
        load_displays_media()
    elseif page_id == "page-keyboard" then
        if render_keymap_pane ~= nil then
            render_keymap_pane()
        end
    elseif page_id == "pane-users" then
        ui_set_text("user-pw-feedback", "")
        ui_set_text("user-create-feedback", "")
        refresh_users_pane()
    end
end

local function apply_route(route, opts)
    if route == nil or route.page == nil then return end
    opts = opts or {}
    local page_id = route.page

    if active_page == "page-desktop" and page_id ~= "page-desktop" then
        release_wp_media()
    end
    if active_page == "page-displays" and page_id ~= "page-displays" then
        release_displays_media()
    end

    active_page = page_id
    current_route = {
        page = page_id,
        title = route.title or "System Preferences",
        stack_id = route.stack_id,
        tab_id = route.tab_id,
        tabs_id = route.tabs_id,
        tab_idx = route.tab_idx
    }

    if not opts.keep_focus then
        ui_focus(nil)
    end

    ui_set_active("settings-stack", page_id)
    ui_set_text("hdr-title", current_route.title)

    if current_route.stack_id ~= nil and current_route.tab_id ~= nil then
        ui_set_active(current_route.stack_id, current_route.tab_id)
        if current_route.tabs_id ~= nil and current_route.tab_idx ~= nil then
            ui_set_value(current_route.tabs_id, current_route.tab_idx)
        end
        if current_route.stack_id == "desktop-stack" and current_route.tab_idx ~= nil then
            desktop_active_tab = current_route.tab_idx
        end
    end

    prepare_pane(page_id, current_route.tab_idx)

    if (not opts.keep_search) and search_query ~= "" then
        search_query = ""
        ui_set_value("settings-search", "")
        apply_search_filter("")
    end

    sync_nav_chrome()
end

local function navigate_to(route, opts)
    if route == nil or route.page == nil then return end
    if current_route.page == route.page and current_route.tab_id == route.tab_id then
        apply_route(route, opts)
        return
    end
    push_nav_stack(nav_back_stack, current_route)
    nav_fwd_stack = {}
    apply_route(route, opts)
end

function on_nav_back()
    if #nav_back_stack == 0 then return end
    local prev = table.remove(nav_back_stack)
    push_nav_stack(nav_fwd_stack, current_route)
    apply_route(prev)
end

function on_nav_forward()
    if #nav_fwd_stack == 0 then return end
    local nxt = table.remove(nav_fwd_stack)
    push_nav_stack(nav_back_stack, current_route)
    apply_route(nxt)
end

function on_show_all()
    if active_page == "page-home" then
        if search_query ~= "" then
            search_query = ""
            ui_set_value("settings-search", "")
            apply_search_filter("")
        end
        sync_nav_chrome()
        return
    end
    navigate_to({ page = "page-home", title = "System Preferences" })
end

function on_back_home()
    on_show_all()
end

local function open_search_match(entry)
    if entry == nil then return end
    navigate_to({
        page = entry.page,
        title = entry.page_title,
        stack_id = entry.stack_id,
        tab_id = entry.tab_id,
        tabs_id = entry.tabs_id,
        tab_idx = entry.tab_idx
    })
end

apply_search_filter = function(raw_query)
    local raw = trim_str(raw_query)
    local q = string.lower(raw)
    search_query = raw
    last_search_matches = {}

    if q == "" then
        ui_clear("search-results-list")
        ui_add_class("home-search-panel", "hidden")
        ui_add_class("search-empty", "hidden")
        ui_remove_class("home-grid", "hidden")
        return
    end

    -- Hide Home grid and show ranked rich-list panel
    ui_add_class("home-grid", "hidden")
    ui_remove_class("home-search-panel", "hidden")

    for i = 1, #search_index do
        local item = search_index[i]
        local tl = string.lower(item.title)
        local cl = string.lower(item.crumb)
        local kl = string.lower(item.keywords)
        local tier = 0

        local tpos = string.find(tl, q, 1, true)
        if tpos == 1 then
            tier = 1
        elseif tpos ~= nil then
            tier = 2
        elseif string.find(cl, q, 1, true) ~= nil then
            tier = 3
        elseif string.find(kl, q, 1, true) ~= nil then
            tier = 4
        end

        if tier > 0 then
            table.insert(last_search_matches, {
                tier = tier,
                sort_key = tl,
                entry = item
            })
        end
    end

    sort_ranked_matches(last_search_matches)
    ui_clear("search-results-list")

    if #last_search_matches == 0 then
        ui_add_class("search-results-list", "hidden")
        ui_set_text("search-empty-title", "No Results for “" .. raw .. "”")
        ui_remove_class("search-empty", "hidden")
        return
    end

    ui_add_class("search-empty", "hidden")
    ui_remove_class("search-results-list", "hidden")

    local max_show = #last_search_matches
    if max_show > 10 then max_show = 10 end

    for i = 1, max_show do
        local item = last_search_matches[i].entry
        local cls = "search-result-row"
        if i == 1 then
            cls = "search-result-row search-result-top"
        end
        local row = ui_add("search-results-list", {
            tag = "box",
            id = "sr-" .. tostring(i),
            class = cls,
            on_click = "on_search_result_click"
        })
        if row ~= nil then
            ui_add(row, { tag = "icon", icon = item.icon, size = 32 })
            local col = ui_add(row, { tag = "box", class = "tight grow-col" })
            if col ~= nil then
                ui_add(col, { tag = "label", class = "sr-title", text = item.title })
                ui_add(col, { tag = "label", class = "sr-crumb", text = item.crumb })
            end
            if i == 1 then
                ui_add(row, { tag = "label", class = "keycap", text = "Enter" })
            end
        end
    end
end

function on_search_input(text)
    if active_page ~= "page-home" then
        navigate_to({ page = "page-home", title = "System Preferences" }, { keep_search = true, keep_focus = true })
    end
    apply_search_filter(text)
end

function on_search_submit(text)
    if text ~= nil and trim_str(text) ~= "" and #last_search_matches == 0 then
        apply_search_filter(text)
    end
    if #last_search_matches > 0 then
        open_search_match(last_search_matches[1].entry)
    end
end

function on_search_result_click(node_id)
    if node_id == nil then return end
    local idx = tonumber(string.sub(node_id, 4))
    if idx ~= nil and last_search_matches[idx] ~= nil then
        open_search_match(last_search_matches[idx].entry)
    end
end

-- ============================================================================
-- Plug 1: Desktop — Live Wallpaper Hero, Solid Colors & Decoded Thumbnail Gallery
-- ============================================================================

local function is_wallpaper_image(name)
    if name == nil then return false end
    local n = string.len(name)
    if n >= 5 then
        local ext5 = string.lower(string.sub(name, n - 4, n))
        if ext5 == ".jpeg" then return true end
    end
    if n >= 4 then
        local ext4 = string.lower(string.sub(name, n - 3, n))
        if ext4 == ".png" or ext4 == ".jpg" or ext4 == ".qoi" or ext4 == ".vex" then
            return true
        end
    end
    return false
end

local function pretty_wp_label(name)
    if name == nil or name == "" then return "Wallpaper" end
    local n = string.len(name)
    local stem = name
    for i = n, 1, -1 do
        if string.sub(name, i, i) == "." then
            if i > 1 then stem = string.sub(name, 1, i - 1) end
            break
        end
    end
    local parts = {}
    local cap = true
    for i = 1, string.len(stem) do
        local ch = string.sub(stem, i, i)
        if ch == "_" or ch == "-" then
            table.insert(parts, " ")
            cap = true
        else
            if cap then
                table.insert(parts, string.upper(ch))
                cap = false
            else
                table.insert(parts, ch)
            end
        end
    end
    return table.concat(parts)
end

local function resolve_wp_img_path(target)
    if target == nil or target == "" or target == "default:auto" then
        if current_theme == 1 then
            return "/System/Wallpapers/default_dark.png"
        end
        return "/System/Wallpapers/default_light.png"
    end
    if target == "default:day" then
        return "/System/Wallpapers/default_light.png"
    end
    if target == "default:night" then
        return "/System/Wallpapers/default_dark.png"
    end
    if target == "default:solid" or string.sub(target, 1, 6) == "solid:" then
        return nil
    end
    return target
end

local function update_wp_solid_swatches_ui()
    for i = 0, 8 do
        local is_active = wp_is_solid and wp_solid_idx == i
        ui_set_class("wp-solid-ring-" .. tostring(i), "wp-solid-ring-active", is_active)
        ui_set_class("wp-solid-chk-" .. tostring(i), "hidden", not is_active)
    end
    ui_set_class("wp-solid-chk-0", "wp-solid-chk-dark", current_accent == 5)
end

local function update_wp_tile_selection_ui()
    for i = 1, #wp_items do
        local is_active = (not wp_is_solid) and (wp_items[i].id == wp_active_id)
        if is_active then
            ui_add_class("wpt-" .. tostring(i), "wp-tile-active")
            ui_remove_class("wp-chk-" .. tostring(i), "hidden")
        else
            ui_remove_class("wpt-" .. tostring(i), "wp-tile-active")
            ui_add_class("wp-chk-" .. tostring(i), "hidden")
        end
    end
end

update_style_previews = function()
    if ui_set_preview == nil then return end
    ui_set_preview("thumb-light-cv", {
        scene = "style",
        theme = "light",
        accent = current_accent,
        dim_wallpaper = false,
        panel_transparent = panel_trans,
        dock_show_ws = dock_show_ws,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
    ui_set_preview("thumb-dark-cv", {
        scene = "style",
        theme = "dark",
        accent = current_accent,
        dim_wallpaper = dim_wallpaper,
        panel_transparent = panel_trans,
        dock_show_ws = dock_show_ws,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
end

update_wp_hero_preview = function()
    if ui_set_preview == nil then return end
    local solid = wp_solids[wp_solid_idx + 1]
    local solid_argb_val = (wp_is_solid and solid ~= nil) and solid.argb or 0
    local fit_str = wp_fit_keys[wp_fill_mode + 1] or "zoom"
    ui_set_preview("wp-hero-cv", {
        scene = "wallpaper",
        theme = (current_theme == 1) and "dark" or "light",
        accent = current_accent,
        wallpaper_kind = wp_is_solid and "solid" or "image",
        solid_argb = solid_argb_val,
        wallpaper_fit = fit_str,
        dim_wallpaper = dim_wallpaper,
        panel_transparent = panel_trans,
        dock_show_ws = dock_show_ws,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
end

update_wp_hero_meta = function()
    ui_set_text("wp-hero-name", wp_active_label)
    if wp_is_solid then
        local solid = wp_solids[wp_solid_idx + 1]
        local hex_tag = (solid ~= nil and solid.hex) or "Accent"
        local meta = "Solid Color · " .. hex_tag
        ui_set_text("wp-hero-meta", meta)
        ui_set_text("wp-status", wp_active_label .. " · " .. meta)
    else
        local fit_name = wp_fit_names[wp_fill_mode + 1] or "Zoom"
        local fit_desc = wp_fit_descs[wp_fill_mode + 1] or "Zoom to fill display"
        local meta = fit_name
        if wp_active_target == "default:auto" then
            meta = meta .. " · Follows Light & Dark style"
        end
        if dim_wallpaper and current_theme == 1 then
            meta = meta .. " · Dimmed in Dark"
        end
        ui_set_text("wp-hero-meta", meta)
        ui_set_text("wp-status", wp_active_label .. " · " .. fit_desc)
    end
    ui_set_disabled("wp-fill", wp_is_solid)
end

load_desktop_preview_media = function()
    if ui_load_media == nil then return end
    if not wp_loaded_slots["thumb-light-cv"] then
        local r1 = ui_load_media("thumb-light-cv", "/System/Wallpapers/default_light.png", 360, 210, "cover")
        if r1 ~= nil and r1.ok then wp_loaded_slots["thumb-light-cv"] = true end
    end
    if not wp_loaded_slots["thumb-dark-cv"] then
        local r2 = ui_load_media("thumb-dark-cv", "/System/Wallpapers/default_dark.png", 360, 210, "cover")
        if r2 ~= nil and r2.ok then wp_loaded_slots["thumb-dark-cv"] = true end
    end
    local dock_wp = (current_theme == 1) and "/System/Wallpapers/default_dark.png" or "/System/Wallpapers/default_light.png"
    local r3 = ui_load_media("dock-preview-cv", dock_wp, 480, 240, "cover")
    if r3 ~= nil and r3.ok then wp_loaded_slots["dock-preview-cv"] = true end
end

load_displays_media = function()
    if ui_load_media ~= nil and not nl_media_loaded then
        local res = ui_load_media("nl-preview-cv", "/System/Wallpapers/default_light.png", 480, 240, "cover")
        if res ~= nil and res.ok then
            nl_media_loaded = true
        end
    end
end

release_displays_media = function()
    if nl_media_loaded and ui_load_media ~= nil then
        ui_load_media("nl-preview-cv", "")
    end
    nl_media_loaded = false
end

load_wp_hero_media = function()
    update_wp_hero_preview()
    if wp_is_solid then
        if ui_load_media ~= nil and wp_loaded_slots["wp-hero-cv"] then
            ui_load_media("wp-hero-cv", "")
            wp_loaded_slots["wp-hero-cv"] = nil
        end
        return
    end
    local img_path = resolve_wp_img_path(wp_active_target)
    if img_path ~= nil and ui_load_media ~= nil then
        local hero_fit = (wp_fill_mode == 1) and "centered" or "cover"
        local res = ui_load_media("wp-hero-cv", img_path, 560, 316, hero_fit)
        if res ~= nil and res.ok then
            wp_loaded_slots["wp-hero-cv"] = true
        end
    end
end

local function stop_wp_thumb_timer()
    if wp_thumb_timer_active then
        wp_thumb_timer_active = false
        if ui_set_interval ~= nil then
            ui_set_interval(0, "")
        end
    end
end

release_wp_media = function()
    stop_wp_thumb_timer()
    if ui_load_media ~= nil then
        for i = 1, #wp_items do
            local slot_id = "wp-thumb-" .. tostring(i)
            if wp_loaded_slots[slot_id] then
                ui_load_media(slot_id, "")
            end
            ui_add_class(slot_id, "hidden")
        end
        local desktop_cv_slots = { "wp-hero-cv", "thumb-light-cv", "thumb-dark-cv", "dock-preview-cv" }
        for i = 1, #desktop_cv_slots do
            local sid = desktop_cv_slots[i]
            if wp_loaded_slots[sid] then
                ui_load_media(sid, "")
            end
        end
    end
    wp_loaded_slots = {}
    wp_media_loaded = false
end

start_wp_media_loading = function()
    if #wp_items == 0 then
        refresh_wallpapers()
    end
    update_wp_hero_preview()
    update_wp_solid_swatches_ui()
    update_wp_tile_selection_ui()
    update_wp_hero_meta()
    load_wp_hero_media()
    wp_media_loaded = true
    stop_wp_thumb_timer()
    if #wp_items > 0 and ui_set_interval ~= nil then
        wp_thumb_queue_idx = 1
        wp_thumb_timer_active = true
        ui_set_interval(20, "on_wp_thumb_tick")
    end
end

function on_wp_thumb_tick()
    if active_page ~= "page-desktop" or desktop_active_tab ~= 1 then
        stop_wp_thumb_timer()
        return
    end
    if wp_thumb_queue_idx < 1 or wp_thumb_queue_idx > #wp_items then
        stop_wp_thumb_timer()
        return
    end
    local i = wp_thumb_queue_idx
    wp_thumb_queue_idx = wp_thumb_queue_idx + 1
    local w = wp_items[i]
    local img_path = resolve_wp_img_path(w.target)
    if img_path ~= nil and ui_load_media ~= nil then
        local slot_id = "wp-thumb-" .. tostring(i)
        local res = ui_load_media(slot_id, img_path, 240, 136, "cover")
        if res ~= nil and res.ok then
            ui_remove_class(slot_id, "hidden")
            wp_loaded_slots[slot_id] = true
        end
    end
    if wp_thumb_queue_idx > #wp_items then
        stop_wp_thumb_timer()
    end
end

local function render_wallpaper_grid()
    stop_wp_thumb_timer()
    ui_clear("wp-grid")
    for i = 1, #wp_items do
        local w = wp_items[i]
        local is_active = (not wp_is_solid) and (w.id == wp_active_id)
        local tile_cls = is_active and "wp-tile wp-tile-active" or "wp-tile"

        local tile = ui_add("wp-grid", {
            tag = "box",
            id = "wpt-" .. tostring(i),
            class = tile_cls,
            on_click = "on_wp_tile_click"
        })
        if tile ~= nil then
            local wrap = ui_add(tile, { tag = "overlay", class = "wp-thumb-wrap" })
            if wrap ~= nil then
                ui_add(wrap, { tag = "box", class = "wp-preview " .. w.preview_cls })
                ui_add(wrap, {
                    tag = "vector",
                    id = "wp-thumb-" .. tostring(i),
                    class = "wp-thumb-vec hidden",
                    height = 84
                })
            end
            local foot = ui_add(tile, { tag = "box", class = "row between wp-tile-footer" })
            if foot ~= nil then
                ui_add(foot, { tag = "label", class = "wp-tile-name", text = w.label })
                local chk_cls = is_active and "wp-tile-chk" or "wp-tile-chk hidden"
                ui_add(foot, {
                    tag = "icon",
                    id = "wp-chk-" .. tostring(i),
                    icon = "object-select-symbolic",
                    size = 12,
                    class = chk_cls
                })
            end
        end
    end
    update_wp_solid_swatches_ui()
    update_wp_hero_preview()
    update_wp_hero_meta()
end

refresh_wallpapers = function()
    wp_items = {
        { id = "auto",  label = "Auto (Follows Style)", preview_cls = "wp-preview-day",   target = "default:auto" },
        { id = "day",   label = "Default Day",          preview_cls = "wp-preview-day",   target = "default:day" },
        { id = "night", label = "Default Night",        preview_cls = "wp-preview-night", target = "default:night" }
    }

    local extra = 0
    local scan_dirs = { "/System/Wallpapers", "/Home/Pictures" }
    for d = 1, #scan_dirs do
        local dir_path = scan_dirs[d]
        local entries = ui_list_dir(dir_path)
        if entries ~= nil then
            for i = 1, #entries do
                local ent = entries[i]
                if ent ~= nil and (not ent.is_dir) and ent.name ~= nil and extra < 15 then
                    local nm = tostring(ent.name)
                    if string.sub(nm, 1, 1) ~= "." and nm ~= "default_light.png" and nm ~= "default_dark.png" and is_wallpaper_image(nm) then
                        extra = extra + 1
                        local full_path = dir_path .. "/" .. nm
                        table.insert(wp_items, {
                            id = "file:" .. full_path,
                            label = pretty_wp_label(nm),
                            preview_cls = "wp-preview-photo",
                            target = full_path
                        })
                    end
                end
            end
        end
    end

    if extra > 0 then
        ui_set_text("wp-source-note", tostring(extra) .. " photos · System & Home")
    else
        ui_set_text("wp-source-note", "Built-in backgrounds · Add photos to Pictures")
    end
    render_wallpaper_grid()
end

local function select_wp_solid(idx)
    local s = wp_solids[idx + 1]
    if s == nil then return end
    local applied = true
    if ui_set_wallpaper ~= nil then
        applied = ui_set_wallpaper(s.spec, wp_fill_mode)
    end
    if applied then
        wp_is_solid = true
        wp_solid_idx = idx
        wp_active_id = s.spec
        wp_active_target = s.spec
        wp_active_label = s.name
        update_wp_solid_swatches_ui()
        update_wp_tile_selection_ui()
        load_wp_hero_media()
        update_wp_hero_meta()
        ui_show_toast("Wallpaper applied: " .. s.name)
    else
        ui_show_toast("Could not apply solid color: " .. s.name)
    end
end

function on_wp_solid_0() select_wp_solid(0) end
function on_wp_solid_1() select_wp_solid(1) end
function on_wp_solid_2() select_wp_solid(2) end
function on_wp_solid_3() select_wp_solid(3) end
function on_wp_solid_4() select_wp_solid(4) end
function on_wp_solid_5() select_wp_solid(5) end
function on_wp_solid_6() select_wp_solid(6) end
function on_wp_solid_7() select_wp_solid(7) end
function on_wp_solid_8() select_wp_solid(8) end

function on_wp_tile_click(node_id)
    if node_id == nil then return end
    local idx = tonumber(string.sub(node_id, 5))
    if idx == nil or wp_items[idx] == nil then return end
    local w = wp_items[idx]
    local applied = true
    if w.target ~= nil and ui_set_wallpaper ~= nil then
        applied = ui_set_wallpaper(w.target, wp_fill_mode)
    end
    if applied then
        wp_is_solid = false
        wp_solid_idx = -1
        wp_active_id = w.id
        wp_active_target = w.target
        wp_active_label = w.label
        update_wp_solid_swatches_ui()
        update_wp_tile_selection_ui()
        load_wp_hero_media()
        update_wp_hero_meta()
        ui_show_toast("Wallpaper applied: " .. w.label)
    else
        ui_show_toast("Could not load wallpaper: " .. w.label)
    end
end

function on_wp_refresh()
    release_wp_media()
    refresh_wallpapers()
    if active_page == "page-desktop" then
        load_desktop_preview_media()
        if desktop_active_tab == 1 then
            start_wp_media_loading()
        end
    end
    ui_show_toast("Rescanned /System/Wallpapers & /Home/Pictures")
end

function on_wp_import()
    ui_show_file_chooser("open", "/System/Wallpapers", "", "on_wp_file_chosen")
end

function on_wp_file_chosen(path)
    if path == nil or path == "" then return end
    local nm = pretty_wp_label(base_name(path))
    local new_id = "file:" .. path
    local found_idx = nil
    for i = 1, #wp_items do
        if wp_items[i].id == new_id then
            wp_items[i].target = path
            found_idx = i
            break
        end
    end
    local applied = true
    if ui_set_wallpaper ~= nil then
        applied = ui_set_wallpaper(path, wp_fill_mode)
    end
    if applied then
        wp_is_solid = false
        wp_solid_idx = -1
        wp_active_id = new_id
        wp_active_target = path
        wp_active_label = nm
        if found_idx == nil then
            table.insert(wp_items, {
                id = new_id,
                label = nm,
                preview_cls = "wp-preview-photo",
                target = path
            })
            render_wallpaper_grid()
            if active_page == "page-desktop" and desktop_active_tab == 1 then
                start_wp_media_loading()
            end
        else
            update_wp_solid_swatches_ui()
            update_wp_tile_selection_ui()
            load_wp_hero_media()
            update_wp_hero_meta()
        end
        ui_show_toast("Wallpaper applied: " .. nm)
    else
        ui_show_toast("Could not load wallpaper: " .. nm)
    end
end

function on_wp_fill_change(idx)
    if idx == nil or idx < 0 or idx > 2 then idx = 0 end
    wp_fill_mode = idx
    if ui_set_media_fit ~= nil then
        ui_set_media_fit("wp-hero-cv", (idx == 1) and "centered" or "cover")
    end
    update_wp_hero_preview()
    if not is_syncing and ui_set_wallpaper ~= nil then
        ui_set_wallpaper(wp_fit_targets[idx + 1] or "fit:zoom", idx)
    end
    update_wp_hero_meta()
end

local function parse_toml_val(content, key)
    if content == nil or key == nil then return nil end
    local n = string.len(content)
    local pos = 1
    while pos <= n do
        local nl = string.find(content, "\n", pos, true)
        local line_end = nl and (nl - 1) or n
        local line = trim_str(string.sub(content, pos, line_end))
        if string.len(line) > 0 and string.sub(line, 1, 1) ~= "#" then
            local eq = string.find(line, "=", 1, true)
            if eq ~= nil then
                local k = trim_str(string.sub(line, 1, eq - 1))
                if k == key then
                    local v = trim_str(string.sub(line, eq + 1))
                    local vl = string.len(v)
                    if vl >= 2 and string.sub(v, 1, 1) == "\"" and string.sub(v, vl, vl) == "\"" then
                        v = string.sub(v, 2, vl - 1)
                    end
                    return v
                end
            end
        end
        if nl == nil then break end
        pos = nl + 1
    end
    return nil
end

sync_wallpaper_from_toml = function(sync_wc)
    if ui_read_file == nil then return end
    local content = ui_read_file("/Settings/desktop.toml")
    if content == nil or content == "" then return end

    if sync_wc then
        local side_v = parse_toml_val(content, "window_buttons_side")
        local parsed_side = win_ctrl_side
        if side_v ~= nil then
            local ls = string.lower(side_v)
            if ls == "right" or ls == "1" then
                parsed_side = 1
            elseif ls == "left" or ls == "0" then
                parsed_side = 0
            end
        end

        local order_v = parse_toml_val(content, "window_buttons_order")
        local parsed_order = win_ctrl_order
        if order_v ~= nil then
            local lo = string.lower(order_v)
            if lo == "close,minimize,maximize" or lo == "0" then
                parsed_order = 0
            elseif lo == "minimize,maximize,close" or lo == "1" then
                parsed_order = 1
            elseif lo == "close,maximize,minimize" or lo == "2" then
                parsed_order = 2
            elseif lo == "maximize,minimize,close" or lo == "3" then
                parsed_order = 3
            elseif lo == "minimize,close,maximize" or lo == "4" then
                parsed_order = 4
            elseif lo == "maximize,close,minimize" or lo == "5" then
                parsed_order = 5
            end
        end
        if side_v ~= nil or order_v ~= nil then
            apply_win_ctrl_ui(parsed_side, parsed_order)
        end
    end

    local fit_v = parse_toml_val(content, "wallpaper_fit")
    if fit_v ~= nil then
        local lf = string.lower(fit_v)
        if lf == "centered" or lf == "1" then
            wp_fill_mode = 1
        elseif lf == "spanned" or lf == "2" then
            wp_fill_mode = 2
        else
            wp_fill_mode = 0
        end
        ui_set_value("wp-fill", wp_fill_mode)
    end

    local dim_v = parse_toml_val(content, "dim_wallpaper")
    if dim_v ~= nil then
        local ld = string.lower(dim_v)
        dim_wallpaper = (ld == "true" or ld == "1")
        ui_set_checked("sw-dim-wallpaper", dim_wallpaper)
        if dim_wallpaper then
            ui_set_text("dim-wp-desc", "Dark style wallpaper dimming enabled")
        else
            ui_set_text("dim-wp-desc", "Subtly darken wallpaper backdrop while Dark style is active")
        end
    end

    local wp_v = parse_toml_val(content, "wallpaper")
    if wp_v ~= nil and wp_v ~= "" then
        local matched_solid = false
        local uw = string.upper(wp_v)
        for i = 1, #wp_solids do
            if wp_v == wp_solids[i].spec or uw == string.upper(wp_solids[i].spec) then
                wp_is_solid = true
                wp_solid_idx = i - 1
                wp_active_id = wp_solids[i].spec
                wp_active_target = wp_solids[i].spec
                wp_active_label = wp_solids[i].name
                matched_solid = true
                break
            end
        end
        if not matched_solid then
            wp_is_solid = false
            wp_solid_idx = -1
            if wp_v == "default:auto" then
                wp_active_id = "auto"
                wp_active_target = "default:auto"
                wp_active_label = "Auto (Follows Style)"
            elseif wp_v == "default:day" then
                wp_active_id = "day"
                wp_active_target = "default:day"
                wp_active_label = "Default Day"
            elseif wp_v == "default:night" then
                wp_active_id = "night"
                wp_active_target = "default:night"
                wp_active_label = "Default Night"
            else
                wp_active_id = "file:" .. wp_v
                wp_active_target = wp_v
                wp_active_label = pretty_wp_label(base_name(wp_v))
            end
        end
    end

    update_wp_solid_swatches_ui()
    update_wp_tile_selection_ui()
    update_style_previews()
    update_wp_hero_preview()
    update_wp_hero_meta()
end

-- ============================================================================
-- Plug 1: Desktop — System Font Picker (/System/Fonts, /Settings/Fonts, /Home/Fonts)
-- ============================================================================

local function font_format_badge(name)
    if name == nil then return nil end
    local n = string.len(name)
    if n >= 5 then
        local ext5 = string.lower(string.sub(name, n - 4, n))
        if ext5 == ".glyf" then return "GLYF" end
        if ext5 == ".woff" then return "WOFF" end
    end
    if n >= 4 then
        local ext4 = string.lower(string.sub(name, n - 3, n))
        if ext4 == ".ttf" then return "TTF" end
        if ext4 == ".otf" then return "OTF" end
    end
    return nil
end

local function refresh_active_font_info()
    if ui_font_info == nil then
        ui_set_text("font-spec-family", "Inter")
        return nil
    end
    local info = ui_font_info()
    if info ~= nil and info.family ~= nil and info.family ~= "" then
        local fam = tostring(info.family)
        local meta = "Active: " .. fam
        if show_tech then
            if info.style ~= nil and info.style ~= "" then
                meta = meta .. " " .. tostring(info.style)
            end
            local faces = info.faces or 1
            local face_word = " faces"
            if faces == 1 then face_word = " face" end
            meta = meta .. " · " .. tostring(faces) .. face_word
            if info.upem ~= nil and info.upem > 0 then
                meta = meta .. " · " .. tostring(info.upem) .. " upem"
            end
        end
        ui_set_text("font-active-info", meta)
        ui_set_text("font-spec-family", fam)
        return info
    end
    ui_set_text("font-active-info", "Active: Inter")
    ui_set_text("font-spec-family", "Inter")
    return nil
end

local function render_fonts_list()
    ui_clear("font-list")
    for i = 1, #font_items do
        local item = font_items[i]
        local is_active = (font_active_path ~= "" and item.path == font_active_path)
        local row_cls = "font-row"
        if is_active then row_cls = "font-row font-row-active" end

        local row = ui_add("font-list", {
            tag = "box",
            id = "fnt-" .. tostring(i),
            class = row_cls,
            on_click = "on_font_item_click"
        })
        if row ~= nil then
            local left = ui_add(row, { tag = "box", class = "app-row-left" })
            if left ~= nil then
                ui_add(left, { tag = "icon", icon = "font-x-generic", size = 24 })
                local info = ui_add(left, { tag = "box", class = "tight grow-col" })
                if info ~= nil then
                    ui_add(info, { tag = "label", class = "title-4-strong", text = item.name })
                    ui_add(info, { tag = "label", class = "caption", text = item.path })
                end
            end
            local badge_text = item.badge
            local badge_cls = "preview-pill"
            if is_active then
                badge_text = "Active"
                badge_cls = "perm-badge-elevated"
            end
            ui_add(row, { tag = "label", class = badge_cls, text = badge_text })
        end
    end
end

refresh_fonts = function()
    refresh_active_font_info()
    font_items = {}
    local seen = {}
    local scan_dirs = { "/System/Fonts", "/Settings/Fonts", "/Home/Fonts" }
    for d = 1, #scan_dirs do
        local dir_path = scan_dirs[d]
        local entries = ui_list_dir(dir_path)
        if entries ~= nil then
            for i = 1, #entries do
                local ent = entries[i]
                if ent ~= nil and (not ent.is_dir) and ent.name ~= nil and #font_items < 16 then
                    local nm = tostring(ent.name)
                    if string.sub(nm, 1, 1) ~= "." then
                        local badge = font_format_badge(nm)
                        if badge ~= nil then
                            local full_path = dir_path .. "/" .. nm
                            if not seen[full_path] then
                                seen[full_path] = true
                                table.insert(font_items, {
                                    name = nm,
                                    path = full_path,
                                    badge = badge
                                })
                            end
                        end
                    end
                end
            end
        end
    end

    ui_set_text("font-source-note", "Choose a system font, or add font files to your Fonts folder.")
    render_fonts_list()
end

local function apply_font_path(path, label)
    if ui_set_font == nil then
        ui_show_toast("Font hot-swap unavailable")
        return
    end
    local ok = ui_set_font(path)
    if ok then
        font_active_path = path
        render_fonts_list()
        if path == "" then
            ui_show_toast("Applying default system font (Inter)…")
        else
            ui_show_toast("Applying system font: " .. label .. "…")
        end
    else
        ui_show_toast("Could not apply system font: " .. label)
    end
end

function on_font_item_click(node_id)
    if node_id == nil then return end
    local idx = tonumber(string.sub(node_id, 5))
    if idx == nil or font_items[idx] == nil then return end
    local item = font_items[idx]
    apply_font_path(item.path, item.name)
end

function on_font_reset_default()
    apply_font_path("", "Default (Inter)")
end

function on_font_refresh()
    refresh_fonts()
    ui_show_toast("Rescanned /System/Fonts, /Settings/Fonts & /Home/Fonts")
end

function on_font_path_input(text)
    font_custom_path = text or ""
end

local function apply_custom_font_path()
    local p = trim_str(font_custom_path)
    if p == "" then
        ui_show_toast("Enter a path to a .ttf, .otf, .woff, or .glyf font file")
        return
    end
    apply_font_path(p, base_name(p))
end

function on_font_path_submit(text)
    if text ~= nil then
        font_custom_path = text
    end
    apply_custom_font_path()
end

function on_font_apply_click()
    apply_custom_font_path()
end

function on_font_changed()
    local info = refresh_active_font_info()
    render_fonts_list()
    if info ~= nil and info.family ~= nil and info.family ~= "" then
        ui_show_toast("System font updated: " .. tostring(info.family))
    else
        ui_show_toast("System font updated")
    end
end

-- ============================================================================
-- Plug 5: Notifications — Per-App Bubbles / Sounds / Notification Center
-- ============================================================================

local function notif_summary_text(app)
    local parts = {}
    if app.bubbles then table.insert(parts, "Bubbles") end
    if app.sounds then table.insert(parts, "Sounds") end
    if app.center then table.insert(parts, "Notification Center") end
    if #parts == 0 then
        return "Disabled"
    end
    return table.concat(parts, ", ")
end

local function render_notif_apps()
    ui_clear("notif-apps-list")
    for i = 1, #notif_apps do
        local app = notif_apps[i]
        local cls = "app-row"
        if i == selected_notif_idx then
            cls = "app-row app-row-selected"
        end
        local row = ui_add("notif-apps-list", {
            tag = "box",
            id = "na-" .. tostring(i),
            class = cls,
            on_click = "on_select_notif_app"
        })
        if row ~= nil then
            local left = ui_add(row, { tag = "box", class = "app-row-left" })
            if left ~= nil then
                ui_add(left, { tag = "icon", icon = app.icon, size = 24 })
                local info = ui_add(left, { tag = "box", class = "tight grow-col" })
                if info ~= nil then
                    ui_add(info, { tag = "label", class = "title-4-strong", text = app.title })
                    ui_add(info, { tag = "label", class = "caption", text = notif_summary_text(app) })
                end
            end
        end
    end

    local sel = notif_apps[selected_notif_idx]
    if sel ~= nil then
        ui_set_text("notif-selected-badge", sel.title)
        ui_set_checked("sw-notif-bubbles", sel.bubbles)
        ui_set_checked("sw-notif-sounds", sel.sounds)
        ui_set_checked("sw-notif-center", sel.center)
        ui_set_class("notif-prev-bubbles", "notif-preview-off", not sel.bubbles)
        ui_set_class("notif-prev-sounds", "notif-preview-off", not sel.sounds)
        ui_set_class("notif-prev-center", "notif-preview-off", not sel.center)
    end
end

refresh_notif_apps = function()
    if #notif_apps > 0 then
        render_notif_apps()
        return
    end
    local seed = { "Settings.app", "Files.app", "Terminal.app", "Code.app", "Monitor.app" }
    local entries = ui_list_dir("/Applications")
    if entries ~= nil and #entries > 0 then
        seed = {}
        for i = 1, #entries do
            local ent = entries[i]
            if is_app_bundle_entry(ent) and #seed < 5 then
                table.insert(seed, tostring(ent.name))
            end
        end
    end
    for i = 1, #seed do
        local bn = seed[i]
        local meta = known_apps[bn]
        local title = app_display_name(bn)
        local ic = "application-x-executable"
        if meta ~= nil then
            ic = meta.icon
        end
        table.insert(notif_apps, {
            bundle = bn,
            title = title,
            icon = ic,
            bubbles = true,
            sounds = (bn == "Settings.app" or bn == "Terminal.app"),
            center = true
        })
    end
    selected_notif_idx = 1
    render_notif_apps()
end

function on_select_notif_app(node_id)
    if node_id == nil then return end
    local idx = tonumber(string.sub(node_id, 4))
    if idx ~= nil and notif_apps[idx] ~= nil then
        selected_notif_idx = idx
        render_notif_apps()
    end
end

function on_notif_bubbles_toggle(checked)
    local sel = notif_apps[selected_notif_idx]
    if sel ~= nil then
        sel.bubbles = checked
        render_notif_apps()
    end
end

function on_notif_sounds_toggle(checked)
    local sel = notif_apps[selected_notif_idx]
    if sel ~= nil then
        sel.sounds = checked
        render_notif_apps()
    end
end

function on_notif_center_toggle(checked)
    local sel = notif_apps[selected_notif_idx]
    if sel ~= nil then
        sel.center = checked
        render_notif_apps()
    end
end

-- ============================================================================
-- Plug 7: Applications — Live /Applications Scanner & Permissions Inspector
-- ============================================================================

local function update_app_inspector(app_item)
    if app_item == nil then return end
    selected_app_name = app_item.name
    local meta = known_apps[app_item.name]
    local icon_name = "application-x-executable"
    local runtime_lbl = "Kahlua"
    local raw_caps = "None (Slots 3–6 only)"
    local plain_perms = "No extra permissions"
    local desc_lbl = "Standard application with no extra system permissions."
    local elevated = false

    if meta ~= nil then
        icon_name = meta.icon
        runtime_lbl = meta.runtime
        raw_caps = meta.raw_caps
        plain_perms = format_plain_perms(meta.perm_keys)
        desc_lbl = meta.desc
        elevated = meta.elevated
    end

    local summary_lbl = "Installed Application"
    local rt_full = runtime_lbl
    if app_item.live_scan and app_item.size ~= nil and app_item.size > 0 then
        summary_lbl = format_bytes(app_item.size)
        rt_full = runtime_lbl .. " · " .. format_bytes(app_item.size)
    end

    ui_set_icon("insp-icon", icon_name)
    ui_set_text("insp-name", app_display_name(app_item.name))
    ui_set_text("insp-summary", summary_lbl)
    ui_set_text("insp-extra-badge", plain_perms)
    ui_set_text("insp-extra-desc", desc_lbl)

    ui_set_text("insp-path", "/Applications/" .. app_item.name)
    ui_set_text("insp-runtime", rt_full)
    ui_set_text("insp-base-slots", "Slots 3–6 (Window, Fonts RO, Icons RO, Bundle RO)")
    ui_set_text("insp-raw-caps", raw_caps)
    ui_set_class("app-insp-tech", "hidden", not show_tech)

    if elevated then
        ui_set_text("insp-status-pill", "Permissions")
        ui_remove_class("insp-status-pill", "perm-badge-sandbox")
        ui_add_class("insp-status-pill", "perm-badge-elevated")
        ui_remove_class("insp-extra-badge", "perm-badge-sandbox")
        ui_add_class("insp-extra-badge", "perm-badge-elevated")
    else
        ui_set_text("insp-status-pill", "Standard")
        ui_remove_class("insp-status-pill", "perm-badge-elevated")
        ui_add_class("insp-status-pill", "perm-badge-sandbox")
        ui_remove_class("insp-extra-badge", "perm-badge-elevated")
        ui_add_class("insp-extra-badge", "perm-badge-sandbox")
    end
end

local function render_apps_list()
    ui_clear("apps-list")
    local sel_item = nil

    if show_tech then
        ui_set_text("apps-source-note", "Select an app below to inspect its bundle, runtime, and capabilities")
    else
        ui_set_text("apps-source-note", "Select an app below to view its permissions")
    end

    for i = 1, #scanned_apps do
        local item = scanned_apps[i]
        local meta = known_apps[item.name]
        local icon_name = "application-x-executable"
        local runtime_short = "Kahlua"
        local raw_caps = "Sandboxed"
        local perm_count = 0
        local short_desc = "Installed application"
        local elevated = false

        if meta ~= nil then
            icon_name = meta.icon
            runtime_short = meta.runtime
            raw_caps = meta.raw_caps
            if meta.perm_keys ~= nil then
                perm_count = #meta.perm_keys
            end
            short_desc = meta.desc
            elevated = meta.elevated
        end

        local sub
        local pill_text
        if show_tech then
            sub = runtime_short
            if item.live_scan and item.size ~= nil and item.size > 0 then
                sub = runtime_short .. " · " .. format_bytes(item.size)
            end
            pill_text = raw_caps
        else
            if item.live_scan and item.size ~= nil and item.size > 0 then
                sub = format_bytes(item.size)
            else
                sub = short_desc
            end
            if perm_count == 0 then
                pill_text = "Standard"
            elseif perm_count == 1 then
                pill_text = "1 permission"
            else
                pill_text = tostring(perm_count) .. " permissions"
            end
        end

        local is_sel = (item.name == selected_app_name)
        if is_sel then sel_item = item end
        local row_cls = "app-row"
        if is_sel then row_cls = "app-row app-row-selected" end

        local row = ui_add("apps-list", {
            tag = "box",
            id = "ap-" .. tostring(i),
            class = row_cls,
            on_click = "on_select_app_row"
        })
        if row ~= nil then
            local left = ui_add(row, { tag = "box", class = "app-row-left" })
            if left ~= nil then
                ui_add(left, { tag = "icon", icon = icon_name, size = 24 })
                local info = ui_add(left, { tag = "box", class = "tight grow-col" })
                if info ~= nil then
                    ui_add(info, { tag = "label", class = "title-4-strong", text = app_display_name(item.name) })
                    ui_add(info, { tag = "label", class = "caption", text = sub })
                end
            end
            local badge_cls = "perm-badge-sandbox"
            if elevated then badge_cls = "perm-badge-elevated" end
            ui_add(row, { tag = "label", class = badge_cls, text = pill_text })
        end
    end

    if sel_item == nil and #scanned_apps > 0 then
        sel_item = scanned_apps[1]
    end
    if sel_item ~= nil then
        update_app_inspector(sel_item)
    end
end

refresh_apps_list = function()
    scanned_apps = {}
    local entries = ui_list_dir("/Applications")
    if entries ~= nil then
        for i = 1, #entries do
            local ent = entries[i]
            if is_app_bundle_entry(ent) then
                table.insert(scanned_apps, {
                    name = tostring(ent.name),
                    size = ent.size or 0,
                    live_scan = true
                })
            end
        end
    end

    if #scanned_apps > 0 then
        ui_set_text("apps-count-badge", tostring(#scanned_apps) .. " apps")
    else
        for i = 1, #default_app_order do
            table.insert(scanned_apps, {
                name = default_app_order[i],
                size = 0,
                live_scan = false
            })
        end
        ui_set_text("apps-count-badge", tostring(#scanned_apps) .. " apps")
    end
    render_apps_list()
end

function on_select_app_row(node_id)
    if node_id == nil then return end
    local idx = tonumber(string.sub(node_id, 4))
    if idx ~= nil and scanned_apps[idx] ~= nil then
        selected_app_name = scanned_apps[idx].name
        render_apps_list()
    end
end

function on_refresh_apps()
    refresh_apps_list()
    ui_show_toast("Refreshed installed .app bundles")
end

-- ============================================================================
-- Plug 9: System — Live Hardware & Storage Telemetry + Technical Details Toggle
-- ============================================================================

local function update_sys_graphics()
    if disp_w > 0 and disp_h > 0 then
        local dname = disp_name
        if dname == nil or dname == "" then
            dname = "Primary Display"
        end
        ui_set_text("sys-graphics", dname .. " · " .. tostring(disp_w) .. " × " .. tostring(disp_h))
    else
        ui_set_text("sys-graphics", "Standard Graphics")
    end
end

refresh_sys_info = function()
    local info = ui_sys_info()
    if info ~= nil then
        ui_set_text("sys-version", "Ruby OS " .. tostring(info.version))
        ui_set_text("sys-arch", tostring(info.arch))
        ui_set_text("sys-kernel", "Ruby " .. tostring(info.version) .. " (" .. tostring(info.arch) .. ")")
        local core_word = " CPU cores"
        if info.cores == 1 then core_word = " CPU core" end
        ui_set_text("sys-cores", tostring(info.cores) .. core_word)
        ui_set_text("sys-ram", tostring(info.ram_mib) .. " MiB RAM")
        ui_set_text("sys-summary", tostring(info.summary))
    end
    update_sys_graphics()
    ui_set_class("hw-tech-box", "hidden", not show_tech)

    local vol = fs_volume_info()
    if vol ~= nil and ((vol.files or 0) > 0 or (vol.dirs or 0) > 0 or (vol.used_bytes or 0) > 0) then
        local used_b = vol.used_bytes or 0
        local total_b = vol.total_bytes or GFS_TOTAL_BYTES
        if total_b <= 0 then total_b = GFS_TOTAL_BYTES end
        local f_cnt = vol.files or 0
        local d_cnt = vol.dirs or 0
        local blk_b = vol.block_bytes or 4096
        local blk_kib = math.floor(blk_b / 1024)
        if blk_kib < 1 then blk_kib = 4 end
        ui_set_text("sys-fs", "GeodeFS · " .. tostring(blk_kib) .. " KiB blocks")
        if show_tech then
            ui_set_text(
                "sys-storage-text",
                format_bytes(used_b) .. " used of " .. format_bytes(total_b) .. " (" .. tostring(f_cnt) .. " files, " .. tostring(d_cnt) .. " dirs)"
            )
        else
            ui_set_text(
                "sys-storage-text",
                format_bytes(used_b) .. " used of " .. format_bytes(total_b)
            )
        end
        local frac = used_b / total_b
        if frac < 0.04 then frac = 0.04 end
        if frac > 1.0 then frac = 1.0 end
        ui_set_value("sys-storage-bar", frac)
    else
        ui_set_text("sys-fs", "GeodeFS · 4 KiB blocks")
        ui_set_text("sys-storage-text", "2.9 MiB used of 16.0 MiB")
        ui_set_value("sys-storage-bar", 0.18)
    end
end

local function apply_tech_details_ui()
    ui_set_checked("sw-apps-tech", show_tech)
    ui_set_checked("sw-hw-tech", show_tech)
    ui_set_class("app-insp-tech", "hidden", not show_tech)
    ui_set_class("hw-tech-box", "hidden", not show_tech)
end

function on_toggle_tech(checked)
    if is_syncing then return end
    show_tech = (checked == true or checked == 1 or checked == "true")
    is_syncing = true
    apply_tech_details_ui()
    is_syncing = false
    render_apps_list()
    refresh_sys_info()
    refresh_active_font_info()
end

-- ============================================================================
-- Plug Open Handlers
-- ============================================================================

function on_open_desktop()       navigate_to({ page = "page-desktop",       title = "Desktop" }) end
function on_open_notifications() navigate_to({ page = "page-notifications", title = "Notifications" }) end
function on_open_applications()  navigate_to({ page = "page-applications",  title = "Applications" }) end
function on_open_displays()      navigate_to({ page = "page-displays",      title = "Displays" }) end
function on_open_keyboard()      navigate_to({ page = "page-keyboard",      title = "Keyboard" }) end
function on_open_mouse()         navigate_to({ page = "page-mouse",         title = "Mouse & Touchpad" }) end
function on_open_sound()         navigate_to({ page = "pane-sound",         title = "Sound" }) end
function on_open_power()         navigate_to({ page = "pane-power",         title = "Power" }) end
function on_open_network()       navigate_to({ page = "page-network",       title = "Network" }) end
function on_open_datetime()      navigate_to({ page = "page-datetime",      title = "Date & Time" }) end
function on_open_system()        navigate_to({ page = "page-system",        title = "System" }) end

-- ============================================================================
-- Plug 12: Users & Accounts
-- ============================================================================

local user_cur_pw = ""
local user_new_pw = ""
local user_cfm_pw = ""
local user_has_pw = false
local new_user_name = ""
local new_user_disp = ""
local new_user_pw = ""
local new_user_is_admin = false

refresh_users_pane = function()
    local info = users:info()
    if info == nil then
        ui_set_text("user-display-name", "Ruby User")
        ui_set_text("user-handle", "@default")
        ui_set_text("user-role-pill", "Standard")
        ui_set_text("user-pw-status", "Passwordless")
        user_has_pw = false
        ui_add_class("user-cur-pw-row", "hidden")
        ui_add_class("user-admin-card", "hidden")
        return
    end

    local dname = (info.display_name and #info.display_name > 0) and info.display_name or info.name
    local is_admin = (info.role == "admin")
    user_has_pw = (info.has_password == true)

    ui_set_text("user-display-name", dname)
    ui_set_text("user-handle", "@" .. (info.name or "default"))
    ui_set_text("user-role-pill", is_admin and "Administrator" or "Standard")
    ui_set_text("user-pw-status", user_has_pw and "Password Protected" or "Passwordless")

    if user_has_pw then
        ui_remove_class("user-cur-pw-row", "hidden")
    else
        ui_add_class("user-cur-pw-row", "hidden")
    end

    if is_admin then
        ui_remove_class("user-admin-card", "hidden")
        ui_clear("user-accounts-list")
        local list = users:list()
        if list ~= nil then
            for i = 1, #list do
                local u = list[i]
                local row = ui_add("user-accounts-list", { tag = "box", class = "user-acct-row" })
                if row ~= nil then
                    local left = ui_add(row, { tag = "box", class = "tight grow-col" })
                    if left ~= nil then
                        local dn = (u.display_name and #u.display_name > 0) and u.display_name or u.name
                        ui_add(left, { tag = "label", class = "title-4-strong", text = dn .. " (@" .. (u.name or "") .. ")" })
                        local pw_txt = u.has_password and "Password Protected" or "Passwordless"
                        ui_add(left, { tag = "label", class = "caption", text = pw_txt })
                    end
                    local r_txt = (u.role == "admin") and "Administrator" or "Standard"
                    ui_add(row, { tag = "label", class = "user-pill", text = r_txt })
                end
            end
        end
    else
        ui_add_class("user-admin-card", "hidden")
    end
end

function on_open_users()
    navigate_to({ page = "pane-users", title = "Users & Accounts" })
end

function on_lock_screen()
    app:lock()
end

function on_user_cur_pw_input(val) user_cur_pw = val or "" end
function on_user_new_pw_input(val) user_new_pw = val or "" end
function on_user_cfm_pw_input(val) user_cfm_pw = val or "" end

function on_user_update_pw()
    if user_new_pw ~= user_cfm_pw then
        ui_set_text("user-pw-feedback", "New passwords do not match.")
        app:toast("New passwords do not match")
        return
    end
    local old_v = user_has_pw and user_cur_pw or ""
    local new_v = user_new_pw
    local ok, err = users:set_password(old_v, new_v)
    user_cur_pw = ""
    user_new_pw = ""
    user_cfm_pw = ""
    ui_set_text("tf-user-cur-pw", "")
    ui_set_text("tf-user-new-pw", "")
    ui_set_text("tf-user-cfm-pw", "")
    if ok then
        local msg = (#new_v > 0) and "Password updated." or "Password cleared (passwordless)."
        ui_set_text("user-pw-feedback", msg)
        app:toast(msg)
        refresh_users_pane()
    else
        local msg = "Password update failed (" .. tostring(err or "denied") .. ")."
        ui_set_text("user-pw-feedback", msg)
        app:toast(msg)
    end
end

function on_new_user_name_input(val) new_user_name = val or "" end
function on_new_user_disp_input(val) new_user_disp = val or "" end
function on_new_user_pw_input(val)   new_user_pw = val or "" end
function on_new_user_admin_toggle(checked)
    new_user_is_admin = (checked == true or checked == 1 or checked == "true")
end

function on_user_create()
    if #new_user_name == 0 or #new_user_disp == 0 then
        ui_set_text("user-create-feedback", "Enter both username and display name.")
        app:toast("Username and display name are required")
        return
    end
    local role = new_user_is_admin and "admin" or "standard"
    local ok, err = users:create(new_user_name, new_user_disp, role, new_user_pw)
    local created_name = new_user_name
    new_user_name = ""
    new_user_disp = ""
    new_user_pw = ""
    new_user_is_admin = false
    ui_set_text("tf-new-user-name", "")
    ui_set_text("tf-new-user-disp", "")
    ui_set_text("tf-new-user-pw", "")
    ui_set_checked("sw-new-user-admin", false)
    if ok then
        local msg = "Created account @" .. created_name .. "."
        ui_set_text("user-create-feedback", msg)
        app:toast(msg)
        refresh_users_pane()
    else
        local msg = "Could not create account (" .. tostring(err or "denied") .. ")."
        ui_set_text("user-create-feedback", msg)
        app:toast(msg)
    end
end

-- ============================================================================
-- Real-Time Bi-Directional Sync (All 8 Live Desktop Settings, Zero Echo Loops)
-- ============================================================================

local function scale_q16_to_idx(q16)
    if q16 == nil or q16 <= 0 then return 0 end
    if q16 < 73728 then return 0
    elseif q16 < 90112 then return 1
    elseif q16 < 114688 then return 2
    end
    return 3
end

local function apply_theme_ui(t)
    if t ~= 1 then t = 0 end
    current_theme = t
    if t == 1 then
        ui_remove_class("card-light", "style-card-active")
        ui_add_class("card-dark", "style-card-active")
    else
        ui_remove_class("card-dark", "style-card-active")
        ui_add_class("card-light", "style-card-active")
    end
    update_wp_hero_preview()
    update_wp_hero_meta()
    update_dock_preview()
    update_hc_preview()
    update_display_card()
    if active_page == "page-desktop" and ui_load_media ~= nil then
        local dock_wp = (current_theme == 1) and "/System/Wallpapers/default_dark.png" or "/System/Wallpapers/default_light.png"
        local r3 = ui_load_media("dock-preview-cv", dock_wp, 480, 240, "cover")
        if r3 ~= nil and r3.ok then wp_loaded_slots["dock-preview-cv"] = true end
    end
    if wp_media_loaded and wp_active_target == "default:auto" and not wp_is_solid then
        load_wp_hero_media()
        if ui_load_media ~= nil and #wp_items >= 1 and wp_items[1].id == "auto" then
            local img_path = resolve_wp_img_path("default:auto")
            local res = ui_load_media("wp-thumb-1", img_path, 240, 136, "cover")
            if res ~= nil and res.ok then
                ui_remove_class("wp-thumb-1", "hidden")
                wp_loaded_slots["wp-thumb-1"] = true
            end
        end
    end
end

local function apply_accent_ui(idx)
    if idx == nil or idx < 0 or idx > 7 then idx = 0 end
    for i = 0, 7 do
        if i == idx then
            ui_add_class("accent-" .. tostring(i), "swatch-active")
            ui_remove_class("accent-dot-" .. tostring(i), "hidden")
        else
            ui_remove_class("accent-" .. tostring(i), "swatch-active")
            ui_add_class("accent-dot-" .. tostring(i), "hidden")
        end
    end
    current_accent = idx
    ui_set_text("accent-readout", accent_names[idx + 1] or "Blue")
    update_wp_solid_swatches_ui()
    update_style_previews()
    update_wp_hero_preview()
    update_dock_preview()
    update_hc_preview()
    update_display_card()
    update_night_light_preview()
end

update_display_card = function()
    local title = disp_name
    if title == nil or title == "" then
        title = "Primary Display"
    end
    ui_set_text("disp-monitor-title", title .. " · Display 1")

    local pct = scale_pcts[current_scale_idx + 1] or "100%"
    local parts = {}
    if disp_w > 0 and disp_h > 0 then
        local res_s = tostring(disp_w) .. " × " .. tostring(disp_h)
        if disp_hz > 0 then
            res_s = res_s .. " @ " .. tostring(disp_hz) .. " Hz"
        end
        table.insert(parts, res_s)
    end
    if disp_ppi > 0 then
        table.insert(parts, tostring(disp_ppi) .. " PPI")
    end
    table.insert(parts, pct)
    ui_set_text("disp-monitor-scale", table.concat(parts, " · "))

    if ui_set_preview ~= nil then
        ui_set_preview("disp-preview-cv", {
            scene = "scale",
            show_bezel = true,
            theme = (current_theme == 1) and "dark" or "light",
            accent = current_accent,
            display_scale = scale_pct_nums[current_scale_idx + 1] or 100,
            win_btn_side = win_ctrl_side,
            win_btn_order = win_ctrl_order
        })
    end
end

local function apply_display_info(info)
    if info == nil then return end
    if info.display_name ~= nil and info.display_name ~= "" then
        disp_name = tostring(info.display_name)
    else
        disp_name = "Primary Display"
    end
    disp_w = info.display_w or 0
    disp_h = info.display_h or 0
    disp_hz = info.display_hz or 0
    disp_mm_w = info.display_mm_w or 0
    disp_mm_h = info.display_mm_h or 0
    disp_ppi = info.display_ppi or 0
    disp_has_edid = (info.display_has_edid == true)
    update_display_card()
    update_sys_graphics()
end

local function apply_scale_ui(idx)
    if idx == nil or idx < 0 or idx > 3 then idx = 0 end
    current_scale_idx = idx
    local lbl = scale_labels[idx + 1] or "100% (1.0x)"
    ui_set_value("scale-mode", idx)
    ui_set_text("scale-readout", lbl)
    update_display_card()
end

local function warmth_kelvin(val)
    local clamped = val
    if clamped < 20 then clamped = 20 end
    if clamped > 100 then clamped = 100 end
    return 5500 - math.floor((clamped - 20) * 50)
end

local function warmth_label(val)
    local kelvin = warmth_kelvin(val)
    return tostring(val) .. "% (" .. tostring(kelvin) .. " K)"
end

local function update_warmth_bar(val)
    local frac = (val - 20) / 80
    if frac < 0.05 then frac = 0.05 end
    if frac > 1.0 then frac = 1.0 end
    ui_set_value("night-warmth-bar", frac)
end

update_night_light_preview = function()
    if ui_set_preview == nil then return end
    ui_set_preview("nl-preview-cv", {
        scene = "night_light",
        accent = current_accent,
        night_light_level = night_light_enabled and (night_light_warmth or 50) or 0,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
end

local function apply_night_light_ui(level)
    if level == nil or level < 0 then level = 0 end
    if level > 100 then level = 100 end
    if level > 0 then
        night_light_enabled = true
        night_light_warmth = level
        ui_set_checked("sw-night-light", true)
        ui_set_disabled("sl-night-warmth", false)
        local slider_val = level
        if slider_val < 20 then slider_val = 20 end
        ui_set_value("sl-night-warmth", slider_val)
        ui_set_text("night-warmth-val", warmth_label(level))
        update_warmth_bar(slider_val)
        ui_set_text("night-light-desc", "Night Light active — warm color temperature applied to the display")
    else
        night_light_enabled = false
        ui_set_checked("sw-night-light", false)
        ui_set_disabled("sl-night-warmth", true)
        ui_set_text("night-light-desc", "Making display colors warmer may help prevent eye strain and sleeplessness.")
    end
    update_night_light_preview()
end

local function pack_hot_corners()
    if not hot_corners_enabled then
        return 0
    end
    local tl = (corner_state.tl - 1) & 0xFF
    local tr = (corner_state.tr - 1) & 0xFF
    local bl = (corner_state.bl - 1) & 0xFF
    local br = (corner_state.br - 1) & 0xFF
    return tl | (tr << 8) | (bl << 16) | (br << 24)
end

local function update_corner_widget(key, btn_id, pip_id, card_id, act_cls)
    local idx = corner_state[key] or 1
    if idx < 1 or idx > #corner_actions then idx = 1 end
    local act = corner_actions[idx]
    ui_set_text(btn_id, act)
    if hot_corners_enabled and idx > 1 then
        ui_add_class(pip_id, "hc-pip-active")
        ui_add_class(card_id, "hc-corner-active")
        ui_add_class(card_id, act_cls)
    else
        ui_remove_class(pip_id, "hc-pip-active")
        ui_remove_class(card_id, "hc-corner-active")
        ui_remove_class(card_id, act_cls)
    end
end

update_hc_preview = function()
    if ui_set_preview == nil then return end
    ui_set_preview("hc-preview-cv", {
        scene = "hot_corners",
        show_bezel = true,
        animate = true,
        theme = (current_theme == 1) and "dark" or "light",
        accent = current_accent,
        hot_corners_enabled = hot_corners_enabled,
        hc_tl = (corner_state.tl or 1) - 1,
        hc_tr = (corner_state.tr or 1) - 1,
        hc_bl = (corner_state.bl or 1) - 1,
        hc_br = (corner_state.br or 1) - 1,
        hc_demo_corner = hc_demo_corner,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
end

local function refresh_hot_corners_widgets()
    update_corner_widget("tl", "hc-tl", "hc-pip-tl", "hc-card-tl", "hc-act-tl")
    update_corner_widget("tr", "hc-tr", "hc-pip-tr", "hc-card-tr", "hc-act-tr")
    update_corner_widget("bl", "hc-bl", "hc-pip-bl", "hc-card-bl", "hc-act-bl")
    update_corner_widget("br", "hc-br", "hc-pip-br", "hc-card-br", "hc-act-br")
    ui_set_checked("sw-hot-corners", hot_corners_enabled)
    if hot_corners_enabled then
        ui_set_text("hc-master-desc", "Hot Corners active — triggers configured actions at screen corners")
    else
        ui_set_text("hc-master-desc", "Hot Corners disabled")
    end
    update_hc_preview()
end

local function clamp_corner_wire(b)
    if b < 0 or b >= #corner_actions then return 0 end
    return b
end

local function apply_hot_corners_ui(val)
    if val == nil or val == 0 then
        hot_corners_enabled = false
    else
        local tl = clamp_corner_wire(val & 0xFF)
        local tr = clamp_corner_wire((val >> 8) & 0xFF)
        local bl = clamp_corner_wire((val >> 16) & 0xFF)
        local br = clamp_corner_wire((val >> 24) & 0xFF)
        corner_state.tl = tl + 1
        corner_state.tr = tr + 1
        corner_state.bl = bl + 1
        corner_state.br = br + 1
        hot_corners_enabled = (tl ~= 0 or tr ~= 0 or bl ~= 0 or br ~= 0)
    end
    refresh_hot_corners_widgets()
end

update_dock_preview = function()
    if ui_set_preview == nil then return end
    ui_set_preview("dock-preview-cv", {
        scene = "dock",
        theme = (current_theme == 1) and "dark" or "light",
        accent = current_accent,
        panel_transparent = panel_trans,
        dock_intellihide = (dock_intellihide == 1),
        dock_icon_size = dock_icon_size,
        dock_show_ws = dock_show_ws,
        dim_wallpaper = dim_wallpaper,
        animate = true,
        win_btn_side = win_ctrl_side,
        win_btn_order = win_ctrl_order
    })
end

local function apply_dock_intellihide_ui(val)
    local enabled = (val ~= nil and val ~= 0)
    if enabled then
        dock_intellihide = 1
        ui_set_checked("sw-dock-hide", true)
        ui_set_text("dock-hide-desc", "Intellihide active — the dock glides away when overlapped or maximized")
    else
        dock_intellihide = 0
        ui_set_checked("sw-dock-hide", false)
        ui_set_text("dock-hide-desc", "Never hide — the dock always remains visible along the bottom edge")
    end
    update_dock_preview()
end

local function apply_clock_24h_ui(val)
    if val == 0 then
        clock_24h = 0
        ui_set_value("clock-format", 0)
        ui_set_text("clock-format-preview", "12-Hour format (2:30 PM) — synced live with the top bar")
    else
        clock_24h = 1
        ui_set_value("clock-format", 1)
        ui_set_text("clock-format-preview", "24-Hour format (14:30) — synced live with the top bar")
    end
end

local function apply_dock_icon_size_ui(val)
    if val == nil then return end
    if val < 36 then val = 36 end
    if val > 64 then val = 64 end
    dock_icon_size = val
    ui_set_value("sl-dock-size", val)
    ui_set_text("dock-size-val", tostring(val) .. " pt")
    update_dock_preview()
end

local text_prev_ids = { "text-prev-title", "text-prev-body", "text-prev-cap", "text-prev-btn" }

local function apply_text_scale_ui(ts)
    if ts == nil or ts < 0 or ts > 2 then ts = 0 end
    text_scale = ts
    ui_set_value("text-size-mode", ts)
    for i = 1, #text_prev_ids do
        ui_remove_class(text_prev_ids[i], "ts-large")
        ui_remove_class(text_prev_ids[i], "ts-larger")
    end
    if ts == 1 then
        ui_set_text("text-size-desc", "Large interface text (115%)")
        ui_set_text("text-prev-cap", "Caption · 115%")
        for i = 1, #text_prev_ids do
            ui_add_class(text_prev_ids[i], "ts-large")
        end
    elseif ts == 2 then
        ui_set_text("text-size-desc", "Larger interface text (130%)")
        ui_set_text("text-prev-cap", "Caption · 130%")
        for i = 1, #text_prev_ids do
            ui_add_class(text_prev_ids[i], "ts-larger")
        end
    else
        ui_set_text("text-size-desc", "Default interface text size (100%)")
        ui_set_text("text-prev-cap", "Caption · 100%")
    end
end

local function apply_dnd_ui(val)
    local enabled = (val ~= nil and val ~= 0)
    if enabled then
        dnd_enabled = 1
        ui_set_checked("sw-dnd", true)
        ui_remove_class("dnd-banner", "hidden")
        ui_set_text("dnd-desc", "Do Not Disturb active — notification banners silenced in the top bar")
    else
        dnd_enabled = 0
        ui_set_checked("sw-dnd", false)
        ui_add_class("dnd-banner", "hidden")
        ui_set_text("dnd-desc", "Notifications appear as subtle banners in the top bar")
    end
end

local function apply_natural_scroll_ui(val)
    local enabled = (val ~= nil and val ~= false and val ~= 0)
    if enabled then
        natural_scroll = 1
        ui_set_checked("sw-natural-scroll", true)
        ui_set_text("natural-scroll-desc", "Scrolling moves the content, not the view")
    else
        natural_scroll = 0
        ui_set_checked("sw-natural-scroll", false)
        ui_set_text("natural-scroll-desc", "Traditional wheel direction")
    end
end

local function apply_reduce_motion_ui(val)
    local enabled = (val ~= nil and val ~= false and val ~= 0)
    if enabled then
        reduce_motion = 1
        ui_set_checked("sw-reduce-motion", true)
        ui_set_text("reduce-motion-desc", "Reduced motion active")
    else
        reduce_motion = 0
        ui_set_checked("sw-reduce-motion", false)
        ui_set_text("reduce-motion-desc", "Disable animations in the window manager and interface elements")
    end
end

local function order_to_slots(order)
    local src = wc_order_slots[order] or wc_order_slots[0]
    return { src[1], src[2], src[3] }
end

local function slots_to_order(slots)
    if slots == nil then return nil end
    local a, b, c = slots[1], slots[2], slots[3]
    for ord = 0, 5 do
        local s = wc_order_slots[ord]
        if s[1] == a and s[2] == b and s[3] == c then
            return ord
        end
    end
    return nil
end

local function render_wc_titlebar(side, slots, dragging_slot)
    side = (side == 1) and 1 or 0
    ui_set_class("wc-dock-left", "hidden", side ~= 0)
    ui_set_class("wc-dock-right", "hidden", side ~= 1)
    local active_pfx = (side == 1) and "wc-r-" or "wc-l-"
    local inactive_pfx = (side == 1) and "wc-l-" or "wc-r-"
    for i = 1, 3 do
        local idx_str = tostring(i - 1)
        local btn = (slots ~= nil and slots[i]) or "close"
        local meta = wc_btn_meta[btn] or wc_btn_meta.close
        local dot_id = active_pfx .. "dot-" .. idx_str
        local slot_id = active_pfx .. idx_str
        ui_set_class(dot_id, "wc-dot-close", btn == "close")
        ui_set_class(dot_id, "wc-dot-min",   btn == "min")
        ui_set_class(dot_id, "wc-dot-max",   btn == "max")
        if ui_set_tooltip ~= nil then
            ui_set_tooltip(slot_id, meta.full)
        end
        ui_set_class(slot_id, "wc-slot-dragging", dragging_slot == i)
        ui_set_class(inactive_pfx .. idx_str, "wc-slot-dragging", false)
    end
end

apply_win_ctrl_ui = function(side, order)
    if side ~= 1 then side = 0 end
    if order == nil or order < 0 or order > 5 then order = 0 end
    win_ctrl_side = side
    win_ctrl_order = order
    ui_set_value("win-btn-side", win_ctrl_side)
    render_wc_titlebar(win_ctrl_side, order_to_slots(win_ctrl_order), nil)
    update_style_previews()
    update_wp_hero_preview()
    update_dock_preview()
    update_hc_preview()
    update_display_card()
    update_night_light_preview()
end

sync_appearance_from_desktop = function()
    is_syncing = true
    local got_live_wc = false
    local info = ui_sys_info()
    if info ~= nil then
        if info.theme ~= nil then
            apply_theme_ui(info.theme)
        end
        if info.accent ~= nil then
            apply_accent_ui(info.accent)
        end
        if info.scale_q16 ~= nil and info.scale_q16 > 0 then
            apply_scale_ui(scale_q16_to_idx(info.scale_q16))
        end
        if info.night_light ~= nil then
            apply_night_light_ui(info.night_light)
        end
        if info.hot_corners ~= nil then
            apply_hot_corners_ui(info.hot_corners)
        end
        if info.dock_intellihide ~= nil then
            apply_dock_intellihide_ui(info.dock_intellihide)
        end
        if info.clock_24h ~= nil then
            apply_clock_24h_ui(info.clock_24h)
        end
        if info.dnd_enabled ~= nil then
            apply_dnd_ui(info.dnd_enabled)
        end
        if info.dock_icon_size ~= nil and info.dock_icon_size >= 36 and info.dock_icon_size <= 64 then
            apply_dock_icon_size_ui(info.dock_icon_size)
        end
        if info.text_scale ~= nil and info.text_scale >= 0 and info.text_scale <= 2 then
            apply_text_scale_ui(info.text_scale)
        end
        if info.natural_scroll ~= nil then
            apply_natural_scroll_ui(info.natural_scroll)
        end
        if info.reduce_motion ~= nil then
            apply_reduce_motion_ui(info.reduce_motion)
        end
        local info_side = info.win_ctrl_side
        if info_side == nil then info_side = info.win_btn_side end
        local info_order = info.win_ctrl_order
        if info_order == nil then info_order = info.win_btn_order end
        if info_side ~= nil or info_order ~= nil then
            got_live_wc = true
            apply_win_ctrl_ui(
                (info_side ~= nil) and info_side or win_ctrl_side,
                (info_order ~= nil) and info_order or win_ctrl_order
            )
        end
        apply_display_info(info)
    end
    sync_wallpaper_from_toml(not got_live_wc)
    update_style_previews()
    update_wp_hero_preview()
    update_dock_preview()
    update_hc_preview()
    update_display_card()
    update_night_light_preview()
    is_syncing = false
end

function on_appearance_changed(theme, accent, scale_q16)
    is_syncing = true
    local info = ui_sys_info()
    if info ~= nil then
        is_syncing = false
        sync_appearance_from_desktop()
        return
    end
    if theme ~= nil then apply_theme_ui(theme) end
    if accent ~= nil then apply_accent_ui(accent) end
    if scale_q16 ~= nil and scale_q16 > 0 then
        apply_scale_ui(scale_q16_to_idx(scale_q16))
    end
    is_syncing = false
end

function on_prefs_changed(nl, hc, dh, ob, c24, dnd, ds, ts, ns, rm)
    sync_appearance_from_desktop()
    is_syncing = true
    if ds ~= nil and ds >= 36 and ds <= 64 then
        apply_dock_icon_size_ui(ds)
    end
    if ts ~= nil and ts >= 0 and ts <= 2 then
        apply_text_scale_ui(ts)
    end
    if ns ~= nil then
        apply_natural_scroll_ui(ns)
    end
    if rm ~= nil then
        apply_reduce_motion_ui(rm)
    end
    if ui_get_keymap ~= nil then
        local km = ui_get_keymap()
        if km ~= nil and km ~= active_keymap then
            active_keymap = km
            render_keymap_pane()
        end
    end
    is_syncing = false
end

-- ============================================================================
-- Plug Tab Switchers
-- ============================================================================

function on_desktop_tab(idx)
    desktop_active_tab = idx or 0
    local target = desktop_tab_ids[desktop_active_tab + 1] or "dtab-appearance"
    ui_set_active("desktop-stack", target)
    if target == "dtab-wallpaper" then
        if #wp_items == 0 then
            refresh_wallpapers()
        end
        if not wp_media_loaded then
            start_wp_media_loading()
        else
            update_wp_hero_preview()
            update_wp_hero_meta()
        end
    end
end

function on_displays_tab(idx)
    ui_set_active("displays-stack", displays_tab_ids[idx + 1] or "disptab-displays")
end

function on_keyboard_tab(idx)
    ui_set_active("keyboard-stack", keyboard_tab_ids[idx + 1] or "kbtab-layout")
end

function on_mouse_tab(idx)
    ui_set_active("mouse-stack", mouse_tab_ids[idx + 1] or "mstab-clicking")
end

function on_apps_tab(idx)
    local target = apps_tab_ids[idx + 1] or "appstab-defaults"
    if target == "appstab-installed" and #scanned_apps == 0 then
        refresh_apps_list()
    end
    ui_set_active("apps-stack", target)
end

function on_system_tab(idx)
    ui_set_active("system-stack", system_tab_ids[idx + 1] or "systab-os")
end

-- ============================================================================
-- Plug 1: Desktop User Action Handlers
-- ============================================================================

local function select_theme(t)
    if is_syncing then return end
    if t ~= 1 then t = 0 end
    if t == current_theme then return end
    apply_theme_ui(t)
    if current_theme == 1 then
        ui_show_toast("Switched to Dark style")
    else
        ui_show_toast("Switched to Light style")
    end
    ui_set_appearance(current_theme, -1, 0)
end

function on_style_light() select_theme(0) end
function on_style_dark()  select_theme(1) end

function on_dim_wallpaper_toggle(checked)
    if is_syncing then return end
    dim_wallpaper = (checked == true or checked == 1)
    if dim_wallpaper then
        ui_set_text("dim-wp-desc", "Dark style wallpaper dimming enabled")
    else
        ui_set_text("dim-wp-desc", "Subtly darken wallpaper backdrop while Dark style is active")
    end
    update_style_previews()
    update_wp_hero_preview()
    update_wp_hero_meta()
    update_dock_preview()
    if ui_set_prefs ~= nil then
        ui_set_prefs({ dim_wallpaper = dim_wallpaper })
    end
end

local function select_accent(idx)
    if is_syncing then return end
    if idx == current_accent then return end
    apply_accent_ui(idx)
    local name = accent_names[current_accent + 1] or "Blue"
    ui_set_appearance(-1, current_accent, 0)
    ui_show_toast("Accent color: " .. name)
end

function on_accent_0() select_accent(0) end
function on_accent_1() select_accent(1) end
function on_accent_2() select_accent(2) end
function on_accent_3() select_accent(3) end
function on_accent_4() select_accent(4) end
function on_accent_5() select_accent(5) end
function on_accent_6() select_accent(6) end
function on_accent_7() select_accent(7) end

function on_win_side_change(idx)
    if is_syncing then return end
    local side = (idx == 1) and 1 or 0
    local order = win_ctrl_order
    if side == 1 and order == 0 then
        order = 1
    elseif side == 0 and (order == 1 or order == 3) then
        order = 0
    end
    apply_win_ctrl_ui(side, order)
    if ui_set_prefs ~= nil then
        ui_set_prefs({ win_ctrl_side = win_ctrl_side, win_ctrl_order = win_ctrl_order })
    end
    ui_show_toast("Window controls: " .. ((win_ctrl_side == 1) and "Right" or "Left"))
end

local WC_SLOT_PITCH_PT = 26
local WC_SWAP_HYST_PT  = 18

local function parse_wc_node(node_id)
    if type(node_id) ~= "string" or node_id == "" then return nil, nil end
    if node_id == "wc-l-0" or node_id == "wc-l-dot-0" then return 0, 1 end
    if node_id == "wc-l-1" or node_id == "wc-l-dot-1" then return 0, 2 end
    if node_id == "wc-l-2" or node_id == "wc-l-dot-2" then return 0, 3 end
    if node_id == "wc-r-0" or node_id == "wc-r-dot-0" then return 1, 1 end
    if node_id == "wc-r-1" or node_id == "wc-r-dot-1" then return 1, 2 end
    if node_id == "wc-r-2" or node_id == "wc-r-dot-2" then return 1, 3 end
    if node_id == "wc-zone-left" or node_id == "wc-dock-left" then return 0, nil end
    if node_id == "wc-zone-right" or node_id == "wc-dock-right" then return 1, nil end
    return nil, nil
end

local function find_wc_slot(slots, btn)
    if slots == nil or btn == nil then return nil end
    for i = 1, 3 do
        if slots[i] == btn then return i end
    end
    return nil
end

local function shift_insert_wc_slot(slots, btn, target_slot)
    if slots == nil or btn == nil or target_slot == nil or target_slot < 1 or target_slot > 3 then
        return false
    end
    local cur = find_wc_slot(slots, btn)
    if cur == nil or cur == target_slot then
        return false
    end
    table.remove(slots, cur)
    table.insert(slots, target_slot, btn)
    return true
end

local function stop_wc_drag_timer()
    if wc_drag.timer_armed then
        wc_drag.timer_armed = false
        if not wp_thumb_timer_active and ui_set_interval ~= nil then
            ui_set_interval(0, "")
        end
    end
end

local function arm_wc_drag_timer()
    if not wp_thumb_timer_active and ui_set_interval ~= nil then
        wc_drag.timer_armed = true
        ui_set_interval(200, "on_wc_drag_cancel_tick")
    end
end

local function update_wc_drop_zones(preview_side, hot_side)
    local left_avail = (preview_side == 1)
    local right_avail = (preview_side == 0)
    ui_set_class("wc-zone-left", "wc-zone-drop-avail", left_avail)
    ui_set_class("wc-zone-right", "wc-zone-drop-avail", right_avail)
    ui_set_class("wc-zone-left", "wc-zone-drop-hot", hot_side == 0)
    ui_set_class("wc-zone-right", "wc-zone-drop-hot", hot_side == 1)
end

local function clear_wc_drag_ui()
    stop_wc_drag_timer()
    wc_drag.active = false
    wc_drag.left_pending = false
    wc_drag.btn = nil
    wc_drag.preview_slots = nil
    wc_drag.anchor_x = nil
    wc_drag.anchor_slot = nil
    ui_remove_class("wc-titlebar", "wc-titlebar-dragging")
    ui_remove_class("wc-zone-left", "wc-zone-drop-avail")
    ui_remove_class("wc-zone-right", "wc-zone-drop-avail")
    ui_remove_class("wc-zone-left", "wc-zone-drop-hot")
    ui_remove_class("wc-zone-right", "wc-zone-drop-hot")
end

function on_drag_start(node_id, x_pt, y_pt)
    if drag == nil or drag.start == nil then return end
    local side, slot = parse_wc_node(node_id)
    if slot == nil or side ~= win_ctrl_side then return end
    local slots = order_to_slots(win_ctrl_order)
    local btn = slots[slot]
    if btn == nil then return end
    local meta = wc_btn_meta[btn] or wc_btn_meta.close
    stop_wc_drag_timer()
    wc_drag.active = true
    wc_drag.left_pending = false
    wc_drag.btn = btn
    wc_drag.orig_side = win_ctrl_side
    wc_drag.orig_order = win_ctrl_order
    wc_drag.preview_side = win_ctrl_side
    wc_drag.preview_slots = slots
    wc_drag.anchor_x = tonumber(x_pt) or 0
    wc_drag.anchor_slot = slot
    ui_add_class("wc-titlebar", "wc-titlebar-dragging")
    update_wc_drop_zones(wc_drag.preview_side, nil)
    render_wc_titlebar(wc_drag.preview_side, wc_drag.preview_slots, slot)
    drag:start({ ["ruby/wc-button"] = wc_drag.btn }, { label = meta.full })
end

function on_drag_motion(node_id, x_pt, y_pt)
    if not wc_drag.active then return end
    wc_drag.left_pending = false
    stop_wc_drag_timer()
    local mx = tonumber(x_pt)
    local side, _ = parse_wc_node(node_id)

    -- Dragging into the opposite fixed-width side zone moves the cluster cleanly without layout shift
    if side ~= nil and side ~= wc_drag.preview_side then
        wc_drag.preview_side = side
        local cur_slot = find_wc_slot(wc_drag.preview_slots, wc_drag.btn) or 1
        if mx ~= nil then
            wc_drag.anchor_x = mx
            wc_drag.anchor_slot = cur_slot
        end
        update_wc_drop_zones(wc_drag.preview_side, side)
        render_wc_titlebar(wc_drag.preview_side, wc_drag.preview_slots, cur_slot)
        return
    end

    ui_remove_class("wc-zone-left", "wc-zone-drop-hot")
    ui_remove_class("wc-zone-right", "wc-zone-drop-hot")

    -- Continuous x_pt midpoint crossing with 10pt anti-jitter hysteresis band:
    -- smooth single-step glide even with vertical pointer drift and zero edge oscillation.
    if mx == nil or wc_drag.anchor_x == nil or wc_drag.anchor_slot == nil then return end
    local cur = find_wc_slot(wc_drag.preview_slots, wc_drag.btn)
    if cur == nil then return end
    local changed = false
    while true do
        local cx = wc_drag.anchor_x + (cur - wc_drag.anchor_slot) * WC_SLOT_PITCH_PT
        if cur < 3 and mx >= (cx + WC_SWAP_HYST_PT) then
            shift_insert_wc_slot(wc_drag.preview_slots, wc_drag.btn, cur + 1)
            cur = cur + 1
            changed = true
        elseif cur > 1 and mx <= (cx - WC_SWAP_HYST_PT) then
            shift_insert_wc_slot(wc_drag.preview_slots, wc_drag.btn, cur - 1)
            cur = cur - 1
            changed = true
        else
            break
        end
    end
    if changed then
        render_wc_titlebar(wc_drag.preview_side, wc_drag.preview_slots, cur)
    end
end

function on_drag_leave()
    if not wc_drag.active then return end
    ui_remove_class("wc-zone-left", "wc-zone-drop-hot")
    ui_remove_class("wc-zone-right", "wc-zone-drop-hot")
    wc_drag.left_pending = true
    arm_wc_drag_timer()
end

function on_wc_drag_cancel_tick()
    stop_wc_drag_timer()
    if wc_drag.active and wc_drag.left_pending then
        local orig_side = wc_drag.orig_side
        local orig_order = wc_drag.orig_order
        clear_wc_drag_ui()
        render_wc_titlebar(orig_side, order_to_slots(orig_order), nil)
    end
end

function on_drop(offer, x_pt, y_pt)
    if not wc_drag.active then return end
    local valid_offer = (offer ~= nil and offer.has ~= nil and offer:has("ruby/wc-button"))
    local new_side = wc_drag.preview_side
    local new_order = slots_to_order(wc_drag.preview_slots)
    local orig_side = wc_drag.orig_side
    local orig_order = wc_drag.orig_order
    clear_wc_drag_ui()
    if (not valid_offer) or new_order == nil then
        render_wc_titlebar(orig_side, order_to_slots(orig_order), nil)
        return
    end
    apply_win_ctrl_ui(new_side, new_order)
    if ui_set_prefs ~= nil then
        ui_set_prefs({ win_ctrl_side = win_ctrl_side, win_ctrl_order = win_ctrl_order })
    end
    local side_lbl = (win_ctrl_side == 1) and "Right" or "Left"
    local ord_lbl = win_order_labels[win_ctrl_order + 1] or "Close · Minimize · Maximize"
    if new_side ~= orig_side and new_order == orig_order then
        ui_show_toast("Window controls: " .. side_lbl)
    elseif new_side ~= orig_side then
        ui_show_toast("Window controls: " .. side_lbl .. " · " .. ord_lbl)
    else
        ui_show_toast("Button order: " .. ord_lbl)
    end
end

function on_text_size_change(idx)
    if is_syncing then return end
    if idx == nil or idx < 0 or idx > 2 then idx = 0 end
    apply_text_scale_ui(idx)
    ui_set_prefs(-1, -1, -1, -1, -1, -1, -1, idx)
    local names = { "Default", "Large", "Larger" }
    ui_show_toast("Text size: " .. (names[idx + 1] or "Default"))
end

function on_reduce_motion_toggle(checked)
    if is_syncing then return end
    if checked then
        reduce_motion = 1
        ui_set_text("reduce-motion-desc", "Reduced motion active")
    else
        reduce_motion = 0
        ui_set_text("reduce-motion-desc", "Disable animations in the window manager and interface elements")
    end
    ui_set_prefs(-1, -1, -1, -1, -1, -1, -1, -1, -1, reduce_motion)
end

function on_always_scrollbars_toggle(checked)
    if checked then
        ui_set_text("scrollbars-desc", "Scrollbars are always visible")
    else
        ui_set_text("scrollbars-desc", "Scrollbars will take up space even when not in use")
    end
end

function on_dock_hide_toggle(checked)
    if is_syncing then return end
    if checked then
        dock_intellihide = 1
        ui_set_text("dock-hide-desc", "Intellihide active — the dock glides away when overlapped or maximized")
        ui_show_toast("Dock Intellihide enabled")
    else
        dock_intellihide = 0
        ui_set_text("dock-hide-desc", "Never hide — the dock always remains visible along the bottom edge")
        ui_show_toast("Dock always visible")
    end
    update_dock_preview()
    ui_set_prefs(-1, -1, dock_intellihide, -1, -1, -1)
end

function on_dock_size_change(val)
    if val == nil then return end
    if val < 36 then val = 36 end
    if val > 64 then val = 64 end
    dock_icon_size = val
    ui_set_text("dock-size-val", tostring(val) .. " pt")
    update_dock_preview()
    if not is_syncing then
        ui_set_prefs(-1, -1, -1, -1, -1, -1, val, -1)
    end
end

function on_dock_ws_toggle(checked)
    dock_show_ws = (checked == true or checked == 1)
    if dock_show_ws then
        ui_set_text("dock-ws-desc", "Display Multitasking View trigger on the left of the dock")
    else
        ui_set_text("dock-ws-desc", "Workspace Switcher icon hidden from the dock")
    end
    update_dock_preview()
    update_style_previews()
    update_wp_hero_preview()
end

function on_panel_trans_toggle(checked)
    panel_trans = (checked == true or checked == 1)
    if panel_trans then
        ui_set_text("panel-trans-desc", "Top bar stays translucent over wallpaper and darkens when maximized")
    else
        ui_set_text("panel-trans-desc", "Top bar uses solid background at all times")
    end
    update_dock_preview()
    update_style_previews()
    update_wp_hero_preview()
end

function on_hot_corners_toggle(checked)
    if is_syncing then return end
    hot_corners_enabled = checked
    if checked then
        if corner_state.tl == 1 and corner_state.tr == 1 and corner_state.bl == 1 and corner_state.br == 1 then
            corner_state.bl = 2
        end
    end
    local packed = pack_hot_corners()
    refresh_hot_corners_widgets()
    ui_set_prefs(-1, packed, -1, -1, -1, -1)
    if checked then
        ui_show_toast("Hot Corners enabled")
    else
        ui_show_toast("Hot Corners disabled")
    end
end

local function cycle_corner(key, label)
    if is_syncing then return end
    local next_idx = (corner_state[key] or 1) + 1
    if next_idx > #corner_actions then
        next_idx = 1
    end
    corner_state[key] = next_idx
    hc_demo_corner = key

    local any_active = (corner_state.tl > 1) or (corner_state.tr > 1) or (corner_state.bl > 1) or (corner_state.br > 1)
    hot_corners_enabled = any_active

    local packed = pack_hot_corners()
    refresh_hot_corners_widgets()
    ui_set_prefs(-1, packed, -1, -1, -1, -1)
    ui_show_toast(label .. ": " .. corner_actions[next_idx])
end

function on_hc_tl() cycle_corner("tl", "Top Left") end
function on_hc_tr() cycle_corner("tr", "Top Right") end
function on_hc_bl() cycle_corner("bl", "Bottom Left") end
function on_hc_br() cycle_corner("br", "Bottom Right") end

-- ============================================================================
-- Plug 2: Displays Handlers
-- ============================================================================

function on_scale_change(idx)
    if is_syncing then return end
    apply_scale_ui(idx)
    local q16 = scale_values[current_scale_idx + 1] or 65536
    local lbl = scale_labels[current_scale_idx + 1] or "100% (1.0x)"
    ui_set_appearance(-1, -1, q16)
    ui_show_toast("Display scale set to " .. lbl)
end

function on_detect_displays()
    sync_appearance_from_desktop()
    local name = disp_name
    if name == nil or name == "" then
        name = "Primary Display"
    end
    if disp_w > 0 and disp_h > 0 then
        ui_show_toast("Detected 1 display: " .. name .. " (" .. tostring(disp_w) .. "×" .. tostring(disp_h) .. ")")
    else
        ui_show_toast("Detected 1 display: " .. name)
    end
end

function on_night_light_toggle(checked)
    if is_syncing then return end
    night_light_enabled = checked
    ui_set_disabled("sl-night-warmth", not checked)
    if checked then
        if night_light_warmth < 20 then night_light_warmth = 50 end
        ui_set_value("sl-night-warmth", night_light_warmth)
        ui_set_text("night-warmth-val", warmth_label(night_light_warmth))
        update_warmth_bar(night_light_warmth)
        ui_set_prefs(night_light_warmth, -1, -1, -1, -1, -1)
        ui_set_text("night-light-desc", "Night Light active — warm color temperature applied to the display")
        ui_show_toast("Night Light enabled (" .. warmth_label(night_light_warmth) .. ")")
    else
        ui_set_prefs(0, -1, -1, -1, -1, -1)
        ui_set_text("night-light-desc", "Making display colors warmer may help prevent eye strain and sleeplessness.")
        ui_show_toast("Night Light disabled")
    end
    update_night_light_preview()
end

function on_night_warmth_change(val)
    if is_syncing then return end
    night_light_warmth = val
    ui_set_text("night-warmth-val", warmth_label(val))
    update_warmth_bar(val)
    update_night_light_preview()
    if night_light_enabled then
        ui_set_prefs(night_light_warmth, -1, -1, -1, -1, -1)
    end
end

-- ============================================================================
-- Plug 3: Keyboard Handlers
-- ============================================================================

local keymap_catalog = {
    { id = 0, code = "US", name = "English (US)", desc = "ANSI QWERTY" },
    { id = 1, code = "UK", name = "English (UK)", desc = "ISO QWERTY (£, € via AltGr+4)" },
    { id = 2, code = "DE", name = "Deutsch (DE)", desc = "QWERTZ (ä, ö, ü, ß, AltGr + dead keys)" },
    { id = 3, code = "FR", name = "Français (FR)", desc = "AZERTY (é, è, ç, à, ù, AltGr + dead keys)" },
    { id = 4, code = "ES", name = "Español (ES)", desc = "QWERTY-ES (ñ, ¡, ¿, AltGr + dead keys)" },
    { id = 5, code = "DV", name = "Dvorak", desc = "US Dvorak ergonomic layout" },
    { id = 6, code = "CM", name = "Colemak", desc = "Colemak ergonomic layout" },
}
active_keymap = 0

function render_keymap_pane()
    if ui_get_keymap ~= nil then
        local live_km = ui_get_keymap()
        if live_km ~= nil and live_km >= 0 and live_km <= 6 then
            active_keymap = live_km
        end
    end
    local cur = keymap_catalog[active_keymap + 1] or keymap_catalog[1]
    ui_clear("kbtab-layout")

    local summary = ui_add("kbtab-layout", { tag = "box", class = "card" })
    if summary ~= nil then
        local top = ui_add(summary, { tag = "box", class = "row between" })
        if top ~= nil then
            local left = ui_add(top, { tag = "box", class = "row spaced grow-col" })
            if left ~= nil then
                ui_add(left, { tag = "icon", icon = "preferences-desktop-keyboard", size = 32 })
                local info = ui_add(left, { tag = "box", class = "tight grow-col" })
                if info ~= nil then
                    ui_add(info, { tag = "label", class = "title-3", text = cur.name })
                    ui_add(info, { tag = "label", class = "caption", text = "Active keyboard layout — " .. cur.desc })
                end
            end
            ui_add(top, { tag = "label", class = "status-pill-ok", text = cur.code })
        end
        local r1 = ui_add(summary, { tag = "box", class = "row between row-div" })
        if r1 ~= nil then
            ui_add(r1, { tag = "label", class = "dim-label", text = "Switch layout" })
            ui_add(r1, { tag = "label", text = "Super + Shift + Space" })
        end
        local r2 = ui_add(summary, { tag = "box", class = "row between" })
        if r2 ~= nil then
            ui_add(r2, { tag = "label", class = "dim-label", text = "Dead keys & AltGr" })
            ui_add(r2, { tag = "label", text = "Enabled (Right Alt = AltGr)" })
        end
        local r3 = ui_add(summary, { tag = "box", class = "row between" })
        if r3 ~= nil then
            ui_add(r3, { tag = "label", class = "dim-label", text = "Super key behavior" })
            ui_add(r3, { tag = "label", text = "Applications Menu" })
        end
    end

    local list_card = ui_add("kbtab-layout", { tag = "box", class = "card" })
    if list_card ~= nil then
        ui_add(list_card, { tag = "label", class = "title-4-strong", text = "Keyboard Layouts" })
        for i = 1, #keymap_catalog do
            local item = keymap_catalog[i]
            local is_act = (item.id == active_keymap)
            local row_cls = "font-row"
            if is_act then row_cls = "font-row font-row-active" end
            local row = ui_add(list_card, {
                tag = "box",
                id = "km-" .. tostring(item.id),
                class = row_cls,
                on_click = "on_keymap_item_click"
            })
            if row ~= nil then
                local info = ui_add(row, { tag = "box", class = "tight grow-col" })
                if info ~= nil then
                    ui_add(info, { tag = "label", class = "title-4-strong", text = item.name })
                    ui_add(info, { tag = "label", class = "caption", text = item.desc })
                end
                local badge_cls = "preview-pill"
                local badge_txt = item.code
                if is_act then
                    badge_cls = "perm-badge-elevated"
                    badge_txt = "Active"
                end
                ui_add(row, { tag = "label", class = badge_cls, text = badge_txt })
            end
        end
    end

    local test_card = ui_add("kbtab-layout", { tag = "box", class = "card" })
    if test_card ~= nil then
        ui_add(test_card, { tag = "label", class = "title-4-strong", text = "Test Keyboard Layout" })
        ui_add(test_card, { tag = "text-field", id = "kb-layout-test", placeholder = "Type to test your layout…" })
    end
end

function on_keymap_item_click(node_id)
    if type(node_id) ~= "string" then return end
    local id_num = tonumber(string.sub(node_id, 4))
    if id_num == nil or id_num < 0 or id_num > 6 then return end
    active_keymap = id_num
    if ui_set_keymap ~= nil then
        ui_set_keymap(id_num)
    end
    render_keymap_pane()
end

function on_key_repeat_toggle(checked)
    ui_set_disabled("sl-repeat-delay", not checked)
    ui_set_disabled("sl-repeat-speed", not checked)
    if checked then
        ui_set_text("kb-repeat-desc", "Repeat characters while a key is held down")
    else
        ui_set_text("kb-repeat-desc", "Key repeat disabled")
    end
end

function on_repeat_delay_change(val)
    ui_set_text("repeat-delay-val", tostring(val) .. " ms")
end

function on_repeat_speed_change(val)
    ui_set_text("repeat-speed-val", tostring(val) .. " chars/s")
end

function on_kb_a11y_toggle(checked)
    -- Session-local typing accessibility preview toggles
end

-- ============================================================================
-- Plug 4: Mouse & Touchpad Handlers
-- ============================================================================

function on_mouse_primary_change(idx)
    if idx == 1 then
        ui_set_text("mouse-primary-desc", "Right button selects and activates items")
    else
        ui_set_text("mouse-primary-desc", "Left button selects and activates items")
    end
end

function on_dblclick_change(val)
    ui_set_text("dblclick-speed-val", tostring(val) .. " ms")
end

function on_middle_paste_toggle(checked)
    -- Session-local preview toggle
end

function on_pointer_speed_change(val)
    local tag = ""
    if val <= 3 then
        tag = " (Slow)"
    elseif val >= 8 then
        tag = " (Fast)"
    elseif val == 5 then
        tag = " (Default)"
    end
    ui_set_text("pointer-speed-val", tostring(val) .. " / 10" .. tag)
end

function on_mouse_accel_change(idx)
    if idx == 1 then
        ui_set_text("mouse-accel-desc", "Flat (no acceleration)")
    elseif idx == 2 then
        ui_set_text("mouse-accel-desc", "Adaptive pointer curve")
    else
        ui_set_text("mouse-accel-desc", "Hardware default curve")
    end
end

function on_natural_scroll_toggle(checked)
    if is_syncing then return end
    if checked then
        natural_scroll = 1
        ui_set_text("natural-scroll-desc", "Scrolling moves the content, not the view")
    else
        natural_scroll = 0
        ui_set_text("natural-scroll-desc", "Traditional wheel direction")
    end
    ui_set_prefs(-1, -1, -1, -1, -1, -1, -1, -1, natural_scroll, -1)
end

function on_tap_click_toggle(checked)
    ui_set_disabled("sw-tap-drag", not checked)
    if checked then
        ui_set_text("tap-drag-desc", "Double-tap and hold to drag windows or selections")
    else
        ui_set_text("tap-drag-desc", "Enable Tap to Click first to use double-tap dragging")
    end
end

function on_tap_drag_toggle(checked)
    -- Session-local preview toggle
end

function on_tp_scroll_change(idx)
    -- Session-local preview toggle
end

function on_tp_typing_toggle(checked)
    -- Session-local preview toggle
end

-- ============================================================================
-- Plug 5: Notifications Handlers
-- ============================================================================

function on_dnd_toggle(checked)
    if is_syncing then return end
    if checked then
        apply_dnd_ui(1)
        ui_show_toast("Do Not Disturb enabled")
    else
        apply_dnd_ui(0)
        ui_show_toast("Do Not Disturb disabled")
    end
    ui_set_prefs(-1, -1, -1, -1, -1, dnd_enabled)
end

function on_test_notify()
    ui_notify("System Settings", "Notifications are working cleanly.", "notification-symbolic", 0)
    if dnd_enabled ~= 0 then
        ui_show_toast("Notification sent (silenced while Do Not Disturb is active)")
    else
        ui_show_toast("Test notification sent")
    end
end

-- ============================================================================
-- Plug 8: Date & Time Handlers
-- ============================================================================

function on_clock_format_change(idx)
    if is_syncing then return end
    if idx == 0 then
        apply_clock_24h_ui(0)
        ui_show_toast("Clock set to 12-Hour format")
    else
        apply_clock_24h_ui(1)
        ui_show_toast("Clock set to 24-Hour format")
    end
    ui_set_prefs(-1, -1, -1, -1, clock_24h, -1)
end

function on_show_date_toggle(checked)
    ui_set_disabled("sw-show-weekday", not checked)
    if checked then
        ui_set_text("show-date-desc", "Display month and day next to the top bar clock")
    else
        ui_set_text("show-date-desc", "Date hidden in the top bar (Day of Week disabled)")
    end
end

function on_show_weekday_toggle(checked)
    if checked then
        ui_set_text("show-weekday-desc", "Include weekday abbreviation in the top bar date label")
    else
        ui_set_text("show-weekday-desc", "Weekday omitted from the top bar date label")
    end
end

function on_show_weeks_toggle(checked)
    if checked then
        ui_set_text("show-weeks-desc", "Showing ISO week numbers in the Calendar popover")
    else
        ui_set_text("show-weeks-desc", "Show ISO week numbers in the Calendar popover")
    end
end

-- ============================================================================
-- Plug 10 & 11: Sound & Power Handlers
-- ============================================================================

local function apply_sound_ui()
    ui_set_value("sl-sound-vol", sound_power.volume)
    ui_set_checked("sw-sound-mute", sound_power.muted)
    ui_set_disabled("sl-sound-vol", sound_power.muted)
    ui_set_checked("sw-sound-alert", sound_power.alert_sound)
    if sound_power.muted or sound_power.volume <= 0 then
        ui_set_icon("sound-vol-icon", "audio-volume-muted-symbolic")
        ui_set_text("sound-vol-val", "Muted")
        ui_set_text("sound-mute-desc", "Audio output is muted")
    else
        ui_set_icon("sound-vol-icon", "audio-volume-high-symbolic")
        ui_set_text("sound-vol-val", tostring(sound_power.volume) .. "%")
        ui_set_text("sound-mute-desc", "Silence all audio output")
    end
    if sound_power.alert_sound then
        ui_set_text("sound-alert-desc", "Play a subtle sound for system alerts and notifications")
    else
        ui_set_text("sound-alert-desc", "System alert sounds are silenced")
    end
end

function on_sound_vol_change(val)
    if is_syncing or val == nil then return end
    if val < 0 then val = 0 end
    if val > 100 then val = 100 end
    sound_power.volume = val
    if val > 0 and sound_power.muted then
        sound_power.muted = false
    end
    apply_sound_ui()
end

function on_sound_mute_toggle(checked)
    if is_syncing then return end
    sound_power.muted = checked
    apply_sound_ui()
end

function on_sound_alert_toggle(checked)
    if is_syncing then return end
    sound_power.alert_sound = checked
    apply_sound_ui()
end

local function apply_power_ui()
    ui_set_value("power-mode", sound_power.power_mode)
    if sound_power.power_mode == 0 then
        ui_set_text("power-mode-desc", "Reduced performance to extend battery life and lower heat")
    elseif sound_power.power_mode == 2 then
        ui_set_text("power-mode-desc", "Maximum responsiveness and throughput")
    else
        ui_set_text("power-mode-desc", "Standard performance and power usage")
    end

    ui_set_value("power-display-sleep", sound_power.display_sleep)
    local sleep_descs = {
        "Turn off the screen after 5 minutes of inactivity",
        "Turn off the screen after 15 minutes of inactivity",
        "Turn off the screen after 30 minutes of inactivity",
        "Keep the display on while active"
    }
    ui_set_text("power-display-desc", sleep_descs[sound_power.display_sleep + 1] or sleep_descs[2])

    ui_set_value("power-button-action", sound_power.power_btn)
    local btn_descs = {
        "Ask what to do when the power button is pressed",
        "Shut down immediately when the power button is pressed",
        "Suspend the system when the power button is pressed"
    }
    ui_set_text("power-btn-desc", btn_descs[sound_power.power_btn + 1] or btn_descs[1])
end

function on_power_mode_change(idx)
    if is_syncing or idx == nil then return end
    if idx < 0 or idx > 2 then idx = 1 end
    sound_power.power_mode = idx
    apply_power_ui()
    local names = { "Power Saver", "Balanced", "Performance" }
    ui_show_toast("Power mode: " .. (names[idx + 1] or "Balanced"))
end

function on_power_display_sleep_change(idx)
    if is_syncing or idx == nil then return end
    if idx < 0 or idx > 3 then idx = 1 end
    sound_power.display_sleep = idx
    apply_power_ui()
end

function on_power_button_action_change(idx)
    if is_syncing or idx == nil then return end
    if idx < 0 or idx > 2 then idx = 0 end
    sound_power.power_btn = idx
    apply_power_ui()
end

-- ============================================================================
-- Plug 9: System Action Handlers & Forgiving Restore Defaults Dialog
-- ============================================================================

function on_run_onboarding()
    ui_set_prefs(-1, -1, -1, 0, -1, -1)
    ui_launch_app("/Applications/Onboarding.app")
    ui_show_toast("Launching Welcome Onboarding…")
end

function on_open_monitor()
    ui_launch_app("/Applications/Monitor.app")
    ui_show_toast("Launching System Monitor…")
end

function on_restore_defaults()
    ui_show_dialog({
        title = "Restore Default Settings?",
        body = "This resets Light style, Blue accent, 100% display scale, Night Light, Hot Corners, Dock Intellihide, 24-Hour clock, and Do Not Disturb.",
        icon = "dialog-warning",
        cancel_label = "Cancel",
        confirm_label = "Restore Defaults",
        destructive = true,
        on_confirm = "on_confirm_restore_defaults"
    })
end

function on_confirm_restore_defaults()
    is_syncing = true
    apply_theme_ui(0)
    apply_accent_ui(0)
    apply_scale_ui(0)
    apply_night_light_ui(0)
    corner_state = { tl = 1, tr = 1, bl = 2, br = 1 }
    apply_hot_corners_ui(0)
    apply_dock_intellihide_ui(1)
    apply_dock_icon_size_ui(48)
    apply_text_scale_ui(0)
    apply_clock_24h_ui(1)
    apply_dnd_ui(0)
    apply_natural_scroll_ui(0)
    apply_reduce_motion_ui(0)
    apply_win_ctrl_ui(0, 0)
    dim_wallpaper = false
    ui_set_checked("sw-dim-wallpaper", false)
    ui_set_text("dim-wp-desc", "Subtly darken wallpaper backdrop while Dark style is active")
    update_style_previews()
    update_dock_preview()
    wp_fill_mode = 0
    ui_set_value("wp-fill", 0)
    sound_power.volume = 75
    sound_power.muted = false
    sound_power.alert_sound = true
    sound_power.power_mode = 1
    sound_power.display_sleep = 1
    sound_power.power_btn = 0
    apply_sound_ui()
    apply_power_ui()
    is_syncing = false

    ui_set_appearance(0, 0, 65536)
    ui_set_prefs(0, 0, 1, -1, 1, 0, 48, 0, 0, 0)
    if ui_set_prefs ~= nil then
        ui_set_prefs({ dim_wallpaper = false, win_ctrl_side = 0, win_ctrl_order = 0 })
    end
    if ui_set_wallpaper ~= nil then
        if ui_set_wallpaper("default:auto", 0) then
            wp_is_solid = false
            wp_solid_idx = -1
            wp_active_id = "auto"
            wp_active_target = "default:auto"
            wp_active_label = "Auto (Follows Style)"
            update_wp_solid_swatches_ui()
            update_wp_tile_selection_ui()
            update_wp_hero_preview()
            update_wp_hero_meta()
            if wp_media_loaded then
                load_wp_hero_media()
            end
        end
    end
    if ui_set_font ~= nil then
        ui_set_font("")
        font_active_path = ""
        render_fonts_list()
    end
    ui_show_toast("Default desktop settings restored")
end

-- ============================================================================
-- Global Keyboard Navigation: Esc, Alt+Left/Right/Up, Ctrl+Q
-- ============================================================================

function on_key(key, mods)
    local m = mods or 0
    if (m & MOD_CTRL) ~= 0 and key == "q" then
        ui_close()
        return
    end
    if (m & MOD_ALT) ~= 0 and key == "left" then
        on_nav_back()
        return
    end
    if (m & MOD_ALT) ~= 0 and key == "right" then
        on_nav_forward()
        return
    end
    if (m & MOD_ALT) ~= 0 and key == "up" then
        on_show_all()
        return
    end
    if key == "escape" then
        if search_query ~= "" then
            ui_set_value("settings-search", "")
            apply_search_filter("")
        elseif active_page ~= "page-home" then
            on_show_all()
        end
    end
end

-- ============================================================================
-- Responsive Layout Adaptation (Window Resize Breakpoints)
-- ============================================================================

local home_grid_ids = { "grid-personal", "grid-hardware", "grid-network", "grid-system" }
local kb_grid_ids   = { "kb-shortcuts-wm", "kb-shortcuts-apps" }
local last_home_cols  = nil
local last_wp_cols    = nil
local last_kb_cols    = nil
local last_notif_cols = nil

local function set_grid_cols(id, cols)
    for c = 1, 6 do
        ui_remove_class(id, "cols-" .. tostring(c))
    end
    ui_add_class(id, "cols-" .. tostring(cols))
end

function on_resize(w, h)
    if w == nil or w <= 0 then return end

    local home_cols = (w < 580) and 4 or 5
    if home_cols ~= last_home_cols then
        last_home_cols = home_cols
        for i = 1, #home_grid_ids do
            set_grid_cols(home_grid_ids[i], home_cols)
        end
    end

    local wp_cols = (w < 600) and 2 or 3
    if wp_cols ~= last_wp_cols then
        last_wp_cols = wp_cols
        set_grid_cols("wp-grid", wp_cols)
    end

    local kb_cols = (w < 600) and 1 or 2
    if kb_cols ~= last_kb_cols then
        last_kb_cols = kb_cols
        for i = 1, #kb_grid_ids do
            set_grid_cols(kb_grid_ids[i], kb_cols)
        end
    end

    local notif_cols = (w < 540) and 1 or 3
    if notif_cols ~= last_notif_cols then
        last_notif_cols = notif_cols
        set_grid_cols("notif-opts-grid", notif_cols)
    end
end

-- ============================================================================
-- Startup Initialization (Zero IPC Echo Writes; Preserves Dark Mode & Prefs)
-- ============================================================================

sync_appearance_from_desktop()
refresh_active_font_info()
refresh_sys_info()
render_keymap_pane()
sync_nav_chrome()

local init_w, init_h = 700, 456
if ui_get_viewport_rect ~= nil then
    local vr = ui_get_viewport_rect()
    if vr ~= nil and vr.w ~= nil and vr.w > 0 then
        init_w = vr.w
        if vr.h ~= nil and vr.h > 0 then
            init_h = vr.h
        end
    end
end
on_resize(init_w, init_h)

-- ---- macOS Global Menu Bar for System Settings (single-window: Settings IS Preferences) ----
if app and app.menu then
    app:menu({
        single_window = true,
        help = {
            title = "System Settings Help",
            sections = {
                { heading = "Desktop & Appearance", body = "Customize Light/Dark style, Aqua accents, Retina display scaling, wallpapers, fonts, and keyboard layouts with live persistence to /Settings/desktop.toml." },
                { heading = "Quick Navigation", body = "Use Edit -> Find Settings... (Ctrl+F) to search across all settings, or jump directly to any pane from the Panes menu. Press Alt+Left / Alt+Right for history, or Alt+Up to Show All." },
            },
        },
        standard = {
            preferences = false,
            edit = {
                find = {
                    label = "Find Settings...",
                    shortcut = "Ctrl+F",
                    on_action = function()
                        if active_page ~= "page-home" then
                            navigate_to({ page = "page-home", title = "System Preferences" }, { keep_search = true, keep_focus = true })
                        end
                        ui_focus("settings-search")
                    end,
                },
            },
            view = {
                refresh = function()
                    refresh_sys_info()
                    refresh_active_font_info()
                end,
            },
        },
        menus = {
            {
                id = "panes",
                title = "Panes",
                items = {
                    { id = "home",          label = "Show All",         shortcut = "Alt+Up",    on_action = on_show_all },
                    { id = "nav-back",      label = "Back",             shortcut = "Alt+Left",  on_action = on_nav_back },
                    { id = "nav-fwd",       label = "Forward",          shortcut = "Alt+Right", on_action = on_nav_forward },
                    { separator = true },
                    { id = "desktop",       label = "Desktop",          on_action = on_open_desktop },
                    { id = "notifications", label = "Notifications",    on_action = on_open_notifications },
                    { id = "applications",  label = "Applications",     on_action = on_open_applications },
                    { id = "displays",      label = "Displays",         on_action = on_open_displays },
                    { id = "keyboard",      label = "Keyboard",         on_action = on_open_keyboard },
                    { id = "mouse",         label = "Mouse & Touchpad", on_action = on_open_mouse },
                    { id = "sound",         label = "Sound",            on_action = on_open_sound },
                    { id = "power",         label = "Power",            on_action = on_open_power },
                    { id = "network",       label = "Network",          on_action = on_open_network },
                    { id = "datetime",      label = "Date & Time",      on_action = on_open_datetime },
                    { id = "users",         label = "Users & Accounts", on_action = on_open_users },
                    { id = "system",        label = "System",           on_action = on_open_system },
                },
            },
        },
    })
end
