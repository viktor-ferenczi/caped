#!/bin/bash
set -euo pipefail
rsync -av . caped@ferenczi.eu:~/bin/
ssh -l caped ferenczi.eu 'chmod +x ~/bin/*.sh'
