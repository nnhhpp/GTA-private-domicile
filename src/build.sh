#!/bin/bash
# Builds private_domicile_rest.asi with Zig. Usage: build.sh <zig.exe> <VISE source root> <output folder>
set -e
cd "$(dirname "$0")"
"$1" cc -target x86_64-windows-gnu -shared -O2 -Wall -Wextra -I "$2/sdk/include" private_domicile_rest.c -o "$3/private_domicile_rest.asi"
