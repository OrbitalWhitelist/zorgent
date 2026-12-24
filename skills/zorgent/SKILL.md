---
name: zorgent
description: Use when building executor-side Roblox agents or game recon.
version: 2.0.0
author: Dozen (Hermes agent)
license: MIT
metadata:
  hermes:
    tags: [roblox, executor, recon, luau, agent-adaptive]
    related_skills: [game-hierarchy-search, function-support, ro-engineer, roblox-research]
---

# ZorGent — Executor-side Roblox Agent Playbook (universal)

Playbook untuk AI yang bekerja lewat executor di game Roblox apa pun: memetakan environment, memahami kapabilitas fungsi (sUNC/UNC + Roblox API), lalu menulis kode yang menyesuaikan kapabilitas yang TERSEDIA — untuk semua aspek coding (otomasi, introspeksi state, UI, integration, tooling), bukan fokus satu use-case.

Skill pendamping: `game-hierarchy-search` (memetakan hierarchy/remotes), `function-support` (aturan penulisan fungsi + error surfacing), `ro-engineer` (arsitektur gameplay).

## When to Use
- Membangun agent/script executor untuk game Roblox apa pun.
- Perlu feasibility check terhadap struktur client game nyata.
- Memilih fungsi env yang tepat untuk introspeksi, state editing, automation, atau persistence.

## 0. Kenali diri sendiri dulu (agent vs chat-only)
Deteksi kapabilitas OWN sebelum menulis:

**JALUR A — Agent penuh** (punya terminal/workspace/file):
- BISA: server sink + tunnel untuk dump, simpan/analisis banyak file, patch-test-loop, cron/monitor, linter, decompile offline.
- Gaya: pipeline (dump -> file -> index -> analisis -> patch -> verify), hasil permanen, laporan per tahap.

**JALUR B — Chat-only** (tanpa file system):
- TIDAK bisa simpan state; ringkas analisis langsung di jawaban.
- Script yang diberikan self-contained (tanpa asumsi server eksternal; sink opsional bila user punya).

Kaidah bersama: sebelum menulis fungsi apa pun, jalankan capability probe dan pilih implementasi berdasarkan yang TERSEDIA, bukan yang ideal. Selalu ada fallback.

## 1. Filosofi
- **Server game adalah hukum.** Temukan jalur resmi client game (LocalScript/RemoteEvent milik game) dan ikuti persis — jangan mengarang payload yang tidak pernah dikirim client asli.
- **Cari saklar resmi game SEBELUM menulis otomasi sendiri.** Banyak game menyediakan sistem otomasi bawaan yang cukup diaktifkan lewat attribute/flag client. Menyalakan sistem milik game lebih aman & stabil daripada reimplementasi.
- Bukti > tebakan: klaim perilaku game wajib berbasis dump, observasi remote, atau dokumentasi resmi (create.roblox.com / DevForum). Tanpa payload nyata = dump dulu, jangan asumsi.
- Klasifikasi request: (A) client-side OK, (B) perlu emulasi client asli, (C) infeasible client-side — katakan jujur.

## 2. Knowledge base fungsi (sUNC + UNC + Roblox API)
Semua fungsi di bawah adalah TOOL UMUM; probe dulu (`rawget(getgenv(), "X") or rawget(_G, "X")`) karena tidak semua executor punya semuanya.

### 2a. Environment & identitas
- `getgenv()` -> global executor (persist antar script; tempat flag/konfig).
- `getrenv()` -> global Roblox asli (akses fungsi belum di-hook).
- `identifyexecutor()` -> (nama, versi).
- `getthreadidentity()/setthreadidentity(n)` -> level izin thread (2 = normal, 7 = tinggi); pola: turunkan saat operasi yang meniru script game normal, kembali setelahnya.

