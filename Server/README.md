# Leaderboard server for CAPED

Hosts CA programs which successfully solved the ARC AGI 2 challenge tasks.

## Players

Players are identified by SHA256 hash of some information they provided
in the App. This avoids the need to have complex authentication, while
still prevents unauthorized access.

## Programs

Programs are identified by the SHA256 checksum of their JSON serialized
form. It holds as long as the format version does not change. It also
requires the indentation to be consistent and all fields being sorted
on JSON serialization in GDScript code: `JSON.stringify(data, "  ")`

## Storage

The server does not use a complex database backend. It stores all the
programs as-is in JSON files. The subdirectory tree of the server's
`data` folder is as follows:

`programs/<task_id>/<player_id>/<program_id>.json`

Where:

- `task_id`: Task ID, same as Task.tid in the Godot App code
- `player_id`: SHA256 hash of some user provided information
- `program_hash`: SHA256 of the program's JSON file (verifiable)

## TODO

TODO: Verify programs on upload and remove any malicious entry, e.g.
the ones which don't solve the task or has the wrong complexity value.
It will need the headless CA engine to run the program.