# TorrServer

Streams torrents over HTTP: paste a magnet link or .torrent and watch right away, without downloading the whole file to disk. The server fetches and caches pieces while clients (Num, TorrServe, the built-in web player, Kodi addon, DLNA) only play the stream.

## Usage

- Web UI and API: `http://<server-ip>:8090`
- In client apps (Num, TorrServe, etc.) set the server address to `http://<server-ip>:8090`
- Data is stored in `app-data/torrserver` (config, torrent cache, logs)

Runs in host network mode (needed for DLNA and incoming peer connections). Not accessible through the Runtipi reverse proxy — use the local IP directly, or a VPN for access from outside the LAN.
