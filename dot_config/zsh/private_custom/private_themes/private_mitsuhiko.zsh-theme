setopt prompt_subst

export LSCOLORS=ExGxFxDxCxHxHxCbCeEbEb

ZSH_THEME_GIT_PROMPT_PREFIX=" on %{$fg[blue]%}git%{$reset_color%}:"
ZSH_THEME_GIT_PROMPT_SUFFIX="%{$reset_color%}"
ZSH_THEME_GIT_PROMPT_DIRTY="%{$fg[green]%}+"
ZSH_THEME_GIT_PROMPT_BRANCH=""
ZSH_THEME_GIT_PROMPT_SEPARATOR=""
ZSH_THEME_GIT_PROMPT_CLEAN=""
ZSH_THEME_GIT_PROMPT_UNTRACKED="%{$fg[green]?%G%}"
ZSH_THEME_GIT_PROMPT_CHANGED="%{$fg[cyan]%}%{+%G%}"

ZSH_THEME_HG_PROMPT_PREFIX=" on %{$fg[blue]%}hg%{$reset_color%}:"
ZSH_THEME_HG_PROMPT_SUFFIX="%{$reset_color%}"
ZSH_THEME_HG_PROMPT_DIRTY="%{$fg[green]%}+"

ZSH_THEME_VIRTUALENV_PREFIX=" workon %{$fg[red]%}"
ZSH_THEME_VIRTUALENV_SUFFIX="%{$reset_color%}"

ZSH_THEME_MULTIRUST_PREFIX=" rust %{$fg[magenta]%}"
ZSH_THEME_MULTIRUST_SUFFIX="%{$reset_color%}"

ZSH_THEME_PLANEINFO_TEMPLATE=" aboard %{$fg[cyan]%}:orig_airport%{$reset_color%}-%{$fg[yellow]%}:dst_airport%{$reset_color%} on %{$fg[magenta]%}:flight_number%{$reset_color%} eta %{$fg[green]%}T-:eta%{$reset_color%}%{$fg[red]%}:not_online_marker%{$reset_color%}"
ZSH_THEME_TRAININFO_TEMPLATE=" aboard %{$fg[magenta]%}:train_number%{$reset_color%} to %{$fg[cyan]%}:dst_station%{$reset_color%} eta %{$fg[green]%}T-:eta%{$reset_color%}%{$fg[red]%}:not_online_marker%{$reset_color%}"
ZSH_THEME_IDASEN_PROMPT_TEMPLATE=" %{$fg[red]%}%(sittingWarning)s%{$reset_color%}%{$fg[cyan]%}%(standingHint)s%{$reset_color%}"

# If iTerm is detected these themes are used for regular windows
# and ssh respectively
MITSUHIKO_ITERM_NORMAL_PROFILE='Fancy'
MITSUHIKO_ITERM_SSH_PROFILE='FancySSH'

# This is the basic prompt that is always printed.  It will be
# enclosed to make it newline.
_MITSUHIKO_PROMPT='%{$fg[magenta]%}%n%{$reset_color%} at %{$fg[yellow]%}%m%{$reset_color%} in %{$fg[green]%}%~%{$reset_color%}%'

# On iTerm we switch terminals for SSH if we have it.  This switches to
# the SSH profile and back when ssh is run from the terminal.
if [[ "$TERM_PROGRAM" == iTerm.app ]]; then
  function ssh() {
    echo -n -e $'\033]50;SetProfile='$MITSUHIKO_ITERM_SSH_PROFILE'\a'
    command ssh "$@"
    echo -n -e $'\033]50;SetProfile='$MITSUHIKO_ITERM_NORMAL_PROFILE'\a'
  }
fi

# This is the base prompt that is rendered sync.  It should be
# fast to render as a result.  The extra whitespace before the
# newline is necessary to avoid some rendering bugs.
PROMPT=$'\n'$_MITSUHIKO_PROMPT$' \n$ '
RPROMPT=''

# The pid of the async prompt process and the communication file
_MITSUHIKO_ASYNC_PROMPT=0
_MITSUHIKO_ASYNC_PROMPT_FN="/tmp/.zsh_tmp_prompt_$$"

