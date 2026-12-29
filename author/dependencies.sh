#!/bin/sh
# Installs all that the cpanfile of the current directory requires, and the modules given as arguments, outside the checkout
set -eu
directory=$RUNNER_TEMP/dependencies
mkdir -p "$directory"
# caravan install is for a project: it leaves out the phases configure and build, which Build.PL and ./Build need, and takes
# versions that work with every Perl that the cpanfile allows, not only with this one
{
  sed -E -e "s/^on ['\"]?(configure|build)['\"]?/on 'develop'/" -e "/^requires ['\"]?perl['\"]?/d" cpanfile
  echo ";"
  echo "requires 'perl', \"\$]\";"
  for module; do echo "requires '$module';"; done
} > "$directory/cpanfile"

cd "$directory"
caravan install --local --with-test --with-develop
echo "$directory/local/bin" >> "$GITHUB_PATH"
echo "PERL5LIB=$directory/local/lib/perl5" >> "$GITHUB_ENV"
