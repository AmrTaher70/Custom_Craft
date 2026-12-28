# What the server must offer for designs that follow the user

The app side is finished and tested against the stand-in in `tool/stand_in`. It stays off until
the server does what is written here. Then build with:

```sh
flutter build web --release --dart-define=CLOUD_DESIGNS=true --dart-define=API_BASE_URL=https://…/api
```

The app only does this over HTTPS, or with a server on the same computer.

## Try it without the real server

```sh
dart run tool/stand_in/run.dart
flutter run -d chrome --dart-define=CLOUD_DESIGNS=true --dart-define=API_BASE_URL=http://127.0.0.1:8140/api
```

Sign up in the app, then open it in a second browser profile and log in there. The stand-in only
answers this computer and forgets everything when it stops. Never use it for real people.

## Requests

All need `Authorization: Bearer <login token>` and only ever touch the data of that user.
Bodies are JSON, except files.

| Request | Answer |
| --- | --- |
| `GET /Designs` | `{"designs": [{"id": "17…", "revision": 3}]}`, all designs of the user |
| `GET /Designs/{id}` | `{"revision", "project", "name", "folder", "picture"}` |
| `PUT /Designs/{id}` with `{"baseRevision", "project", "name", "folder", "picture"}` | `{"revision": 4}` |
| `DELETE /Designs/{id}?baseRevision=4` | Any 2xx |
| `POST /DesignFiles/missing` with `{"files": ["…"]}` | `{"missing": ["…"]}`, those that the user has not stored |
| `PUT /DesignFiles/{file}` with the bytes | Any 2xx |
| `GET /DesignFiles/{file}` | The bytes |

- `project` is text or null. Store it as it is, without looking inside.
- `name`, `folder` and `picture` are text or null. `picture` is the name of a file.
- A file's name is the SHA-256 of its bytes, in small hexadecimal letters. Check it, and refuse
  the file with 400 if it does not fit.
- `revision` starts at 1 and goes up by one with every `PUT`.

| Status | When |
| --- | --- |
| 401 | No login, or it has expired |
| 404 | The user has no such design or file. The same answer if someone else has it |
| 409 | `baseRevision` is not the current revision. For a new design it is 0 |

Comparing the revision and storing the change must be one step in the database. Otherwise two
devices can overwrite each other.

## Also needed

- HTTPS, also for logging in and signing up. A web page on HTTPS cannot call a server without it
- For the web: CORS for the address of the app, with `GET, POST, PUT, DELETE` and the headers
  `Authorization` and `Content-Type`
- Limits: size of a file (15 MB is enough), size of a project (2 MB), storage for each user and
  requests a minute. Answer 413 or 429 above them
- Files that no design uses may be deleted, but not sooner than a day after they arrived: the app
  sends files before the design that needs them
- Backups, and a way for users to delete their account with everything in it. Google Play asks for
  that from apps with accounts
- A security review before real people use it

## How the app behaves

- The device comes first. Everything works without a connection and is sent later
- Changed on two devices: both versions stay, the later one to arrive as "… copy"
- Deleted on one and changed on another: the change wins
- A design that is open in the studio is not replaced until it is closed
- Designs made before logging in are offered after it. They are copied into the account, and the
  guest's originals are only deleted once the server has confirmed them
- Folders travel with the designs in them. Empty folders stay on the device
