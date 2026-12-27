set fish_greeting ''
set fish_prompt_pwd_dir_length 0

bind alt-h backward-word
bind alt-l forward-word

# Hook direnv if it's installed
if type -q direnv
    direnv hook fish | source
end

set COLOR_BORDER brgreen
set COLOR_USER brgreen
set COLOR_PWD brwhite
set COLOR_ERROR ff3f3f
set COLOR_GIT_BRANCH brwhite
set COLOR_GIT_NOBRANCH "$COLOR_ERROR"
set COLOR_GIT_UNSTAGED bryellow
set COLOR_GIT_STAGED brgreen
set COLOR_GIT_UNTRACKED brcyan
set COLOR_GIT_UPSTREAM brmagenta

# Pick a color for a host by hashing its name to a hue. Lightness is fixed (in
# OKLCH, so it's perceptually even across hues) to contrast with the background:
# light text by default, dark text if fish detects a light terminal theme.
function host_color -a name theme
    set -l L 0.78
    set -l C 0.13
    if test "$theme" = light
        set L 0.48
        set C 0.12
    end

    # cksum is POSIX, so every OS agrees on the result
    set -l hash (printf %s "$name" | cksum | string split -f1 ' ')
    set -l a (math "$C * cos($hash % 360 * pi / 180)")
    set -l b (math "$C * sin($hash % 360 * pi / 180)")

    # OKLab -> linear RGB -> sRGB
    set -l l (math "($L + 0.3963377774 * $a + 0.2158037573 * $b) ^ 3")
    set -l m (math "($L - 0.1055613458 * $a - 0.0638541728 * $b) ^ 3")
    set -l s (math "($L - 0.0894841775 * $a - 1.2914855480 * $b) ^ 3")
    for channel in \
        "4.0767416621 * $l - 3.3077115913 * $m + 0.2309699292 * $s" \
        "-1.2684380046 * $l + 2.6097574011 * $m - 0.3413193965 * $s" \
        "-0.0041960863 * $l - 0.7034186147 * $m + 1.7076147010 * $s"
        # The linear part of the sRGB curve only matters near black, so skip it
        set -l value (math "max(0, min(1, $channel))")
        printf %02x (math "round(255 * max(0, 1.055 * $value ^ (1 / 2.4) - 0.055))")
    end
end

function fish_prompt
    # Capture last status
    set -l last_status $status

    # Some containers don't set USER
    set -q USER; or set -g USER (whoami)

    # Set host name/box name
    set -l box_name $hostname
    if set -q CONTAINER_ID
        set box_name "$box_name($CONTAINER_ID)"
    end

    # Only recompute the host color if the name or terminal theme changed
    set -l host_color_key "$box_name $fish_terminal_color_theme"
    if test "$host_color_key" != "$HOST_COLOR_KEY"
        set -g HOST_COLOR_KEY "$host_color_key"
        # Drop the domain, since macOS can add or remove '.local'
        set -g COLOR_HOST (host_color (string replace -r '\.[^(]*' '' -- "$box_name") "$fish_terminal_color_theme")
    end

    # Output a nice little box with username, host, and pwd
    set_color "$COLOR_BORDER"; echo -n '[ '
    set_color "$COLOR_USER"; echo -n "$USER"
    set_color "$COLOR_HOST"; echo -n "@$box_name:"
    set_color "$COLOR_PWD"; echo -n "$(prompt_pwd)"
    set_color "$COLOR_BORDER"; echo -n ' ]'

    # Get the branch and change counts with a single git call
    if type -q git
        set -l git_status (command git --no-optional-locks status --porcelain=v2 --branch \
            --untracked-files=normal 2>/dev/null)
        if test (count $git_status) -gt 0
            set -l git_branch (string replace -fr '^# branch\.head ' '' -- $git_status)
            set -l unstaged_changes (count (string match -r '^(?:[12] .[^.]|u )' -- $git_status))
            set -l staged_changes (count (string match -r '^(?:[12] [^.]|u )' -- $git_status))
            set -l untracked_files (count (string match -r '^\? ' -- $git_status))

            # Output git branch, or HEAD if detached
            set_color "$COLOR_BORDER"; echo -n '['
            if test "$git_branch" = '(detached)'
                set_color "$COLOR_GIT_NOBRANCH"; echo -n HEAD
            else
                set_color "$COLOR_GIT_BRANCH"; echo -n "$git_branch"
            end

            # Output commits behind/ahead of upstream (absent if there's no upstream)
            set -l ahead_behind (string match -rg '^# branch\.ab \+(\d+) -(\d+)$' -- $git_status)
            if test (count $ahead_behind) -eq 2; and test "$ahead_behind" != '0 0'
                set_color "$COLOR_GIT_UPSTREAM"; echo -n " $ahead_behind[2]↓$ahead_behind[1]↑"
            end

            # Output number of unstaged changes, staged changes, and untracked files
            if test "$unstaged_changes" -ne 0
                set_color "$COLOR_GIT_UNSTAGED"; echo -n " ~$unstaged_changes"
            end
            if test "$staged_changes" -ne 0
                set_color "$COLOR_GIT_STAGED"; echo -n " ✔$staged_changes"
            end
            if test "$untracked_files" -ne 0
                set_color "$COLOR_GIT_UNTRACKED"; echo -n " ?$untracked_files"
            end

            set_color "$COLOR_BORDER"; echo -n ']'
        end
    end

    # Print last status if error
    if test "$last_status" -ne 0
        set_color "$COLOR_ERROR"; printf '[%d]' "$last_status"
    end

    # Put command on a new line
    set_color "$COLOR_BORDER"; printf '\n$ '
    set_color normal
end
