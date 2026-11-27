-- ==============================================================================
-- MARATHON Tactical — Window & Layer Rules (Hyprland Lua API)
-- ==============================================================================
-- Verify installed syntax on CachyOS with `hyprctl version` (`NOT RUN — requires CachyOS`).

-- Keep modal and floating child dialogs on-screen cleanly
hl.config({
    misc = {
        new_float_force_onscreen = true,
    },
    general = {
        modal_parent_blocking = true,
    },
})

-- Native modal / transient child windows spawned by parent apps float centered
hl.window_rule({
    name = "marathon-float-modal",
    match = {
        modal = true,
    },
    float = true,
    center = true,
})

-- Utility & authentication dialogs float centered cleanly
hl.window_rule({
    name = "marathon-float-utilities",
    match = {
        class = "^(pavucontrol|org\\.pulseaudio\\.pavucontrol|nm-connection-editor|blueman-manager|polkit-gnome-authentication-agent-1|org\\.kde\\.polkit-kde-authentication-agent-1|hyprpolkitagent|lxqt-policykit-agent|gcr-prompter|pinentry-.*)$",
    },
    float = true,
    center = true,
})

-- File picker / Wayland portals & CLI dialog helpers
hl.window_rule({
    name = "marathon-float-portals",
    match = {
        class = "^(xdg-desktop-portal-gtk|xdg-desktop-portal-kde|xdg-desktop-portal-hyprland|org\\.kde\\.kdialog|kdialog|zenity|yad|org\\.gnome\\.Shell\\.PortalHelper)$",
    },
    float = true,
    center = true,
})

-- System monitors / TUI popouts
hl.window_rule({
    name = "marathon-float-tui-tools",
    match = {
        title = "^(marathon-btop|marathon-yazi)$",
    },
    float = true,
    center = true,
    size = "1120 720",
})

-- Image viewer & screenshot annotation float centered cleanly
hl.window_rule({
    name = "marathon-float-viewers",
    match = {
        class = "^(imv|com\\.gabm\\.satty|satty)$",
    },
    float = true,
    center = true,
})

-- Common dialog titles (EN + RU) spawned by parent applications
hl.window_rule({
    name = "marathon-float-dialogs",
    match = {
        title = "^(Open( File| Folder)?|Save( File| As)?|Select( File| Folder)?|Choose( File| Folder)?|Export|Import|Confirm|Confirmation|Preferences|Settings|Properties|About|File Upload|Enter name of file to save to.*|Authentication Required|Открыть.*|Открытие.*|Сохранить.*|Сохранение.*|Выбор .*|Выберите .*|Свойства.*|Настройки.*|Параметры.*|Подтверждение.*|О программе.*|Требуется аутентификация.*)$",
    },
    float = true,
    center = true,
})

-- Browser extension / sign-in / info popouts & Steam/Discord child windows
hl.window_rule({
    name = "marathon-float-app-popups",
    match = {
        title = "^(Extension:.*|Sign in.*|Library|Page Info.*|Friends List|Steam Settings|Discord Updater)$",
    },
    float = true,
    center = true,
})

-- Picture-in-Picture overlays stay floating & pinned
hl.window_rule({
    name = "marathon-pip",
    match = {
        title = "^(Picture-in-Picture|Picture in picture)$",
    },
    float = true,
    pin = true,
})

-- Prevent idle sleep while fullscreen video/game window is active
hl.window_rule({
    name = "marathon-fullscreen-idleinhibit",
    match = {
        fullscreen = true,
    },
    idle_inhibit = "focus",
})

-- Keep windows inside the tiled layout and keep Top HUD / sibling windows visible:
-- suppress client-requested auto-maximize for all apps (manual Super+Shift+F still works)
hl.window_rule({
    name = "marathon-suppress-auto-maximize",
    match = {
        class = ".*",
    },
    suppress_event = "maximize",
})

-- Terminals and file managers never self-promote into fullscreen over HUD/windows (manual Super+F still works)
hl.window_rule({
    name = "marathon-terminal-suppress-fullscreen",
    match = {
        class = "^(kitty|com\\.mitchellh\\.ghostty|ghostty|Alacritty|org\\.codeberg\\.dnkl\\.foot|foot|org\\.kde\\.dolphin|dolphin)$",
    },
    suppress_event = "maximize fullscreen",
})

-- Quickshell layer surfaces: disable compositor fade/blur so QML PanelReveal renders crisply
hl.layer_rule({
    name = "marathon-shell-layers",
    match = {
        namespace = "^marathon-(hud|launcher|control-center|notifications|toasts|session|osd|settings|clipboard|capture|sysmon|calendar|cheatsheet|switcher|backdrop)$",
    },
    no_anim = true,
    blur = false,
})

