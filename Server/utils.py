import datetime
import json
import time
from contextlib import contextmanager, asynccontextmanager


def log(source: str, message: str, **kws):
    timestamp = datetime.datetime.now(datetime.UTC).isoformat('T')[:23]
    data = dict(timestamp=timestamp, source=source, message=message, **kws)
    print(json.dumps(data))


@contextmanager
def timer(source: str, message: str):
    started = time.perf_counter()
    yield
    duration = time.perf_counter() - started
    log(source, message, duration=round(duration, 6))


@asynccontextmanager
async def async_timer(source: str, message: str):
    started = time.perf_counter()
    yield
    duration = time.perf_counter() - started
    log(source, message, duration=round(duration, 6))


def is_valid_player_name(name: str) -> bool:
    if name == "":
        return True
    if len(name) < 2 or len(name) > 20:
        return False
    return all(0x20 <= ord(c) <= 0x7E for c in name)
