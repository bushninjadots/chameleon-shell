#!/usr/bin/env bash
# drives-query — JSON inventory of block devices for DriveService.qml.
set -euo pipefail
lsblk -J -b -o NAME,PATH,LABEL,FSTYPE,SIZE,MOUNTPOINT,RM,HOTPLUG,TRAN,MODEL,TYPE 2>/dev/null || echo '{"blockdevices":[]}'
