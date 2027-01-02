#!/usr/bin/env bash

swaylock -f -c 000000 --config ~/.config/mango/swaylock/config &

sleep 1
systemctl suspend
