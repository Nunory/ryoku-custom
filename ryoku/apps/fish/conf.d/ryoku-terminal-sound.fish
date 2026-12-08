# Ryoku custom: terminal startup sound
if status is-interactive; and not set -q SSH_CONNECTION; and not set -q __ryoku_terminal_sound_played
    if set -q WAYLAND_DISPLAY; or set -q DISPLAY
        set -g __ryoku_terminal_sound_played 1
        set -l cfg "$HOME/.config"
        set -q XDG_CONFIG_HOME; and set cfg "$XDG_CONFIG_HOME"
        set -l clip "$cfg/ryoku-terminal/terminal-start.mp3"
        if test -r "$clip"
            if command -q pw-play
                pw-play "$clip" >/dev/null 2>&1 &
                disown
            else if command -q mpv
                mpv --no-video --no-terminal "$clip" >/dev/null 2>&1 &
                disown
            end
        end
    end
end
