import json
import os
from typing import Optional, List, Dict, Tuple, Union

import aiofiles

from utils import timer
from table import Table
from constants import PROGRAMS_DIR
from players import player_table

Value = Union[str, float, int, List['Value'], Dict[str, 'Value']]
Entry = Tuple[str, ...]
Solution = Dict[str, Value]
Solutions = List[Solution]
PlayerSolutions = Dict[str, Solutions]
Submission = Dict[str, Value]
Submissions = List[Submission]


async def get_task_leaderboard_data(task_id: str) -> Optional[Dict[str, any]]:
    task_dir = os.path.join(PROGRAMS_DIR, task_id)

    entries: List[Entry] = [
        tuple(filename.split('.'))
        for filename in os.listdir(task_dir)
        if filename.endswith('.json') and filename.count('.') == 3
    ] if os.path.isdir(task_dir) else []

    entries.sort(key=lambda t: t[2])

    player_solutions: PlayerSolutions = {}
    for parts in entries:
        program_hash, player_hash, submitted, extension = parts
        player = await player_table.lookup(player_hash)
        if player is None:
            continue

        program_filename = '.'.join(parts)
        program_path = os.path.join(task_dir, program_filename)
        async with aiofiles.open(program_path, 'rt') as f:
            data = await f.read()
        program = json.loads(data)

        solution = dict(
            program_hash=program_hash,
            complexity=program['complexity'],
        )

        solutions = player_solutions.setdefault(player_hash, [])
        solutions.append(solution)

    if not player_solutions:
        return None

    for solutions in player_solutions.values():
        solutions.sort(key=lambda s: s['complexity'])

    players = [
        await format_player(player_hash, solutions)
        for player_hash, solutions in player_solutions.items()
    ]

    players.sort(key=lambda s: s['best_complexity'])

    for i, submission in enumerate(players):
        players[i]['rank'] = 1 + i

    data = dict(
        tid=task_id,
        players=players,
    )

    return data


async def format_player(player_hash: str, solutions: Solutions) -> Dict:
    player = await player_table.lookup(player_hash)
    assert player is not None

    return dict(
        hash=player_hash,
        name=player['name'] or 'Anonymous',
        best_complexity=min(solution['complexity'] for solution in solutions),
        solutions=solutions,
    )


class TaskLeaderboardTable(Table[str, str]):

    def invalidate(self, key: str):
        super().invalidate(key)
        from combined_leaderboard import CombinedLeaderboard
        CombinedLeaderboard.invalidate_cache()

    def invalidate_all(self):
        super().invalidate_all()
        from combined_leaderboard import CombinedLeaderboard
        CombinedLeaderboard.invalidate_cache()

    async def load_or_produce(self, task_id: str) -> Optional[str]:
        with timer('Leaderboard', 'Format'):
            tlb = await get_task_leaderboard_data(task_id)
            return json.dumps(tlb) if tlb is not None else None


task_leaderboard_table = TaskLeaderboardTable(max_in_memory=1000)
