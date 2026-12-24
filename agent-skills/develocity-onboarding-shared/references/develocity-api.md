# Develocity API

API: https://docs.develocity.ai/current/reference/develocity-api/openapi-spec/

## Call the API

Make every call with `scripts/develocity-api.sh` of this folder, run through `bash` (a Windows checkout may lose its executable bit; on Windows, use Git Bash or WSL):

```
bash <shared folder>/scripts/develocity-api.sh <server url> <path> [--data-urlencode <name>=<value>...]
```

- `<server url>`: the Develocity server URL from the project's configuration, e.g. `https://develocity.example.com`.
- `<path>`: the endpoint, e.g. `/api/builds`. Each query parameter goes in its own `--data-urlencode` argument, e.g. `--data-urlencode maxBuilds=1`.

The script finds the user's own key for the server's host (`access-key.md`), sends it in the request header without showing it, and retries a 5xx, a 429 or no answer up to 3 times, 30 seconds apart. It prints the body on stdout and `HTTP <status>` on stderr, and exits 0 on a 200, 1 on any other status, and 3 when no key is found (no request is made). Never call the API another way, and never pass a key on the command line.

## Check the API access

A skill that requires API access checks it before any edit, in this order, and stops at the first failure with the message of the first row of the table that matches:

1. `GET /api/version`: open to any user with a valid key. On a 200, the body is the server version.
2. `GET /api/builds` with `maxBuilds=1`: needs the "Access build data via the API" permission.

| Outcome | Means | Stop and tell the user |
| --- | --- | --- |
| exit 3 | no key for this server's host | provision a key (`access-key.md`), then run the skill again |
| 401 on either call | the key is expired, revoked or for another server | provision a new key, then run the skill again |
| `HTTP 000`, or a 5xx after the retries | the server cannot be reached from here | check the server URL and the network, then run the skill again |
| another status on `/api/version`, e.g. 404 | no Develocity server answers at this URL, or a server too old for this API | check the server URL in the project's configuration |
| 403 or 404 on `/api/builds` | the key's user lacks "Access build data via the API" | ask a Develocity administrator to grant it, then run the skill again |
| 200 on both | access granted | (go on) |

Other permissions a skill needs (e.g. "Use Test Distribution", "View Build Scans") cannot be checked up front: the skill names them in its own steps, and says which one is missing when a later call or build is refused.

Say which checks ran and what they returned. Never print the key, even partly.
