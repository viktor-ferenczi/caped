import asyncio
import json
import os
import datetime
from glob import iglob
from typing import Dict, Optional, Tuple

import aiofiles

from cache import Cache
from constants import PROGRAMS_DIR


K = Tuple[str, str]


class ProgramCache(Cache[K, bytes]):

    async def get_program_json(self, task_id: str, program_hash: str) -> str:
        return await super().lookup((task_id, program_hash))

    async def load_or_produce(self, key: K) -> Optional[bytes]:
        task_id, program_hash = key
        task_dir = os.path.join(PROGRAMS_DIR, task_id)
        for filename in iglob(os.path.join(task_dir, f'{program_hash}.*')):
            path = os.path.join(task_dir, filename)
            async with aiofiles.open(path, 'rb') as f:
                return await f.read()
        return None

    async def save(self, task_id: str, player_hash: str, program_hash: str, program_json: bytes):
        now = datetime.datetime.now(datetime.UTC).strftime('%Y%m%d-%H%M%S')
        path = os.path.join(PROGRAMS_DIR, task_id, f'{program_hash}.{player_hash}.{now}.json')

        async with aiofiles.open(path, "wb") as f:
            await f.write(program_json)

        key = (task_id, program_hash)
        self.store(key, program_json)


program_cache = ProgramCache('Program', 1000)
