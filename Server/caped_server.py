import asyncio
import hashlib
import os

from quart import Quart, request

from utils import log, async_timer
from constants import CAPED_PORT, DATA_DIR, PLAYERS_DIR, PROGRAMS_DIR, RX_TASK_ID, RX_SHA256, MAX_PLAYER_NAME_LEN, RX_PLAYER_NAME
from leaderboard import leaderboard_table
from players import player_table
from programs import program_table

app = Quart(__name__)


@app.get("/api/canary")
async def canary():
    async with async_timer('Canary', 'OK'):
        await asyncio.sleep(0)
    return 'OK', 200


@app.get("/api/check-player-name")
async def check_player_name():
    player_name = request.args.get("player_name")
    if not player_name or not RX_PLAYER_NAME.match(player_name):
        log('check-player-name', 'Missing or wrong player name', player_name=player_name)
        return 'Invalid parameters', 400

    if not player_table.is_player_name_available(player_name):
        log('check-player-name', 'Player name is not available', player_name=player_name)
        return 'Unavailable', 409

    return 'Available', 200


@app.get("/api/check-program")
async def check_program():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            not task_id or
            not program_hash or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(program_hash)
    ):
        log('check-program', 'Invalid parameters', task_id=task_id, program_hash=program_hash)
        return 'Invalid parameters', 400

    existing_program = await program_table.get_program_json(task_id, program_hash)
    if existing_program is not None:
        return 'This same program has already been submitted', 409

    return 'Free for the grabs', 200


@app.post("/api/submit-program")
async def submit_program():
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
        log('submit-program', 'Invalid parameters', task_id=task_id, player_hash=player_hash, player_name=player_name)
        return 'Invalid parameters', 400

    task_dir = os.path.join(PROGRAMS_DIR, task_id)
    os.makedirs(task_dir, exist_ok=True)

    program_json = await request.get_data()
    program_hash = hashlib.sha256(program_json).hexdigest()

    existing_program = await program_table.get_program_json(task_id, program_hash)
    if existing_program is not None:
        log('submit-program', 'This same program has already been submitted', task_id=task_id, player_hash=player_hash, player_name=player_name, program_hash=program_hash)
        return 'This same program has already been submitted', 409

    await program_table.save(task_id, player_hash, program_hash, program_json)
    await player_table.save(player_hash, player_name)
    leaderboard_table.invalidate(task_id)

    log('submit-program', 'OK', task_id=task_id, player_hash=player_hash, player_name=player_name, program_hash=program_hash)
    return 'Submitted', 200


@app.get("/api/download-program")
async def download_program():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            not task_id or
            not program_hash or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(program_hash)
    ):
        log('download-program', 'Invalid parameters', task_id=task_id, program_hash=program_hash)
        return 'Invalid parameters', 400

    program_json = await program_table.get_program_json(task_id, program_hash)
    if program_json is None:
        log('download-program', 'Not found', task_id=task_id, program_hash=program_hash)
        return 'Not found', 404

    log('download-program', 'OK', task_id=task_id, program_hash=program_hash)
    return program_json, 200


@app.get("/api/leaderboard")
async def leaderboard():
    task_id = request.args.get("task_id")

    if not task_id or not RX_TASK_ID.match(task_id):
        log('leaderboard', 'Invalid parameters', task_id=task_id)
        return 'Invalid parameters', 400

    leaderboard_json = await leaderboard_table.lookup(task_id)
    if leaderboard_json is None:
        log('leaderboard', 'Task not found', task_id=task_id)
        return 'Task not found', 404

    log('leaderboard', 'OK', task_id=task_id)
    return leaderboard_json, 200


if __name__ == "__main__":
    log('server', 'Started')
    if not os.path.isdir(DATA_DIR):
        raise IOError(f'Missing data directory (CAPED_DATA_DIR): {DATA_DIR}')
    os.makedirs(PROGRAMS_DIR, exist_ok=True)
    os.makedirs(PLAYERS_DIR, exist_ok=True)
    app.run(port=CAPED_PORT, debug=False, use_reloader=False)