# The git part of the prompt is cached in this file.  It is only
# recomputed after a cd, a git command or lazygit.
_MITSUHIKO_GIT_CACHE_FN="/tmp/.zsh_tmp_git_prompt_$$"
_MITSUHIKO_GIT_PWD=""
_MITSUHIKO_GIT_DIRTY=1

# conda config --set changeps1 false
# Remove the default git var update from chpwd and precmd to speed
# up the shell prompt.  We will do the precmd_update_git_vars in
# the async prompt instead
chpwd_functions=("${(@)chpwd_functions:#chpwd_update_git_vars}")
precmd_functions=("${(@)precmd_functions:#precmd_update_git_vars}")

# This here implements the async handling of the prompt.  It
# runs the expensive git parts in a subprocess and passes the
# information back via tempfile.
function _mitsuhiko_precmd() {
  _mitsuhiko_rv=$?

  [[ -n $__EXECUTED_GIT_COMMAND ]] && _MITSUHIKO_GIT_DIRTY=1
  unset __EXECUTED_GIT_COMMAND
  _MITSUHIKO_GIT_REFRESH=""
  if [[ -n $_MITSUHIKO_GIT_DIRTY || $PWD != $_MITSUHIKO_GIT_PWD || ! -f $_MITSUHIKO_GIT_CACHE_FN ]]; then
    _MITSUHIKO_GIT_REFRESH=1
  fi

  function async_prompt() {
    # Run the git var update here instead of in the parent
    if [[ -n $_MITSUHIKO_GIT_REFRESH ]]; then
      git_super_status > $_MITSUHIKO_GIT_CACHE_FN.tmp && mv $_MITSUHIKO_GIT_CACHE_FN.tmp $_MITSUHIKO_GIT_CACHE_FN
    fi

    echo -n $'\n'$_MITSUHIKO_PROMPT$' '$(<$_MITSUHIKO_GIT_CACHE_FN)$(hg_prompt_info)$(virtualenv_prompt_info)$(multirust_prompt_info)$(transportstatus_prompt_info) > $_MITSUHIKO_ASYNC_PROMPT_FN
    if [[ x$_mitsuhiko_rv != x0 ]]; then
      echo -n " exited %{$fg[red]%}$_mitsuhiko_rv%{$reset_color%}" >> $_MITSUHIKO_ASYNC_PROMPT_FN
    fi
    echo -n $' \n$ ' >> $_MITSUHIKO_ASYNC_PROMPT_FN

    # signal parent
    kill -s USR1 $$
  }

  # If we still have a prompt async process we kill it to make sure
  # we do not backlog with useless prompt things.  This also makes
  # sure that we do not have prompts interleave in the tempfile.
  if [[ "${_MITSUHIKO_ASYNC_PROMPT}" != 0 ]]; then
    kill -s HUP $_MITSUHIKO_ASYNC_PROMPT >/dev/null 2>&1 || :
  fi

  # start background computation
  async_prompt &!
  _MITSUHIKO_ASYNC_PROMPT=$!
}

# This is the trap for the signal that updates our prompt and
# redraws it.  We intentionally do not delete the tempfile here
# so that we can reuse the last prompt for successive commands
function _mitsuhiko_trapusr1() {
  PROMPT="$(cat $_MITSUHIKO_ASYNC_PROMPT_FN)"
  _MITSUHIKO_ASYNC_PROMPT=0
  # Only mark the git cache fresh once a refresh has finished.
  if [[ -n $_MITSUHIKO_GIT_REFRESH ]]; then
    _MITSUHIKO_GIT_PWD=$PWD
    _MITSUHIKO_GIT_DIRTY=""
  fi
  zle && zle reset-prompt
}

# lazygit changes the repo without a git command at the prompt.
function _mitsuhiko_preexec() {
  [[ $2 == lazygit* ]] && _MITSUHIKO_GIT_DIRTY=1
}

# Make sure we clean up our tempfiles on exit
function _mitsuhiko_zshexit() {
  rm -f $_MITSUHIKO_ASYNC_PROMPT_FN $_MITSUHIKO_GIT_CACHE_FN
}

# Hook our precmd, preexec and zshexit functions and USR1 trap
precmd_functions+=(_mitsuhiko_precmd)
preexec_functions+=(_mitsuhiko_preexec)
zshexit_functions+=(_mitsuhiko_zshexit)
trap '_mitsuhiko_trapusr1' USR1
