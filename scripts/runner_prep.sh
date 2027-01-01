#!/usr/bin/env bash
set -euo pipefail

if [[ "${LTO_MODE:-thin}" == "full" ]]; then
  sudo rm -rf /usr/local/lib/android /opt/hostedtoolcache/CodeQL
  df -h /
  if sudo swapon --show=NAME --noheadings | grep -Fxq /swapfile_lto; then
    sudo swapoff /swapfile_lto
  fi
  sudo rm -f /swapfile_lto
  sudo fallocate -l 16G /swapfile_lto
  sudo chmod 600 /swapfile_lto
  sudo mkswap /swapfile_lto
  sudo swapon /swapfile_lto
  free -h
fi
