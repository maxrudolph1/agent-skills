# Source from ~/.bashrc or ~/.zshrc. Leave scripts and batch jobs alone.
case $- in
  *i*) ;;
  *) return 0 ;;
esac

_agent_skills_prompt() {
  local server=${HOSTNAME:-${HOST:-}} system=${TACC_SYSTEM:-${SLURM_CLUSTER_NAME:-}}
  local label node_type
  if [[ -n ${ZSH_VERSION:-} ]]; then
    label='%m'
  else
    label='\h'
  fi

  # Only Horizon uses these rack numbers to identify GB200 nodes.
  if [[ $system == horizon || $server == *.horizon.tacc.utexas.edu ]]; then
    local node=${server%%.*}
    if [[ $node =~ ^(login|submit)[0-9]*$ ]]; then
      node_type=submit
    elif [[ $node =~ ^c(10[1-9]|11[0-9]|12[0-8])-[0-9]{3}$ ]]; then
      node_type=GPU
    elif [[ $node =~ ^[ci][0-9]{3}-[0-9]{3}$ ]]; then
      node_type=CPU
    else
      node_type=unknown
    fi
    if [[ $node_type == GPU ]]; then
      label='horizon [gb200]'
    else
      label="horizon[${node_type}:$label]"
    fi
  elif [[ $system == ls6 || $system == lonestar6 || $server == *.ls6.tacc.utexas.edu ]]; then
    label="ls6[$label]"
  fi

  if [[ -n ${ZSH_VERSION:-} ]]; then
    if [[ ${TERM:-dumb} == dumb ]]; then
      PS1="$label %~ %# "
    else
      PS1="%B%F{cyan}$label%f%b %B%F{yellow}%~%f%b %B%F{green}%#%f%b "
    fi
  elif [[ ${TERM:-dumb} == dumb ]]; then
    PS1="$label "'\w \$ '
  else
    PS1='\[\e[1;36m\]'"$label"'\[\e[0m\] \[\e[1;33m\]\w\[\e[0m\] \[\e[1;32m\]\$\[\e[0m\] '
  fi
}
_agent_skills_prompt
unset -f _agent_skills_prompt

# Navigation and listings
alias cdc='cd "${CODE:-${STOCKYARD:-$HOME}/code}"'
alias cds='cd "${SCRATCH:?Set SCRATCH on this server}"'
alias cdw='cd "${WORK:?Set WORK on this server}"'
alias cs='cd "/scratch/cluster/$USER"'
alias cdd='cd "/datastor1/$USER"'
alias cb='cd -'
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias lll='ls -lt'
alias sosi='du -ahd 1 | sort -h'

# Environments and tools
alias ca='conda deactivate; conda activate'
alias cod='conda deactivate'
alias py='python'
alias svenv='source .venv/bin/activate'
alias vz='vim ~/.zshrc'
alias sz='source ~/.zshrc'
alias tb=' tensorboard --port 8080 --logdir . --samples_per_plugin images=1000'
alias jn='jupyter-notebook --port 8080'
alias cdsp='claude --dangerously-skip-permissions'

# Sessions and monitoring
alias tm='tmux a -t'
alias tk='tmux kill-session -t'
alias ks='tmux kill-session'
alias tl='tmux ls'
alias ht='htop'
alias ns='watch -n0.1 nvidia-smi'
alias m='watch -n .1 free -htg'
alias tdev='bash ~/dev_session.sh'
alias smr='squeue -u "$USER"'
alias smc='watch -n 1 squeue -u "$USER"'
alias sme='squeue --start --me'

# Lonestar6 uses different queues and keeps projects in documents.
if [[ ${TACC_SYSTEM:-} == ls6 || ${SLURM_CLUSTER_NAME:-} == lonestar6 ||
      ${HOSTNAME:-${HOST:-}} == *.ls6.tacc.utexas.edu ]]; then
  export CODE="${CODE:-$HOME/documents}"
  if [[ -n ${STOCKYARD:-} ]]; then
    export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$STOCKYARD/ls6/cache}"
    export HF_HOME="${HF_HOME:-$STOCKYARD/cache/huggingface}"
  fi
  if [[ -n ${SCRATCH:-} ]]; then
    export WANDB_DIR="${WANDB_DIR:-$SCRATCH/wandb}"
  fi

  alias cs='cds'
  alias cw='cdw'
  alias cdd='cd "$HOME/documents"'
  alias disi='du -sh'
  alias egpu='echo "$CUDA_VISIBLE_DEVICES"'
  alias vb='vim ~/.bashrc'
  alias sb='source ~/.bashrc'
  if command -v idev >/dev/null 2>&1; then
    alias dev='idev -N 1 -n 1 -p gpu-a100-dev -t 2:00:00'
    alias a100s='idev -N 1 -p gpu-a100-small -t 48:00:00'
    alias a100f='idev -N 1 -p gpu-a100 -t 48:00:00'
    alias normal='idev -N 1 -p normal -t 48:00:00'
  fi
elif command -v idev >/dev/null 2>&1; then
  alias gpu='idev -N 1 -n 1 -p gh-dev -t 00:30:00'
  alias gh='idev -N 1 -n 40 -p gh -t 48:00:00 -E'
  alias gh2='idev -N 1 -n 40 -p gh -t 2:00:00 -E'
  alias ghdev='idev -N 1 -p gh-dev -m 120 -E'
  alias ghdev4='idev -N 4 -p gh-dev -m 120 -E'
  alias gb='idev -N 1 -n 80 -p gpu -t 48:00:00'
  alias gbdev='idev -N 1 -n 80 -p gpu-dev -t 2:00:00'
  alias gg2='idev -N 1 -n 80 -p gg -t 2:00:00 -E'
  alias debug='idev -N 1 -n 40 -p debug -t 12:00:00'
fi
