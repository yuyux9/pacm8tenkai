#!/usr/bin/env bash
#
# pacm8tenkai — Packmate (traffic analyzer) deploy script
# by yuyu from 893crew
#
# Bash-only features are used below ([[ ]], &>, pipefail), so if this script was
# started by a POSIX shell (sh/dash/busybox) re-exec it under bash instead of
# dying on the first bashism.
if [ -z "${BASH_VERSION:-}" ]; then
    if [ -f "${0:-}" ] && command -v bash >/dev/null 2>&1; then
        exec bash "$0" "$@"
    fi
    echo "pacm8installer.sh: bash is required - run it with: bash pacm8installer.sh" >&2
    exit 1
fi
set -euo pipefail

#~WELCOME MESSAGE~
cat << "EOF"
                                                                             s                                   ..                     .    
                                                           u+=~~~+u.        :8                             < .z@8"`                    @88>  
 .d``                                  ..    .     :     z8F      `8N.     .88                  u.    u.    !@88E                      %8P   
 @8Ne.   .u         u           .    .888: x888  x888.  d88L       98E    :888ooo      .u     x@88k u@88c.  '888E   u          u        .    
 %8888:u@88N     us888u.   .udR88N  ~`8888~'888X`?888f` 98888bu.. .@*   -*8888888   ud8888.  ^"8888""8888"   888E u@8NL     us888u.   .@88u  
  `888I  888. .@88 "8888" <888'888k   X888  888X '888>  "88888888NNu.     8888    :888'8888.   8888  888R    888E`"88*"  .@88 "8888" ''888E` 
   888I  888I 9888  9888  9888 'Y"    X888  888X '888>   "*8888888888i    8888    d888 '88%"   8888  888R    888E .dN.   9888  9888    888E  
   888I  888I 9888  9888  9888        X888  888X '888>   .zf""*8888888L   8888    8888.+"      8888  888R    888E~8888   9888  9888    888E  
  uW888L  888' 9888  9888  9888        X888  888X '888>  d8F      ^%888E  .8888Lu= 8888L        8888  888R    888E '888&  9888  9888    888E  
 '*88888Nu88P  9888  9888  ?8888u../  "*88%""*88" '888!` 88>        `88~  ^%888*   '8888c. .+  "*88*" 8888"   888E  9888. 9888  9888    888&  
~ '88888F`    "888*""888"  "8888P'     `~    "    `"`   '%N.       d*"     'Y"     "88888%      ""   'Y"   '"888*" 4888" "888*""888"   R888" 
   888 ^       ^Y"   ^Y'     "P'                           ^"====="`                 "YP'                     ""    ""    ^Y"   ^Y'     ""    
   *8E                                                                                                                                       
   '8>                                                                                                                                       
    "                                                                                                                                        
                                                                      [yuyu]
                                                                    [893crew~]

EOF

#~HELPERS~
log_ok()   { gum style --foreground 2 "$@"; }
log_warn() { gum style --foreground 3 "$@"; }
log_err()  { gum style --foreground 1 "$@"; }

#~RANDOM PASSWORD~ (pipefail-safe)
gen_password() {
    local length="${1:-32}"
    set +o pipefail
    LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c "$length"
    set -o pipefail
    echo
}

apt_install() {
    gum spin --spinner dot --title "Installing $*" -- sudo apt-get install -y "$@"
}

#~OS CHECK~
APT_OS=false
if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
else
    ID="unknown"
fi
case "${ID:-unknown}" in
    ubuntu|debian|kali|linuxmint|pop|raspbian) APT_OS=true ;;
    *) APT_OS=false ;;
esac

#~MAKE SURE WE HAVE A DOWNLOADER~ (needed for the gum install)
if ! command -v curl &> /dev/null && ! command -v wget &> /dev/null; then
    sudo apt-get update && sudo apt-get install -y curl wget
fi

#~INSTALL GUM~
echo " "
if ! command -v gum &> /dev/null; then
    echo "gum not found, installing gum..."
    if [ "${APT_OS}" = true ]; then
        sudo mkdir -p /etc/apt/keyrings
        curl -fsSL https://repo.charm.sh/apt/gpg.key | sudo gpg --dearmor --yes -o /etc/apt/keyrings/charm.gpg
        echo "deb [signed-by=/etc/apt/keyrings/charm.gpg] https://repo.charm.sh/apt/ * *" | sudo tee /etc/apt/sources.list.d/charm.list
        sudo apt-get update && sudo apt-get install -y gum
    else
        # static binary fallback for non-apt distros
        GUM_VERSION="v0.14.5"
        case "$(uname -m)" in
            x86_64)      GUM_ARCH="x86_64" ;;
            aarch64|arm64) GUM_ARCH="arm64" ;;
            *) echo "Unsupported architecture for the gum binary. Install gum manually: https://github.com/charmbracelet/gum#installation"; exit 1 ;;
        esac
        curl -fsSL "https://github.com/charmbracelet/gum/releases/download/${GUM_VERSION}/gum_0.14.5_linux_${GUM_ARCH}.tar.gz" \
            | sudo tar -xzf - -C /usr/local/bin gum
    fi
    if ! command -v gum &> /dev/null; then
        gum style --foreground 1 "Failed to install gum. Please install it manually."
        exit 1
    fi
    gum style --foreground 2 "gum installed successfully."
