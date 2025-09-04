import os
from typing import Dict

from constants import PROGRAMS_DIR
from task_leaderboard import get_task_leaderboard_data


class PlayerScore:

    def __init__(self, player_hash: str, player_name: str):
        super().__init__()
        self.player_hash = player_hash
        self.player_name = player_name
        self.score = 0
        self.tasks = 0


class CombinedLeaderboard:
    cache = ''

    @classmethod
    def invalidate_cache(cls):
        cls.cache = ''

    @classmethod
    async def get_cached(cls):
        if not cls.cache:
            cls.cache = await cls.format()
        return cls.cache

    @classmethod
    async def format(cls):
        scores = await cls.get_scores()
        player_scores = list(scores.values())
        player_scores.sort(key=(lambda ps: ps.score), reverse=True)
        return dict(
            players=[
                dict(
                    hash=ps.player_hash,
                    name=ps.player_name,
                    score=ps.score,
                    tasks=ps.tasks,
                )
                for ps in player_scores
            ]
        )

    @classmethod
    async def get_scores(cls) -> Dict[str, PlayerScore]:
        scores: Dict[str, PlayerScore] = {}

        for task_id in os.listdir(PROGRAMS_DIR):
            tlb = await get_task_leaderboard_data(task_id)
            if tlb is None:
                continue

            rank = 0
            score_table = [10, 5, 3, 2, 1]
            for player in tlb["players"]:
                ph = player["hash"]
                pn = player["name"]
                if not pn or pn == 'Anonymous':
                    continue

                ps = scores.get(ph)
                if ps is None:
                    scores[ph] = ps = PlayerScore(ph, pn)

                ps.tasks += 1
                ps.score += score_table[rank]

                rank += 1
                if rank == len(score_table):
                    break

        return scores
