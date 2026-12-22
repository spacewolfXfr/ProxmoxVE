#!/usr/bin/env bash

# Copyright (c) 2021-2026 tteck | community-scripts ORG
# Author: tteck (tteckster)
# License: MIT | https://github.com/community-scripts/ProxmoxVE/raw/main/LICENSE
# Source: https://syncthing.net/

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

setup_deb_based() {
  setup_deb822_repo \
    "syncthing" \
    "https://syncthing.net/release-key.gpg" \
    "https://apt.syncthing.net/" \
    "syncthing" \
    "stable-v2"

  msg_info "Setting up Syncthing"
  $STD apt install -y syncthing

  msg_info "Creating Syncthing User"
  if ! id syncthing >/dev/null 2>&1; then
    useradd --create-home --home-dir /home/syncthing --shell /usr/sbin/nologin syncthing
  fi
  mkdir -p /home/syncthing/.config/systemd/user
  chown -R syncthing:syncthing /home/syncthing
  loginctl enable-linger syncthing
  msg_ok "Created Syncthing User"

  msg_info "Creating Syncthing User Service"
  cat <<'EOF' >/home/syncthing/.config/systemd/user/syncthing.service
[Unit]
Description=Syncthing - Open Source Continuous File Synchronization
After=network.target

[Service]
ExecStart=/usr/bin/syncthing serve --no-browser --no-restart --logflags=0 --home=/home/syncthing/.local/state/syncthing
Restart=on-failure
RestartSec=5
UMask=0022

[Install]
WantedBy=default.target
EOF
  chown syncthing:syncthing /home/syncthing/.config/systemd/user/syncthing.service
  runuser -u syncthing -- env XDG_RUNTIME_DIR="/run/user/$(id -u syncthing)" systemctl --user daemon-reload
  runuser -u syncthing -- env XDG_RUNTIME_DIR="/run/user/$(id -u syncthing)" systemctl --user enable --now syncthing.service
  sleep 5
  sed -i 's/127.0.0.1:8384/0.0.0.0:8384/g' /home/syncthing/.local/state/syncthing/config.xml
  runuser -u syncthing -- env XDG_RUNTIME_DIR="/run/user/$(id -u syncthing)" systemctl --user restart syncthing.service
  msg_ok "Setup Syncthing"
}

setup_alpine() {
  msg_info "Setup Syncthing"
  $STD apk add --no-cache syncthing

  msg_info "Creating Syncthing User"
  if ! id syncthing >/dev/null 2>&1; then
    adduser -D -H -h /var/lib/syncthing -s /sbin/nologin -G users syncthing
  fi
  mkdir -p /var/lib/syncthing/.local/state/syncthing
  chown -R "syncthing:$(id -gn syncthing)" /var/lib/syncthing
  msg_ok "Created Syncthing User"

  msg_info "Creating Syncthing Service"
  cat <<'EOF' >/etc/init.d/syncthing
#!/sbin/openrc-run
description="Syncthing"
command="/usr/bin/syncthing"
command_args="serve --no-browser --no-restart --logflags=0 --home=/var/lib/syncthing/.local/state/syncthing"
command_user="syncthing"
command_background="yes"
pidfile="/run/syncthing.pid"

depend() {
  use net
}
EOF
  chmod +x /etc/init.d/syncthing
  $STD rc-update add syncthing default
  $STD rc-service syncthing start
  sleep 3
  sed -i 's/127.0.0.1:8384/0.0.0.0:8384/g' /var/lib/syncthing/.local/state/syncthing/config.xml
  $STD rc-service syncthing restart
  msg_ok "Setup Syncthing"
}

run_os_setup

motd_ssh
customize
cleanup_lxc
