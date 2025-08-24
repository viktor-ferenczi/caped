import os
import re


CAPED_PORT = int(os.environ['CAPED_PORT'])
DATA_DIR = os.environ['CAPED_DATA_DIR']

PLAYERS_DIR = os.path.join(DATA_DIR, 'players')
PROGRAMS_DIR = os.path.join(DATA_DIR, 'programs')

DELETE_PROGRAMS_ON_USER_DATA_DELETE_REQUEST = False

RX_TASK_ID = re.compile(r'^[a-f0-9]{8}$')
RX_SHA256 = re.compile(r'^[a-f0-9]{64}$')

