import json
import os
import datetime
from typing import Dict, Optional, Iterable

import aiofiles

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

    def is_player_name_available(self, name: str) -> bool:
        return all(player["name"] != name for player in self.records.values())


player_table = PlayerTable(keep_all_in_memory=True)
