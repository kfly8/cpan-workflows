#!/bin/sh
# Builds the module in the current directory, whichever module_maker it has in minil.toml
set -eu
if [ -f Build.PL ]; then
  perl Build.PL
  ./Build
else
  perl Makefile.PL
  make
fi