fi

[ "${APT_OS}" = true ] || log_warn "Non apt-based OS detected (${ID}). Auto-install of git/docker may fail — install them manually if needed."

#~CHECK IF YOU ARE CONNECTED TO THE WORLD~
echo " "
ONLINE=false
for host in https://github.com https://gitlab.com https://deb.debian.org; do
    if curl -fsS --max-time 5 -o /dev/null "$host" 2>/dev/null || wget -q --spider --timeout=5 "$host" 2>/dev/null; then
        ONLINE=true
        break
    fi
done
if [ "${ONLINE}" = true ]; then
    gum style --foreground 2 --bold --margin "1" "Ok, you are online, let's begin."
else
    gum style --foreground 1 --bold --margin "1" "Seems like you are offline, I cannot reach github.com/gitlab.com/deb.debian.org."
    if ! gum confirm "Continue anyway? (only makes sense if everything is already installed)"; then
        gum style --foreground 1 "User declined. Exiting..."
        exit 1
    fi
fi

#~USER AGREEDMENT~
echo " "
if ! gum confirm "This script will install, set, and deploy Packmate. Do you want to continue?"; then
    gum style --foreground 1 "User declined. Exiting..."
    exit 1
fi
echo " "

#~INSTALLING PACKMATE N CHECKING FOR GIT~
echo " "
if ! command -v git &> /dev/null; then
    apt_install git
    gum style --foreground 2 "Git successfully installed!"
else
    gum style --foreground 2 "Git is already installed!"
fi

#~CHOOSE UI VARIANT~
echo " "
UI_VARIANT=$(gum choose --header "Choose the Packmate UI:" \
    "Packmate Classic (original UI)" \
    "Packmate Spider (black/blue UI, exploit forge)") \
    || { gum style --foreground 1 "Selection canceled. Exiting..."; exit 1; }

if [[ "$UI_VARIANT" == *Spider* ]]; then
    PACKMATE_BRANCH="packmate-spider"
    gum style --foreground 6 "Spider it is. Spider UI selected."
else
    PACKMATE_BRANCH="master"
    gum style --foreground 6 "Classic UI selected."
fi

#~CLONING PACKMATE~ (idempotent: re-runs update instead of failing)
echo " "
if [ -d Packmate/.git ]; then
    if gum confirm "Packmate is already cloned here. Switch it to '${PACKMATE_BRANCH}' and update?"; then
        (cd Packmate && git fetch origin \
            && git checkout "$PACKMATE_BRANCH" \
            && git pull --ff-only \
            && git submodule update --init --recursive) \
            || gum style --foreground 3 "Could not update Packmate, continuing with the local copy."
    fi
elif gum confirm "Git is ready. Do you want to clone Packmate (${PACKMATE_BRANCH})?"; then
    git clone --recurse-submodules --branch "$PACKMATE_BRANCH" https://gitlab.com/yuyux9/Packmate.git
    gum style --foreground 2 "Packmate repository cloned successfully! Next we gonna setup it!"
else
    gum style --foreground 1 "What do you want from me then, kutabare..."
    exit 1
fi
cd Packmate || { gum style --foreground 1 "Packmate directory not found. Exiting..."; exit 1; }

