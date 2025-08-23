from random import Random
from typing import Dict, Optional, TypeVar

from Server.utils import log

K = TypeVar
V = TypeVar


class Cache[K, V]:

    def __init__(self, name: str, max_count: int):
        self.name = name
        self.items: Dict[K, V] = {}
        self.max_count = max_count
        self.rng = Random()

    def cleanup(self):
        before = len(self.items)
        keys_to_drop = [key for key in self.items if self.rng.randint(0, 3) == 0]
        for key in keys_to_drop:
            del self.items[key]
        log('Cache', 'Cleanup', name=self.name, before=before, after=len(self.items))

    def store(self, key: K, value: V):
        if len(self.items) >= self.max_count:
            self.cleanup()
        self.items[key] = value

    def invalidate(self, key: K):
        self.items.pop(key, None)

    async def lookup(self, key: K) -> V:
        value: Optional[V] = self.items.get(key)
        if value is None:
            value = await self.load_or_produce(key)
            if value is None:
                return value
            self.store(key, value)
        return value

    async def load_or_produce(self, key: K) -> Optional[V]:
        raise NotImplementedError()
