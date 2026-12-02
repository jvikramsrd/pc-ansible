#!/usr/bin/env bash
# Fresh PC: installs Ansible + the needed collections, then runs the playbook.
#   ./bootstrap.sh                 run everything enabled for this PC
#   ./bootstrap.sh --check --diff  preview only
#   ./bootstrap.sh --tags fonts    any ansible-playbook options pass through
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

if ! command -v ansible-playbook >/dev/null; then
    . /etc/os-release
    case " $ID ${ID_LIKE:-} " in
        *" fedora "*|*" rhel "*) sudo dnf install -y ansible-core ;;
        *" arch "*)              sudo pacman -S --needed --noconfirm ansible-core ;;
        *" debian "*|*" ubuntu "*) sudo apt-get update && sudo apt-get install -y ansible-core ;;
        *suse*)                  sudo zypper --non-interactive install ansible-core ;;
        *) echo "Install ansible-core yourself (e.g. 'pipx install ansible-core'), then rerun."; exit 1 ;;
    esac
fi
ansible-galaxy collection install -r requirements.yml -p ./collections >/dev/null
exec ansible-playbook site.yml -K "$@"
