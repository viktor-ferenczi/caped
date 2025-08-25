#!/bin/bash
TODAY=$(date '+%Y-%m-%d')
tail -f "$HOME/log/$TODAY.jsonl"