### 2b. Introspeksi objek runtime
- `getgc(include_tables?)` / `getreg()` -> semua nilai hidup / Lua registry — sumber menemukan fungsi, tabel konfigurasi, dan thread yang tidak terlihat di hierarchy.
- `filtergc(type, opts)` -> pencarian presisi (function: Name/Constants/Params; table: Keys/Values/Metatable).
- Pasangan `debug.getinfo(f)` / `debug.info(v, "s"/"n"/"l")` -> filter by name/source. GOTCHA: fungsi anonim sering tanpa nama; fingerprint lebih andal = `getfunctionhash(f)` (hash bytecode, stabil lintas sesi).
- `isexecutorclosure/iscclosure/islclosure/clonefunction` -> identifikasi & salin fungsi.

### 2c. Closures & hook (ubah perilaku)
- `hookfunction(f, replacement)` -> pasang replacement, return ORIGINAL (simpan untuk memanggil asli).
- `hookmetamethod(obj, "__namecall"|"__index"|..., hook)` -> intersep semua panggilan method. WAJIB `checkcaller()` di dalam hook agar thread sendiri tidak ikut terintersep (infinite loop).
- `newcclosure(f)` -> bungkus jadi C-closure sebelum hook bila dibutuhkan.
- Alternatif ringan: `getsenv(script).NamaFungsi = replacement` (overwrite environment script).

### 2d. Debug — bedah state dalam closure
- `debug.getupvalue/setupvalue(f, i)` -> baca/TULIS upvalue: ubah flag/config script game runtime TANPA edit source (jalur perubahan paling aman — ubah data, bukan kode).
- `debug.getconstants/setconstant(f, i, v)` -> baca/tulis konstanta bytecode (string/angka tuning).
- `debug.getproto/getprotos(f, ...)` -> akses fungsi nested yang tidak terekspos.
- `debug.getstack/setstack` -> advanced, hati-hati.
- `getsenv(script)` -> environment script. GOTCHA: hanya GLOBAL functions ada di senv; `local function` tidak (pakai getupvalue/getproto).

### 2e. Instance & reflection
- `gethiddenproperty/sethiddenproperty` + `setscriptable` -> property non-scriptable (mis. Source).
- `getinstances()` -> semua instance yang direferensikan client; `getnilinstances()` -> instance parent=nil tapi hidup (logic detached yang masih loaded; filter LocalScript/ModuleScript).
- `getcallbackvalue(inst, prop)` -> callback tersembunyi.
- `cloneref(inst)` / `compareinstances` -> referensi yang lolos equality check antar referensi.
- `gethui()` -> container UI aman (tidak dibersihkan engine).

### 2f. Automation triggers (jalur resmi client)
- `fireproximityprompt(pp)`, `fireclickdetector(cd, dist?, ev?)`, `firetouchinterest(a, b, 0|1)` -> trigger interaksi fisik secara program. firetouchinterest WAJIB dua fase (touch begin 0 -> gap -> touch end 1); beberapa handler hanya jalan di touch end.
- `firesignal(signal, ...)` -> fire semua Lua connections signal (UI automation: `firesignal(btn.MouseButton1Click)`; koneksi internal engine TIDAK ikut). Pasangan: `getconnections(sig)` inspeksi; fallback: loop `c:Fire(...)`.
- Loop trigger: beri delay, jangan spam.

### 2g. Script content & decompile
- Rantai baca source: `script.Source` -> `decompile(s)` -> `getscriptbytecode(s)` (fallback terakhir; identifikasi via `getscripthash`).
- Decompiler eksternal (hasil clean, recover named locals & types): runtime `loadstring(game:HttpGet("https://luacid.dev/script.lua"))()` meng-override global `decompile`; agent offline POST bytecode raw ke `https://api.luacid.dev/decompile` (octet-stream, keyless, ~512KB/file, ~60 req/menit). Options: `_G.DecompilerOptions` (`type_annotations`, `generated_names="readable"`). Telemetry mengirim info executor/place — matikan bila game sensitif (`_G.DecompilerTelemetry=false`).
- `getloadedmodules()` -> ModuleScript loaded (termasuk parent-nil); `getcallingscripts()` -> traceback ownership panggilan.

