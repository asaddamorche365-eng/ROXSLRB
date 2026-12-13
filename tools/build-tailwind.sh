#!/bin/sh
# Rebuilds worker/public/vendor/tailwind.css from the classes used in worker/public/index.html.
# Run after you add new Tailwind classes to the game page:  sh tools/build-tailwind.sh
set -e
T=$(mktemp -d); cd "$T"; npm init -y >/dev/null; npm i tailwindcss@3.4.17 --no-audit --no-fund >/dev/null
printf '@tailwind base;\n@tailwind components;\n@tailwind utilities;\n' > in.css
cd - >/dev/null
"$T/node_modules/.bin/tailwindcss" -i "$T/in.css" -o worker/public/vendor/tailwind.css --content worker/public/index.html --minify
ls -la worker/public/vendor/tailwind.css
