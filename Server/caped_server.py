import asyncio
import datetime
import hashlib
import os

import quart
import quart_cors
from flask import Response
from quart import request

from combined_leaderboard import CombinedLeaderboard
from utils import log, async_timer, is_valid_player_name
from constants import CAPED_PORT, DATA_DIR, PLAYERS_DIR, PROGRAMS_DIR, RX_TASK_ID, RX_SHA256
from task_leaderboard import task_leaderboard_table
from players import player_table
from programs import program_table
from data_dump import zip_all_data_of_player

app = quart_cors.cors(quart.Quart(__name__), allow_origin="https://caped.ferenczi.eu")


@app.get("/canary")
async def canary():
    async with async_timer('Canary', 'OK'):
        await asyncio.sleep(0)
    return 'OK', 200


@app.get("/check-player-name")
async def check_player_name():
    player_name = request.args.get("player_name")
    player_hash = request.args.get("player_hash")
    if player_name is None or not RX_SHA256.match(player_hash):
        log('check-player-name', 'Missing or wrong player name', player_name=player_name, player_hash=player_hash)
        return 'Invalid parameters', 400

    if not is_valid_player_name(player_name) or not player_table.is_player_name_available(player_hash, player_name):
        log('check-player-name', 'Player name is not available', player_name=player_name, player_hash=player_hash)
        return 'Unavailable', 409

    return 'Available', 200


@app.post("/change-player-name")
async def change_player_name():
    player_hash = request.args.get("player_hash")
    player_name = request.args.get("player_name")

    if (
            player_hash is None or
            player_name is None or
            not RX_SHA256.match(player_hash) or
            not is_valid_player_name(player_name)
    ):
        log('change-player-name', 'Invalid parameters', player_hash=player_hash, player_name=player_name)
        return 'Invalid parameters', 400

    player = await player_table.lookup(player_hash)
    if player is None:
        log('change-player-name', 'No such player', player_hash=player_hash, player_name=player_name)
        return 'No such player', 404

    await player_table.save(player_hash, player_name)
    task_leaderboard_table.invalidate_all()

    log('change-player-name', 'Updated player name', player_hash=player_hash, player_name=player_name)
    return 'We are sad to see you go', 200


@app.get("/check-program")
async def check_program():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            task_id is None or
            program_hash is None or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(program_hash)
    ):
        log('check-program', 'Invalid parameters', task_id=task_id, program_hash=program_hash)
        return 'Invalid parameters', 400

    existing_program = await program_table.get_program_json(task_id, program_hash)
    if existing_program is not None:
        return 'This same program has already been submitted', 409

    return 'Free for the grabs', 200


@app.post("/submit-program")
async def submit_program():
    task_id = request.args.get("task_id")
    player_hash = request.args.get("player_hash")
    player_name = request.args.get("player_name")

    if (
            task_id is None or
            player_hash is None or
            player_name is None or
            not RX_TASK_ID.match(task_id) or
            not RX_SHA256.match(player_hash) or
            not is_valid_player_name(player_name)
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
    task_leaderboard_table.invalidate(task_id)

    log('submit-program', 'OK', task_id=task_id, player_hash=player_hash, player_name=player_name, program_hash=program_hash)
    return 'Submitted', 200


@app.get("/download-program")
async def download_program():
    task_id = request.args.get("task_id")
    program_hash = request.args.get("program_hash")

    if (
            task_id is None or
            program_hash is None or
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


@app.get("/combined-leaderboard")
async def combined_leaderboard():
    leaderboard_json = await CombinedLeaderboard.get_cached()
    log('combined-leaderboard', 'OK')
    return leaderboard_json, 200


@app.get("/leaderboard")
async def task_leaderboard():
    task_id = request.args.get("task_id")
    if task_id is None or not RX_TASK_ID.match(task_id):
        log('leaderboard', 'Invalid parameters', task_id=task_id)
        return 'Invalid parameters', 400

    leaderboard_json = await task_leaderboard_table.lookup(task_id)
    if leaderboard_json is None:
        log('leaderboard', 'Task not found', task_id=task_id)
        return 'Task not found', 404

    log('leaderboard', 'OK', task_id=task_id)
    return leaderboard_json, 200


@app.get("/best-program-complexities")
async def program_complexities():
    best_complexities_json = program_table.get_cached_best_complexities_as_json()
    return best_complexities_json, 200


### GDPR

@app.get("/download-player-data")
async def download_player_data():
    player_hash = request.args.get("player_hash")
    if player_hash is None or not RX_SHA256.match(player_hash):
        log('download-player-data', 'Invalid parameters', player_hash=player_hash)
        return 'Invalid parameters', 400

    player = await player_table.lookup(player_hash)
    if player is None:
        log('download-player-data', 'No such player', player_hash=player_hash)
        return 'No such player', 404

    zip_data = await zip_all_data_of_player(player)
    today = datetime.datetime.now(datetime.UTC).strftime('%Y-%m-%d')
    zip_filename = f'caped-player-data.{today}.zip'

    log('download-player-data', 'Downloaded all player data', player_hash=player_hash)
    headers = {
        'Content-Type': 'application/zip',
        'Content-Disposition': f'attachment; filename="{zip_filename}"',
        'Content-Length': f'{len(zip_data)}',
    }
    return Response(zip_data, 200, headers)


@app.post("/delete-player-data")
async def delete_player_data():
    player_hash = request.args.get("player_hash")
    player_name = request.args.get("player_name")

    if (
            player_hash is None or
            player_name is None or
            not RX_SHA256.match(player_hash) or
            not is_valid_player_name(player_name)
    ):
        log('delete-player-data', 'Invalid parameters', player_hash=player_hash, player_name=player_name)
        return 'Invalid parameters', 400

    player = await player_table.lookup(player_hash)
    if player is None:
        log('delete-player-data', 'No such player', player_hash=player_hash, player_name=player_name)
        return 'No such player', 404

    if player.get("name", 'Anonymous') != player_name:
        log('delete-player-data', 'Mismatching player name', player_hash=player_hash, player_name=player_name)
        return 'Invalid parameters', 400

    player_table.drop(player_hash)
    task_leaderboard_table.invalidate_all()
    program_table.refresh_best_complexities()

    log('delete-player-data', 'Deleted all player data as requested', player_hash=player_hash, player_name=player_name)
    return 'We are sad to see you go', 200


if __name__ == "__main__":
    log('server', 'Started')
    if not os.path.isdir(DATA_DIR):
        raise IOError(f'Missing data directory (CAPED_DATA_DIR): {DATA_DIR}')
    os.makedirs(PROGRAMS_DIR, exist_ok=True)
    os.makedirs(PLAYERS_DIR, exist_ok=True)
    app.run(port=CAPED_PORT, debug=False, use_reloader=False)