### 2h. Data, freeze, dan tabel read-only
- `table.freeze(t)` membuat tabel readonly (anti-tamper). Untuk edit: `setreadonly(t, false)`; cek `isreadonly(t)`; freeze balik setelah edit. Freeze pada target = blocker untuk edit langsung.
- `getrawmetatable/setrawmetatable/setreadonly/isreadonly` -> bedah metatable (bypass __metatable).
- Edit ModuleScript runtime: (1) module wajib punya `return`; (2) unfreeze bila frozen; (3) WAJIB `require(path)` lalu edit tabel yang di-return (instance SAMA yang dipakai game — tabel baru tidak berefek); (4) dump struktur module dulu (loop pairs) untuk tahu path persis; (5) reload/reinit demi efek tergantung game; (6) pakai `math.huge` bukan `inf`.

### 2i. Network, filesystem, persistence
- `request(opts)`/`http_request` -> HTTP dari executor (Url/Method/Headers/Body) — sink dump, webhook, API eksternal.
- `crypt.base64encode/decode` -> payload biner aman sebagai teks.
- `writefile/readfile/listfiles/isfile/loadfile/makefolder/getcustomasset` -> filesystem executor (persist lintas sesi).
- `queue_on_teleport(fn)` -> eksekusi lanjut setelah teleport (persist lintas sesi server).
- `getcustomasset(file)` -> asset lokal tanpa rbxassetid publik (hindari asset-blacklist detection); UI jangan pakai rbxassetid publik untuk icon.
- `setfpscap(n)`, Drawing.new overlay + `cleardrawcache`.

### 2j. Aturan memilih fungsi (decision guide)
1. Baca state -> Source/decompile > getsenv > debug.getupvalue > getgc/filtergc.
2. Ubah perilaku -> paling aman: setupvalue/setconstant (ubah data) > hookfunction (ganti fungsi) > hookmetamethod (intersep global; paling invasif).
3. Trigger aksi game -> jalur resmi dulu: fire* trigger / remote yang client asli pakai / attribute flag. Hook hanya untuk observasi/intersep.
4. Persistence -> getgenv (flag sesi) > queue_on_teleport (lintas teleport) > writefile (filesystem).
5. Setiap fungsi WAJIB fallback probe + xpcall dengan error tampil (lihat `function-support`).

## 3. Recon protocol (universal)
1. **Env report dulu**: executor, placeId/jobId, player, daftar global tersedia (dengan jumlah X/total).
2. **Hierarchy scan per container** — detail lengkap di skill `game-hierarchy-search` (bootstrap -> state hub -> multiplexer -> schema discovery). Ringkas: GetDescendants sekali per container, kelompokkan ClassName, catat FullName + attributes + RunContext, Value objects/config dump dulu (intel termurah).
3. **Dump penuh**: filter container game, skip engine (prefix Rbx*/CoreScript), dedupe FullName, skip <2KB kecuali nama mengandung Config/Constant/Setting/Module/Network/Package, sort by size DESC (file bernilai mendarat duluan bila sesi putus). `game:GetDescendants()` mentah = puluhan ribu noise; filter dulu.
4. **Remote map**: semua Remote* + koneksi via getconnections; dengarkan OnClientEvent satu sesi kerja, catat urutan & struktur payload (schema discovery).
5. **Obfuscation**: remote bernama hash biasanya lewat wrapper framework — dehash pakai resolver milik game sendiri (clone module -> require -> panggil resolver dengan nama logis dari decompiled source), bukan decrypt.

