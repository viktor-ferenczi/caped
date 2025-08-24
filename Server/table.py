import asyncio
from random import Random
from typing import Dict, Optional, TypeVar, Iterable

from utils import log

K = TypeVar
V = TypeVar


class Table[K, V]:

    def __init__(self, *, max_in_memory: int = 0, keep_all_in_memory: bool = False):
        self.records: Dict[K, V] = {}
        self.max_in_memory = max_in_memory
        self.rng = Random()
        self.keep_all_in_memory = keep_all_in_memory
        if keep_all_in_memory:
            asyncio.run(self.preload_all())

    def store(self, key: K, value: V):
        if self.max_in_memory and len(self.records) >= self.max_in_memory:
            if self.keep_all_in_memory:
                raise MemoryError(f'Exceeded the maximum number of records ({self.max_in_memory}) in table {self.__class__.__name__}')
            self.cleanup()
        self.records[key] = value

    def invalidate(self, key: K):
        assert not self.keep_all_in_memory
        self.records.pop(key, None)

    def invalidate_all(self):
        assert not self.keep_all_in_memory
        self.records.clear()

    async def lookup(self, key: K) -> V:
        value: Optional[V] = self.records.get(key)
        if value is None:
            value = await self.load_or_produce(key)
            if value is None:
                return value
            self.store(key, value)
        return value

    def cleanup(self):
        before = len(self.records)
        keys_to_drop = [key for key in self.records if self.rng.randint(0, 3) == 0]
        for key in keys_to_drop:
            del self.records[key]
        log('table-memory-cache', 'Cleanup', name=self.__class__.__name__, before=before, after=len(self.records))

    def drop(self, key: K) -> bool:
        if key not in self.records:
            return False
        del self.records[key]
        return True

    async def preload_all(self):
        for key in self.iter_all_keys():
            await self.lookup(key)

    def iter_all_keys(self) -> Iterable[K]:
        raise NotImplementedError()

    async def load_or_produce(self, key: K) -> Optional[V]:
        raise NotImplementedError()
