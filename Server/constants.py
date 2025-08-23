import os
import re


MAX_PLAYER_NAME_LEN = 20

CAPED_PORT = int(os.environ['CAPED_PORT'])
DATA_DIR = os.environ['CAPED_DATA_DIR']

PLAYERS_DIR = os.path.join(DATA_DIR, 'players')
PROGRAMS_DIR = os.path.join(DATA_DIR, 'programs')

RX_TASK_ID = re.compile(r'^[a-f0-9]{8}$')
RX_SHA256 = re.compile(r'^[a-f0-9]{64}$')
RX_PROGRAM_JSON_FILENAME = re.compile(r'^[a-f0-9]{64}\.json$')
