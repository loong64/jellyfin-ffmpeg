#!/bin/bash
set -euo pipefail

swapfile=$(sudo mktemp /ffmpeg-swap.XXXXXX)
sudo fallocate -l 16G "$swapfile"
sudo mkswap "$swapfile"
sudo swapon "$swapfile"
free -h
swapon --show
