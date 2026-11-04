#!/bin/bash

# Check if the script is run with sudo
if ! [ "$EUID" -ne 0 ]; then
    echo "This script must NOT be run with sudo."
    exit 1
fi

THIS_SCRIPT_LOCATION="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$THIS_SCRIPT_LOCATION"

odin run builder -debug -vet -strict-style

# sudo rm -rf /var/www/html/
# sudo mkdir -p /var/www/html/
# sudo cp -r . /var/www/html/
