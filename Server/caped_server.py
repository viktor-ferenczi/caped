import asyncio
import hashlib
import os
import time

from quart import Quart, request

from utils import log, async_timer
from constants import CAPED_PORT, DATA_DIR, PLAYERS_DIR, PROGRAMS_DIR, RX_TASK_ID, RX_SHA256, MAX_PLAYER_NAME_LEN
from leaderboard import leaderboard_cache
from players import player_cache
from programs import program_cache

app = Quart(__name__)


@app.get("/api/canary")
async def canary():
    async with async_timer('Canary', 'OK'):
        await asyncio.sleep(0)
    return 'OK', 200


@app.get("/api/check")
async def check():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            not task_id or
            not program_hash or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(program_hash)
    ):
        log('Check', 'Invalid parameters', task_id=task_id, program_hash=program_hash)
        return 'Invalid parameters', 400

    existing_program = await program_cache.get_program_json(task_id, program_hash)
    if existing_program is not None:
        return 'This same program has already been submitted', 409

    return 'Free for the grabs', 200


@app.post("/api/submit")
async def submit():
    task_id = request.args.get("task_id")
    player_hash = request.args.get("player_hash")
    player_name = request.args.get("player_name")

    if (
            not task_id or
            not player_hash or
            not player_name or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(player_hash) or
            len(player_name) > MAX_PLAYER_NAME_LEN
    ):
        log('Submit', 'Invalid parameters', task_id=task_id, player_hash=player_hash, player_name=player_name)
        return 'Invalid parameters', 400

    task_dir = os.path.join(PROGRAMS_DIR, task_id)
    os.makedirs(task_dir, exist_ok=True)

    program_json = await request.get_data()
    program_hash = hashlib.sha256(program_json).hexdigest()

    existing_program = await program_cache.get_program_json(task_id, program_hash)
    if existing_program is not None:
        log('Submit', 'This same program has already been submitted', task_id=task_id, player_hash=player_hash, player_name=player_name, program_hash=program_hash)
        return 'This same program has already been submitted', 409

    await program_cache.save(task_id, player_hash, program_hash, program_json)
    await player_cache.save(player_hash, player_name)
    leaderboard_cache.invalidate(task_id)

    log('Submit', 'OK', task_id=task_id, player_hash=player_hash, player_name=player_name, program_hash=program_hash)
    return 'Submitted', 200


@app.get("/api/download")
async def download():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            not task_id or
            not program_hash or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(program_hash)
    ):
        log('Download', 'Invalid parameters', task_id=task_id, program_hash=program_hash)
        return 'Invalid parameters', 400

    program_json = await program_cache.get_program_json(task_id, program_hash)
    if program_json is None:
        log('Download', 'Not found', task_id=task_id, program_hash=program_hash)
        return 'Not found', 404

    log('Download', 'OK', task_id=task_id, program_hash=program_hash)
    return program_json, 200


@app.get("/api/leaderboard")
async def leaderboard():
    task_id = request.args.get("task_id")

    if not task_id or not RX_TASK_ID.match(task_id):
        log('Leaderboard', 'Invalid parameters', task_id=task_id)
        return 'Invalid parameters', 400

    leaderboard_json = await leaderboard_cache.lookup(task_id)
    if leaderboard_json is None:
        log('Leaderboard', 'Task not found', task_id=task_id)
        return 'Task not found', 404

    log('Leaderboard', 'OK', task_id=task_id)
    return leaderboard_json, 200


if __name__ == "__main__":
    log('Server', 'Started')
    if not os.path.isdir(DATA_DIR):
        raise IOError(f'Missing data directory (CAPED_DATA_DIR): {DATA_DIR}')
    os.makedirs(PROGRAMS_DIR, exist_ok=True)
    os.makedirs(PLAYERS_DIR, exist_ok=True)
    app.run(port=CAPED_PORT, debug=False, use_reloader=False)
