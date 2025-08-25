#!/bin/bash
rsync -av *.py caped@ferenczi.eu:~/server/
ssh -l caped ferenczi.eu 'bash ~/bin/restart.sh'
