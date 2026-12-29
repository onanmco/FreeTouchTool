#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
make gesture-record
make verify
