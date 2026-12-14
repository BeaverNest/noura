# Grimoire di Docker

Image ini menjalankan **aplikasi desktop Grimoire** di dalam container, tanpa
GPU dan tanpa monitor: Xvfb sebagai layar virtual, Mesa `lavapipe` sebagai
driver Vulkan software untuk wgpu, x11vnc membaca layar itu, dan noVNC
menyajikannya ke browser. Tidak ada kode UI yang ditulis ulang — yang dipakai
adalah binary `grimoire` yang sama dengan versi desktop.

## Build

Dari root repository:

```
docker build -f deploy/docker/Dockerfile -t grimoire:0.1.0 .
```

Waktu build pertama panjang (workspace Rust ~250k LOC + 6 plugin WebAssembly).
Syarat di image builder: NASM (decoder AVIF), GTK 3, header ALSA/PulseAudio,
dan target `wasm32-wasip2`. Semuanya sudah dipasang Dockerfile ini.

## Jalankan

Cara tercepat: pakai image yang sudah dibangun CI (tanpa compile di host):

```
docker compose -f deploy/docker/docker-compose.ghcr.yml pull
docker compose -f deploy/docker/docker-compose.ghcr.yml up -d
tailscale serve --bg --https=8457 http://127.0.0.1:8799
```

Lalu buka `http://127.0.0.1:8799/vnc.html?autoconnect=1&resize=scale`.

Kalau image belum ada (atau ingin build sendiri dari source), pakai
`docker-compose.yml`:

```
docker compose -f deploy/docker/docker-compose.yml up -d --build
```

Di beavernest, port itu hanya di loopback host. Untuk akses dari perangkat
lain, pakai tailnet:

```
tailscale serve --bg --https=8457 http://127.0.0.1:8799
```

→ `https://beavernest.taile871ab.ts.net:8457/vnc.html?autoconnect=1`

## Variabel

| Variabel | Default | Arti |
|---|---|---|
| `GEOMETRY` | `1600x1000x24` | Ukuran layar virtual |
| `GRIMOIRE_WORKSPACE` | `/workspace` | Folder yang dibuka saat start |
| `GRIMOIRE_VNC_PASSWORD` | kosong | Isi untuk mewajibkan password di noVNC |
| `RUST_LOG` | `info` | Filter log |
| `LIBGL_ALWAYS_SOFTWARE` | `1` | Sudah diset image (tanpa GPU) |

## Yang perlu diketahui

- **Ini remote display, bukan aplikasi web.** Semua fitur desktop yang butuh
  sesi desktop tetap tidak ada atau terbatas di dalam container: tray icon,
  global shortcut, notifikasi, dialog file native, drag-out ke file manager,
  dan speech/dictation (tidak ada mikrofon).
- **Tanpa GPU, semua digambar CPU.** `lavapipe` cukup untuk aplikasi teks,
  tapi jangan harapkan animasi halus di layar besar. Turunkan `GEOMETRY` kalau
  CPU beavernest keberatan.
- **Workspace harus volume lokal.** Jangan mount share Samba/CIFS ke
  `/workspace` — `index.sqlite` di filesystem jaringan adalah cara paling cepat
  merusak index.
- **`docker logs grimoire`** menampilkan log aplikasi, karena entrypoint
  men-stream `$XDG_DATA_HOME/grimoire/logs/noura.log`.
- **Updater tidak dipakai.** Di container, pembaruan dilakukan dengan build
  image baru, bukan lewat aplikasi.
- **Belum diuji**: image ini belum pernah dibuild dan dijalankan. Yang sudah
  terverifikasi baru `cargo check -p desktop --all-targets` (bersih) di mesin
  Windows, dan struktur path resource (`/usr/local/lib/grimoire/plugins`)
  dibaca langsung dari `apps/desktop/src/licenses.rs`.
