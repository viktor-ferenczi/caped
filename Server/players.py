import json
import os
import datetime
from typing import Dict, Optional, Iterable

import aiofiles

from constants import PROGRAMS_DIR, DELETE_PROGRAMS_ON_USER_DATA_DELETE_REQUEST
from table import Table
from constants import PLAYERS_DIR


class PlayerTable(Table[str, Dict]):

    async def load_or_produce(self, key: str) -> Optional[Dict]:
        path = os.path.join(PLAYERS_DIR, f'{key}.json')
        if not os.path.isfile(path):
            return None

        async with aiofiles.open(path, 'rt') as f:
            data = await f.read()

        return json.loads(data)

    async def save(self, player_hash: str, player_name: str):
        timestamp = datetime.datetime.now(datetime.UTC).strftime('%Y-%m-%d %H:%M:%S')
        player = dict(
            hash=player_hash,
            name=player_name,
            last_submitted=timestamp,
        )

        data = json.dumps(player, indent='  ')
        path = os.path.join(PLAYERS_DIR, f'{player_hash}.json')
        async with aiofiles.open(path, 'wt') as f:
            await f.write(data)

        self.store(player_hash, player)

    def iter_all_keys(self) -> Iterable[str]:
        for filename in os.listdir(PLAYERS_DIR):
            if filename.endswith('.json'):
                yield filename.split('.')[0]

    def is_player_name_available(self, player_hash: str, name: str) -> bool:
        name = name.lower()
        if name == 'anonymous':
            return False
        return all(
            (player["hash"] == player_hash or
             player["name"].lower() != name)
            for player in self.records.values()
        )

    def drop(self, key: str) -> bool:
        if not super().drop(key):
            return False

        player_hash = key
        path = os.path.join(PLAYERS_DIR, f'{player_hash}.json')
        if os.path.isfile(path):
            os.remove(path)

        player_hash_part = f'.{player_hash}.'
        for dirpath, _, filenames in os.walk(PROGRAMS_DIR):
            for filename in filenames:
                if filename.endswith('.json') and player_hash_part in filename:
                    path = os.path.join(dirpath, filename)
                    if DELETE_PROGRAMS_ON_USER_DATA_DELETE_REQUEST:
                        os.remove(path)
                    else:
                        os.rename(path, f'{path}.del')

        return True


player_table = PlayerTable(keep_all_in_memory=True)
