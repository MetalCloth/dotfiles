#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# opencode
export PATH=/home/puneet/.opencode/bin:$PATH

# >>> Codex installer >>>
export PATH="/home/puneet/.local/bin:$PATH"
# <<< Codex installer <<<
export PATH=$PATH:$HOME/.maestro/bin

# Added by DevRelay installer
export PATH="$HOME/.devrelay/bin:$PATH"