#~SETTING UP PACKMATE~ (note: compose reads PACKMATE_* variables — names matter!)
echo " "
if gum confirm "Ready to setup your packmate?"; then
    while true; do
        ip=$(gum input --placeholder 'Tell me IP of your game network:')
        if [[ "$ip" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] \
           && (( 10#${BASH_REMATCH[1]} <= 255 && 10#${BASH_REMATCH[2]} <= 255 \
                 && 10#${BASH_REMATCH[3]} <= 255 && 10#${BASH_REMATCH[4]} <= 255 )); then
            break
        fi
        gum style --foreground 1 "That doesn't look like a valid IP, try again."
    done

    while true; do
        uname=$(gum input --placeholder 'What username do you want:')
        [ -n "$uname" ] && break
        gum style --foreground 1 "Username cannot be empty."
    done

    while true; do
        pass=$(gum input --password --placeholder 'What password do you want:')
        [ -n "$pass" ] && break
        gum style --foreground 1 "Password cannot be empty."
    done

    while true; do
        interface=$(gum input --placeholder 'Now tell me the name of your game interface:')
        [ -n "$interface" ] && break
        gum style --foreground 1 "Interface cannot be empty."
    done

    while true; do
        pport=$(gum input --placeholder 'In the end of Q/A I need you to tell me your desired port:')
        if [[ "$pport" =~ ^[0-9]+$ ]] && (( 10#$pport >= 1 && 10#$pport <= 65535 )); then
            break
        fi
        gum style --foreground 1 "Port must be a number between 1 and 65535, try again."
    done

    dbpass=$(gen_password 32)

    cat > .env <<EOF
PACKMATE_LOCAL_IP=${ip}
PACKMATE_WEB_LOGIN=${uname}
PACKMATE_WEB_PASSWORD=${pass}
PACKMATE_MODE=LIVE
PACKMATE_OLD_STREAMS_CLEANUP_ENABLED=true
PACKMATE_OLD_STREAMS_CLEANUP_INTERVAL=5
PACKMATE_OLD_STREAMS_CLEANUP_THRESHOLD=240
PACKMATE_DB_PASSWORD=${dbpass}
PACKMATE_INTERFACE=${interface}
EOF
    chmod 600 .env

    # Web port lives inside docker/Dockerfile_app (--server.port).
    # Anchor the sed so re-running the installer with a new port actually works.
    sed -i -E "s/--server\.port=[0-9]+/--server.port=${pport}/" docker/Dockerfile_app

    gum style --foreground 2 "Uuh, well, that's it, done."
else
    gum style --foreground 1 "Configuration process aborted."
    exit 1
fi

#~DEPLOYING PACKMATE~
echo " "
if ! command -v docker &> /dev/null; then
    apt_install docker.io || apt_install docker
    gum style --foreground 2 "Docker successfully installed!"
else
    gum style --foreground 2 "Docker is already installed!"
fi

if docker compose version &> /dev/null; then
    gum style --foreground 2 "Docker Compose (plugin) is already installed!"
elif command -v docker-compose &> /dev/null; then
    gum style --foreground 2 "Docker Compose is already installed!"
else
    apt_install docker-compose-v2 || apt_install docker-compose
    docker compose version &> /dev/null || command -v docker-compose &> /dev/null \
        || { gum style --foreground 1 "Failed to install Docker Compose. Please install it manually."; exit 1; }
    gum style --foreground 2 "Docker Compose successfully installed!"
fi

echo " "
if gum confirm "Finally, do you want to deploy your packmate?"; then
    if docker compose version &> /dev/null; then
        sudo docker compose up --build -d
    else
        sudo docker-compose up --build -d
    fi
    if sudo docker ps --format '{{.Names}}' 2>/dev/null | grep -q '^packmate-'; then
        gum style --foreground 2 --border double --border-foreground 3 --margin "1" --padding "1" \
        "PACKMATE IS RUNNING ON - http://${ip}:${pport} & PACKMATE CREDENTIALS - ${uname}//${pass}"
    else
        gum style --foreground 1 "Deploy finished, but packmate containers don't seem to be running. Check: docker compose ps"
    fi
else
    gum style --foreground 1 "Deployment canceled by looser."
fi

echo " "
echo "

⣿⣿⡆⠀⠀⢸⣷⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀ ⢸⣿⡇  ⣾⣿⡆⠀
⣿⣿⡇⠀⠀⢸⣿⢰⣿⡆⠀⣾⣿⡆⠀⣾⣷⣿⣿⡇⠀ ⣿⣿⡇⠀
⣿⣿⡇⠀⠀⢸⣿⠘⣿⣿⣤⣿⣿⣿⣤⣿⡇⢻⣿⡇⠀⠀⣿⣿⡇⠀
⣿⣿⡇⠀⠀⢸⡿⠀⢹⣿⣿⣿⣿⣿⣿⣿⠁⢸⣿⣇⠀⢀⣿⣿⠇⠀
⠙⢿⣷⣶⣶⡿⠁⠀⠈⣿⣿⠟⠀⣿⣿⠇⠀⠈⠻⣿⣶⣾⡿⠋
                          "
gum style --foreground 6 --bold --align center "Thanks for using me, take care and good luck ^v^"
gum style --foreground 6 --bold --align center "by yuyu from 893crew"
