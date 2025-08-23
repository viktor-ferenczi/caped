import json
import os
import datetime
from typing import Dict, Optional

import aiofiles

from cache import Cache
from constants import PLAYERS_DIR


class PlayerCache(Cache[str, Dict]):

    async def load_or_produce(self, key: str) -> Optional[Dict]:
        path = os.path.join(PLAYERS_DIR, f'{key}.json')
        if not os.path.isfile(path):
            return None

        async with aiofiles.open(path, 'rt') as f:
            data = await f.read()
        return json.loads(data)

    async def save(self, player_hash: str, player_name: str):
        if not player_name.strip():
            player_name = 'Anonymous'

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


player_cache = PlayerCache('Player', 1000)
