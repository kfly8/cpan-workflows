#!/bin/sh
# Installs all that the cpanfile of the current directory requires, and the modules given as arguments, outside the checkout
set -eu
directory=$RUNNER_TEMP/dependencies
mkdir -p "$directory"
# Caravan leaves out the phases configure and build, which Build.PL and ./Build need
sed -E "s/^on ['\"]?(configure|build)['\"]?/on 'develop'/" cpanfile > "$directory/cpanfile"
for module; do echo "requires '$module';" >> "$directory/cpanfile"; done

cd "$directory"
caravan install --local --with-test --with-develop
echo "$directory/local/bin" >> "$GITHUB_PATH"
echo "PERL5LIB=$directory/local/lib/perl5" >> "$GITHUB_ENV"