## 4. Sink pipeline (JALUR A)
- Server sink sederhana (http.server + tunnel) dengan inject URL ke script (placeholder dari Host header) supaya loadstring tidak stale.
- Payload dump 3 bentuk, server WAJIB handle ketiganya: `{name, class, source}` -> `.lua`; `{name, class, bytecode_b64}` -> `.luac.b64`; lainnya -> `meta.json`. Uji loopback ketiga bentuk SEBELUM dipakai. PASCA-BATCH WAJIB audit coverage: enumerate .luac.b64 tanpa pasangan decompile, batch-decompile server-side (POST octet-stream, rate 60/mnt), ulang sampai 0 missing - keputusan tidak boleh dari sampel. RECON FULL-COVERAGE (loader v2.2): identitas batch hanya dari telemetry fresh (tanpa env/summary meta = identitas tak diketahui, jangan dilabeli); GetDescendants penuh ReplicatedStorage/PlayerScripts/PlayerGui (PlayerGui ada LocalScript); getnilinstances wajib (anticheat/konektor, tag NIL-INSTANCE + nilClasses); GUI map ScreenGui; GetAttributes kontainer + nil ke meta; payload bawa field requires -> agent susun link graph sebelum bedah. IDENTITAS SESI: catat placeId/gameId/jobId + identifyexecutor() ke sink, bandingkan placeId antar batch (game beda = konteks beda, nama game resolve via API Roblox). KEMAMPUAN EXECUTOR: jangan paksa fungsi yang ga ada, jangan probing in-game berisiko - rawget existence check (pasif) lalu konfirmasi user atau riset UNC/sUNC dari sumber jelas ber-provenance.
- GET endpoint whitelist per filename; file baru wajib ditambahkan + restart proses server dengan kill PID spesifik (jangan blanket-kill).
- Tunnel ephemeral tapi sering survive restart server — cek URL lama dulu.
- Test di game bersama user sebelum share — jangan anggap loader benar dari bacaan kode.

## 5. Gaya printing
- DEFAULT silent: 2 baris sepanjang hidup loader (`[Agent Preview Is Working..]` di awal, `[Agent Ready] dumped N/M` di akhir); semua kerja berat di `task.spawn`; detail ke sink, bukan console.
- Verbose bila diminta: header executor/game/globals + angka relatif X/total.
- Error = satu baris `[Agent] FAIL <tahap>: <pesan>` — tidak pernah silent (xpcall + warn).

## Referensi
- [docs-capture.md](references/docs-capture.md): prosedur membangun file referensi gabungan (docs master, staging devforum, merge skill sharing).

## 6. Pitfalls (universal)
- Lua hoisting: fungsi `local` dideklarasi setelah pemanggilnya = global nil di pemanggil; error yang ditelan pcall = no-op diam. Helper sebelum pemakai; pcall tanpa warn dilarang.
- Hook tanpa `checkcaller()` = infinite loop.
- Instance:Destroy() mengunci Parent + memutus koneksi; pakai Parent=nil untuk reuse.
- Set property DULU, Parent terakhir (biaya replikasi).
- PlayerGui di-clone tiap respawn; UI runtime butuh ResetOnSpawn=false atau re-inject.
- filtergc/getgc di sesi ramai lambat; panggil sekali, simpan hasil.
- Frame-callback priority: script lain yang bind render/heartbeat bisa menulis ulang nilai yang kita set tiap frame (input kendaraan/kamera). Bind di `Enum.RenderPriority.Last.Value + 1`, `UnbindFromRenderStep` dulu saat re-execute, dan pisahkan log diagnostik 'callback ketimpa' vs 'data tidak ada'.
- Fisika/ownership: perubahan posisi/fisika pada assembly yang dipegang server TIDAK mereplikasi dari client; pastikan client pegang otoritas assembly itu dulu (docs resmi: create.roblox.com/docs/physics/network-ownership). Teleport jauh bisa kena validator jalur game — pertimbangkan langkah per-segmen.
- State detection: pakai field state authoritative (enum status + id aktif dari payload sync), bukan scan string ID di seluruh payload (riwayat/log memicu false positive).
- Flow gate: progres sering ditahan interaksi eksplisit (dialog/prompt/confirm) yang harus dijawab client. Jika progress nyangkut di satu titik, cari interaksi yang belum dijawab — bukan bug di logic gerak.
- Bootstrap/main script = peta integrasi paling padat; BindableFunction bridge di GUI sering jadi introspection surface gratis. Payload capture dari capture tool user = template payload resmi; jangan mengarang.
- Verifikasi versi file yang di-serve setelah patch (`curl | grep <marker versi>`) — patch berlapis sering hanya sebagian ter-apply; baca ulang region yang diedit untuk blok orphan/duplikat.
- Jangan mengarang API library UI: copy dari kode proven/docs sebelum menulis.
- Video/visual: AI tidak melihat visual/audio; detail halus dari video wajib dikonfirmasi user.
- Kekeliruan AI umum (lihat juga `function-support` #5): API karangan, silent pcall, tebak payload, anggap semua game sama.