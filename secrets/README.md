# secrets (never committed, see .gitignore)

- `tripo2/api_key.txt`: the API key of the second Tripo account (platform.tripo3d.ai, "API Keys", starts with `tsk_`).
  Paste only the key into that file, one line. `art/tripo/tripo_api.py` uses this account's credits first and the
  first account (the Tripo Studio connection) only when this one runs low.
