# Twinergy Room Monitor

Shows each room's door count (VL53L8CX) and air quality (SCD40) on one screen, and combines them into one state: occupied, likely occupied, vacant, likely vacant or unknown.

- `app/`: Flutter app (Android, web)
- `backend/`: TypeScript server that takes sensor data, works out room states and serves the app
- `docs/`: [spec](docs/SPEC.md), [API contract](docs/API.md), [design and decisions](docs/PLAN.md)

Needs Node 24+ and Flutter 3.38+.

## Try it without sensors

```sh
cd backend
npm install
npm run demo          # simulated rooms on http://localhost:3000
```

In a second terminal:

```sh
cd app
flutter run -d chrome # or an Android emulator
```

The demo uses its own database (`backend/data/demo.db`) and starts fresh each time. Its rooms cover the main cases: occupied, vacant, a drifted count, high CO2, an offline sensor, an uncalibrated counter and a new device waiting for a room.

## Run it with real sensors

1. Start the server on a computer on the same network as the boards:
   ```sh
   cd backend
   npm install && npm run build
   cp .env.example .env   # then edit it
   npm start
   ```
2. **Air node:** set its server address to `http://<computer's IP>:3000/api/sensor-data`. The payload needs no change.
3. **Doorway counter**, either:
   - keep today's firmware and let the server poll it: `COUNTER_POLL=Twinergy_Counter_01@http://<counter's IP>` in `.env`, with a fixed IP for the counter; or
   - have the firmware post to `/api/counter-data` ([fields](docs/API.md)). Prefer this: it works across networks and detects restarts reliably.
4. In the app, open **Settings** and enter `http://<computer's IP>:3000`.
5. Open **Devices**, add a room and assign both boards to it. Boards show up there by themselves once they send data.

Assigning a counter starts the room's count at 0, so do it while the room is empty, or reset the count later from the room screen.

## Server settings (`backend/.env`)

| Variable | Default | Meaning |
| --- | --- | --- |
| `PORT`, `HOST` | `3000`, `0.0.0.0` | Where the server listens |
| `DB_PATH` | `data/twinergy.db` | SQLite file; back this up |
| `ADMIN_KEY` | none | If set, the app needs this key to add rooms, assign devices, change limits and reset counts |
| `DEVICE_API_KEY` | none | If set, boards must send it as `x-device-key` |
| `COUNTER_POLL` | none | Counters to poll: `id@http://host,id2@http://host2` |

Without keys, anyone on the network can change settings and post readings. That is fine on a lab hotspot only. Reading data never needs a key, because there are no logins yet. Before the server leaves the local network, set both keys and put it behind HTTPS.

## Run it in the cloud (Azure Container Instances)

`backend/Dockerfile` builds the server image for x86, which Container Instances need.

GitHub builds the image on every push to `main` that changes `backend/` (`.github/workflows/backend-image.yml`) and publishes it as `ghcr.io/yash-agarwa-l/twinergy-backend`, tagged `latest` and with the commit id. The first time, open the package's settings on GitHub and set its visibility to **Public**; GitHub makes new packages private, and Azure cannot pull a private image without a login.

To deploy from the terminal, install the Azure CLI (`brew install azure-cli`), run `az login`, then `backend/deploy-azure.sh`. It creates the resource group and container, generates the keys (kept in `backend/.azure-keys`, not committed), waits for the server to answer and, if `backend/setup.json` exists, restores the rooms. Running it again redeploys at the same address with the same keys.

To do it by hand instead, create a container instance from `ghcr.io/yash-agarwa-l/twinergy-backend:<commit id>` with 1 vCPU and 1 GB, a public DNS name label, port 3000 over TCP, and restart policy Always. Set `ADMIN_KEY` and `DEVICE_API_KEY` as secure environment variables; keys never go in the image. Check `http://<dns-name>.<region>.azurecontainer.io:3000/api/health`, then use that address on the boards and in the app's Settings.

Limits of this setup:
- **Data is lost** when the container restarts or is recreated. Mounting an Azure file share does not help, because SQLite cannot lock files there. A small VM running Docker keeps its data.
- **Plain HTTP only**, so the keys travel unencrypted. That is acceptable for a demo, not for the hostel.
- **No polling:** the cloud cannot reach a counter on the hostel network, so the counter must post to `/api/counter-data` itself.
- **Every redeploy starts empty.** Put your rooms and board IDs in a file like [`backend/setup.example.json`](backend/setup.example.json) and run
  ```sh
  cd backend
  TWINERGY_URL=http://<dns-name>.<region>.azurecontainer.io:3000 ADMIN_KEY=... npm run setup -- setup.json
  ```
  It creates missing rooms, waits up to 5 minutes for boards that have not sent data yet, and assigns them. Running it again changes nothing. Assigning a counter starts that room's count at 0.
- **The CO2 drift check is off for the first 6 hours** after each start, until the room's empty level is learned. Show the drifted-count case with `npm run demo` instead.
- **Billing:** a running container is billed per second. Stop it between demos.

## Build the Android app

```sh
cd app
flutter build apk --release --dart-define=API_URL=http://<server>:3000
```

Without `API_URL`, release builds use the Azure server `http://twinergy-2953b1.indiasouthcentral.azurecontainer.io:3000` and debug builds use the local backend. Either can be changed in Settings. The release build is signed with the debug key, which is enough for installing it by hand but not for the Play Store.

## Code structure

The app has four layers, and imports only point downwards:

| Layer | Holds |
| --- | --- |
| `presentation/` | screens, shared widgets, theme, router |
| `application/` | Riverpod providers: live rooms, history, alerts, devices, settings |
| `data/` | HTTP client, WebSocket, JSON mapping, repository implementations |
| `domain/` | entities, repository interfaces, pure rules |

`data/` implements the interfaces in `domain/`, and `bootstrap.dart` connects the two. In the backend, SQL lives only in `src/db/` and the room rules in `src/engine/` are pure functions.

## Not built yet

Logins and roles, push notifications, the installer check screen, floor-level default limits, remote recalibration, lights and AC control, and the firmware changes listed in the spec.
