import asyncio
import json
import os
import datetime
from glob import iglob
from typing import Optional, Tuple, Dict, Iterable

import aiofiles

from table import Table
from constants import PROGRAMS_DIR


K = Tuple[str, str]


class ProgramTable(Table[K, bytes]):

    def __init__(self, *, max_in_memory: int = 0, keep_all_in_memory: bool = False):
        super().__init__(max_in_memory=max_in_memory, keep_all_in_memory=keep_all_in_memory)
        # FIXME: As the number of programs grow, move this into a one shot coroutine
        self.best_complexities_json: str = ''
        self.best_complexities: Dict[str, int] = {}
        asyncio.run(self.cache_best_complexities())

    async def cache_best_complexities(self):
        for key in self.iter_all_keys():
            program_json = await self.lookup(key)
            self.register_program_complexity(key, program_json)

    async def refresh_best_complexities(self):
        self.best_complexities_json = ''
        self.best_complexities.clear()
        await self.cache_best_complexities()

    def register_program_complexity(self, key: K, program_json: bytes):
        task_id, program_hash = key
        program = json.loads(program_json.decode('utf8'))
        complexity = program['complexity']
        best = self.best_complexities.get(task_id, 1 << 63)
        if complexity < best:
            self.best_complexities[task_id] = complexity
            self.best_complexities_json = ''

    def store(self, key: K, program_json: bytes):
        super().store(key, program_json)
        self.register_program_complexity(key, program_json)
        self.best_complexities_json = ''

    def get_cached_best_complexities_as_json(self) -> str:
        if not self.best_complexities_json:
            self.best_complexities_json = json.dumps(self.best_complexities)
        return self.best_complexities_json

    def iter_all_keys(self) -> Iterable[K]:
        for task_id in os.listdir(PROGRAMS_DIR):
            task_dir = os.path.join(PROGRAMS_DIR, task_id)
            for filename in os.listdir(task_dir):
                if not filename.endswith('.json') or filename.count('.') != 3:
                    continue
                print(filename)
                program_hash, player_hash, _, _ = filename.split('.')
                yield task_id, program_hash

    async def get_program_json(self, task_id: str, program_hash: str) -> str:
        return await super().lookup((task_id, program_hash))

    async def load_or_produce(self, key: K) -> Optional[bytes]:
        task_id, program_hash = key
        task_dir = os.path.join(PROGRAMS_DIR, task_id)
        for filename in iglob(os.path.join(task_dir, f'{program_hash}.*.json')):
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


class ComplexityCache:

    def __init__(self):
        super().__init__()


program_table = ProgramTable(max_in_memory=1000)
complexity_cache = ComplexityCache()
