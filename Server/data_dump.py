import io
import json
import os
import zipfile
from typing import Dict, AsyncIterable, Tuple

from constants import PROGRAMS_DIR


async def zip_all_data_of_player(player: Dict[str, object]) -> bytes:
    player_hash: str = str(player["hash"])
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w", zipfile.ZIP_DEFLATED) as zf:
        player = player.copy()
        player["programs"] = programs = []
        async for task_id, program_hash, submitted, program_json in iter_all_programs_of_player(player_hash):
            filename = f'{task_id}.{program_hash}.json'
            programs.append(dict(task_id=task_id, filename=filename, submitted=submitted))
            zf.writestr(f'caped-player-data/programs/{filename}', program_json)
        zf.writestr("caped-player-data/player.json", json.dumps(player, indent="  ", sort_keys=True))

    return buffer.getvalue()


async def iter_all_programs_of_player(player_hash: str) -> AsyncIterable[Tuple[str, str, str, bytes]]:
    dir_prefix_len = len(PROGRAMS_DIR) + 1
    player_hash_part = f'.{player_hash}.'
    for dirpath, _, filenames in os.walk(PROGRAMS_DIR):
        task_id = dirpath[dir_prefix_len:].split('/')[0]
        for filename in filenames:
            if filename.endswith('.json') and player_hash_part in filename and filename.count('.') == 3:
                path = os.path.join(dirpath, filename)
                with open(path, 'rb') as f:
                    program_json = f.read()
                program_hash, _, submitted, _ = filename.split('.')
                yield task_id, program_hash, submitted, program_json
