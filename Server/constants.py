import os
import re


MAX_PLAYER_NAME_LEN = 20

CAPED_PORT = int(os.environ['CAPED_PORT'])
DATA_DIR = os.environ['CAPED_DATA_DIR']

PLAYERS_DIR = os.path.join(DATA_DIR, 'players')
PROGRAMS_DIR = os.path.join(DATA_DIR, 'programs')

RX_TASK_ID = re.compile(r'^[a-f0-9]{8}$')
RX_SHA256 = re.compile(r'^[a-f0-9]{64}$')
RX_PLAYER_NAME = re.compile(r"^[a-z\-'_0-9\s]{2,64}$", re.I)
