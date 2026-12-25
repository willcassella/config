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
set COLOR_HOST brgreen
set COLOR_PWD brwhite
set COLOR_ERROR ff3f3f
set COLOR_GIT_BRANCH brwhite
set COLOR_GIT_NOBRANCH "$COLOR_ERROR"
set COLOR_GIT_UNSTAGED bryellow
set COLOR_GIT_STAGED brgreen
set COLOR_GIT_UNTRACKED brcyan
set COLOR_GIT_UPSTREAM brmagenta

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
