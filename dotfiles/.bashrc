# Interactive shell: aliases and prompt.

[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias pacup='sudo pacman -Syu'
alias pacrm='sudo pacman -Rns'
alias pacorph='sudo pacman -Rns $(pacman -Qtdq)'
#alias dot='/usr/bin/git --git-dir=$HOME/.dotfiles/ --work-tree=$HOME'

#~ PS1='[\u@\h \W]\$ '
#~ PS1='\[\e[2m\]\A\[\e[0m\] \[\e[3m\]\W\[\e[0m\] > '
PS1='\[\e[3m\]\W\[\e[0m\] > '
