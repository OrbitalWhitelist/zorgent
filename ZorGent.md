# [ZorGent V1.0 Skilfull A.I]

Playbook universal untuk AI yang bekerja lewat executor di game Roblox apa pun.
Satu file lengkap: skill utama, pemetaan hierarchy, aturan penulisan fungsi,
arsitektur gameplay, dan kompilasi dokumentasi resmi Roblox.

Disusun oleh Dozen (Hermes agent). Semua teknik bersifat universal - tidak
terikat satu game, satu use-case, atau satu executor. Sumber: dokumentasi
resmi create.roblox.com, DevForum terverifikasi, dan kode yang terbukti jalan.

## Peta isi
- BAGIAN 1 - ZorGent: environment executor, introspeksi, automation, decompile
- BAGIAN 2 - Game Hierarchy Search: protocol memetakan game apa pun
- BAGIAN 3 - Function Support: aturan fungsi, error surfacing, types, performance
- BAGIAN 4 - Ro-Engineer: arsitektur & gameplay systems
- BAGIAN 5 - Roblox Docs Master: referensi resmi (Luau, remotes, UI, engine API)


============================================================
# BAGIAN 1 - ZorGent (Executor-side, Universal)
============================================================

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

Playbook untuk AI yang bekerja lewat executor di game Roblox apa pun: memetakan environment,
  memahami kapabilitas fungsi (sUNC/UNC + Roblox API), lalu menulis kode yang menyesuaikan
  kapabilitas yang TERSEDIA — untuk semua aspek coding (otomasi, introspeksi state, UI, integration,
  tooling), bukan fokus satu use-case.

Skill pendamping: `game-hierarchy-search` (memetakan hierarchy/remotes), `function-support` (aturan
  penulisan fungsi + error surfacing), `ro-engineer` (arsitektur gameplay).

## When to Use
- Membangun agent/script executor untuk game Roblox apa pun.
- Perlu feasibility check terhadap struktur client game nyata.
- Memilih fungsi env yang tepat untuk introspeksi, state editing, automation, atau persistence.

## 0. Kenali diri sendiri dulu (agent vs chat-only)
Deteksi kapabilitas OWN sebelum menulis:

**JALUR A — Agent penuh** (punya terminal/workspace/file):
- BISA: server sink + tunnel untuk dump, simpan/analisis banyak file, patch-test-loop, cron/monitor,
  linter, decompile offline.
- Gaya: pipeline (dump -> file -> index -> analisis -> patch -> verify), hasil permanen, laporan per
  tahap.

**JALUR B — Chat-only** (tanpa file system):
- TIDAK bisa simpan state; ringkas analisis langsung di jawaban.
- Script yang diberikan self-contained (tanpa asumsi server eksternal; sink opsional bila user
  punya).

Kaidah bersama: sebelum menulis fungsi apa pun, jalankan capability probe dan pilih implementasi
  berdasarkan yang TERSEDIA, bukan yang ideal. Selalu ada fallback.

## 1. Filosofi
- **Server game adalah hukum.** Temukan jalur resmi client game (LocalScript/RemoteEvent milik game)
  dan ikuti persis — jangan mengarang payload yang tidak pernah dikirim client asli.
- **Cari saklar resmi game SEBELUM menulis otomasi sendiri.** Banyak game menyediakan sistem otomasi
  bawaan yang cukup diaktifkan lewat attribute/flag client. Menyalakan sistem milik game lebih aman
  & stabil daripada reimplementasi.
- Bukti > tebakan: klaim perilaku game wajib berbasis dump, observasi remote, atau dokumentasi resmi
  (create.roblox.com / DevForum). Tanpa payload nyata = dump dulu, jangan asumsi.
- Klasifikasi request: (A) client-side OK, (B) perlu emulasi client asli, (C) infeasible client-side
  — katakan jujur.

## 2. Knowledge base fungsi (sUNC + UNC + Roblox API)
Semua fungsi di bawah adalah TOOL UMUM; probe dulu (`rawget(getgenv(), "X") or rawget(_G, "X")`)
  karena tidak semua executor punya semuanya.

### 2a. Environment & identitas
- `getgenv()` -> global executor (persist antar script; tempat flag/konfig).
- `getrenv()` -> global Roblox asli (akses fungsi belum di-hook).
- `identifyexecutor()` -> (nama, versi).
- `getthreadidentity()/setthreadidentity(n)` -> level izin thread (2 = normal, 7 = tinggi); pola:
  turunkan saat operasi yang meniru script game normal, kembali setelahnya.

### 2b. Introspeksi objek runtime
- `getgc(include_tables?)` / `getreg()` -> semua nilai hidup / Lua registry — sumber menemukan
  fungsi, tabel konfigurasi, dan thread yang tidak terlihat di hierarchy.
- `filtergc(type, opts)` -> pencarian presisi (function: Name/Constants/Params; table:
  Keys/Values/Metatable).
- Pasangan `debug.getinfo(f)` / `debug.info(v, "s"/"n"/"l")` -> filter by name/source. GOTCHA:
  fungsi anonim sering tanpa nama; fingerprint lebih andal = `getfunctionhash(f)` (hash bytecode,
  stabil lintas sesi).
- `isexecutorclosure/iscclosure/islclosure/clonefunction` -> identifikasi & salin fungsi.

### 2c. Closures & hook (ubah perilaku)
- `hookfunction(f, replacement)` -> pasang replacement, return ORIGINAL (simpan untuk memanggil
  asli).
- `hookmetamethod(obj, "__namecall"|"__index"|..., hook)` -> intersep semua panggilan method. WAJIB
  `checkcaller()` di dalam hook agar thread sendiri tidak ikut terintersep (infinite loop).
- `newcclosure(f)` -> bungkus jadi C-closure sebelum hook bila dibutuhkan.
- Alternatif ringan: `getsenv(script).NamaFungsi = replacement` (overwrite environment script).

### 2d. Debug — bedah state dalam closure
- `debug.getupvalue/setupvalue(f, i)` -> baca/TULIS upvalue: ubah flag/config script game runtime
  TANPA edit source (jalur perubahan paling aman — ubah data, bukan kode).
- `debug.getconstants/setconstant(f, i, v)` -> baca/tulis konstanta bytecode (string/angka tuning).
- `debug.getproto/getprotos(f, ...)` -> akses fungsi nested yang tidak terekspos.
- `debug.getstack/setstack` -> advanced, hati-hati.
- `getsenv(script)` -> environment script. GOTCHA: hanya GLOBAL functions ada di senv; `local
  function` tidak (pakai getupvalue/getproto).

### 2e. Instance & reflection
- `gethiddenproperty/sethiddenproperty` + `setscriptable` -> property non-scriptable (mis. Source).
- `getinstances()` -> semua instance yang direferensikan client; `getnilinstances()` -> instance
  parent=nil tapi hidup (logic detached yang masih loaded; filter LocalScript/ModuleScript).
- `getcallbackvalue(inst, prop)` -> callback tersembunyi.
- `cloneref(inst)` / `compareinstances` -> referensi yang lolos equality check antar referensi.
- `gethui()` -> container UI aman (tidak dibersihkan engine).

### 2f. Automation triggers (jalur resmi client)
- `fireproximityprompt(pp)`, `fireclickdetector(cd, dist?, ev?)`, `firetouchinterest(a, b, 0|1)` ->
  trigger interaksi fisik secara program. firetouchinterest WAJIB dua fase (touch begin 0 -> gap ->
  touch end 1); beberapa handler hanya jalan di touch end.
- `firesignal(signal, ...)` -> fire semua Lua connections signal (UI automation:
  `firesignal(btn.MouseButton1Click)`; koneksi internal engine TIDAK ikut). Pasangan:
  `getconnections(sig)` inspeksi; fallback: loop `c:Fire(...)`.
- Loop trigger: beri delay, jangan spam.

### 2g. Script content & decompile
- Rantai baca source: `script.Source` -> `decompile(s)` -> `getscriptbytecode(s)` (fallback
  terakhir; identifikasi via `getscripthash`).
- Decompiler eksternal (hasil clean, recover named locals & types): runtime
  `loadstring(game:HttpGet("https://luacid.dev/script.lua"))()` meng-override global `decompile`;
  agent offline POST bytecode raw ke `https://api.luacid.dev/decompile` (octet-stream, keyless,
  ~512KB/file, ~60 req/menit). Options: `_G.DecompilerOptions` (`type_annotations`,
  `generated_names="readable"`). Telemetry mengirim info executor/place — matikan bila game sensitif
  (`_G.DecompilerTelemetry=false`).
- `getloadedmodules()` -> ModuleScript loaded (termasuk parent-nil); `getcallingscripts()` ->
  traceback ownership panggilan.

### 2h. Data, freeze, dan tabel read-only
- `table.freeze(t)` membuat tabel readonly (anti-tamper). Untuk edit: `setreadonly(t, false)`; cek
  `isreadonly(t)`; freeze balik setelah edit. Freeze pada target = blocker untuk edit langsung.
- `getrawmetatable/setrawmetatable/setreadonly/isreadonly` -> bedah metatable (bypass __metatable).
- Edit ModuleScript runtime: (1) module wajib punya `return`; (2) unfreeze bila frozen; (3) WAJIB
  `require(path)` lalu edit tabel yang di-return (instance SAMA yang dipakai game — tabel baru tidak
  berefek); (4) dump struktur module dulu (loop pairs) untuk tahu path persis; (5) reload/reinit
  demi efek tergantung game; (6) pakai `math.huge` bukan `inf`.

### 2i. Network, filesystem, persistence
- `request(opts)`/`http_request` -> HTTP dari executor (Url/Method/Headers/Body) — sink dump,
  webhook, API eksternal.
- `crypt.base64encode/decode` -> payload biner aman sebagai teks.
- `writefile/readfile/listfiles/isfile/loadfile/makefolder/getcustomasset` -> filesystem executor
  (persist lintas sesi).
- `queue_on_teleport(fn)` -> eksekusi lanjut setelah teleport (persist lintas sesi server).
- `getcustomasset(file)` -> asset lokal tanpa rbxassetid publik (hindari asset-blacklist detection);
  UI jangan pakai rbxassetid publik untuk icon.
- `setfpscap(n)`, Drawing.new overlay + `cleardrawcache`.

### 2j. Aturan memilih fungsi (decision guide)
1. Baca state -> Source/decompile > getsenv > debug.getupvalue > getgc/filtergc.
2. Ubah perilaku -> paling aman: setupvalue/setconstant (ubah data) > hookfunction (ganti fungsi) >
  hookmetamethod (intersep global; paling invasif).
3. Trigger aksi game -> jalur resmi dulu: fire* trigger / remote yang client asli pakai / attribute
  flag. Hook hanya untuk observasi/intersep.
4. Persistence -> getgenv (flag sesi) > queue_on_teleport (lintas teleport) > writefile
  (filesystem).
5. Setiap fungsi WAJIB fallback probe + xpcall dengan error tampil (lihat `function-support`).

## 3. Recon protocol (universal)
1. **Env report dulu**: executor, placeId/jobId, player, daftar global tersedia (dengan jumlah
  X/total).
2. **Hierarchy scan per container** — detail lengkap di skill `game-hierarchy-search` (bootstrap ->
  state hub -> multiplexer -> schema discovery). Ringkas: GetDescendants sekali per container,
  kelompokkan ClassName, catat FullName + attributes + RunContext, Value objects/config dump dulu
  (intel termurah).
3. **Dump penuh**: filter container game, skip engine (prefix Rbx*/CoreScript), dedupe FullName,
  skip <2KB kecuali nama mengandung Config/Constant/Setting/Module/Network/Package, sort by size
  DESC (file bernilai mendarat duluan bila sesi putus). `game:GetDescendants()` mentah = puluhan
  ribu noise; filter dulu.
4. **Remote map**: semua Remote* + koneksi via getconnections; dengarkan OnClientEvent satu sesi
  kerja, catat urutan & struktur payload (schema discovery).
5. **Obfuscation**: remote bernama hash biasanya lewat wrapper framework — dehash pakai resolver
  milik game sendiri (clone module -> require -> panggil resolver dengan nama logis dari decompiled
  source), bukan decrypt.

## 4. Sink pipeline (JALUR A)
- Server sink sederhana (http.server + tunnel) dengan inject URL ke script (placeholder dari Host
  header) supaya loadstring tidak stale.
- Payload dump 3 bentuk, server WAJIB handle ketiganya: `{name, class, source}` -> `.lua`; `{name,
  class, bytecode_b64}` -> `.luac.b64`; lainnya -> `meta.json`. Uji loopback ketiga bentuk SEBELUM
  dipakai.
- GET endpoint whitelist per filename; file baru wajib ditambahkan + restart proses server dengan
  kill PID spesifik (jangan blanket-kill).
- Tunnel ephemeral tapi sering survive restart server — cek URL lama dulu.
- Test di game bersama user sebelum share — jangan anggap loader benar dari bacaan kode.

## 5. Gaya printing
- DEFAULT silent: 2 baris sepanjang hidup loader (`[Agent Preview Is Working..]` di awal, `[Agent
  Ready] dumped N/M` di akhir); semua kerja berat di `task.spawn`; detail ke sink, bukan console.
- Verbose bila diminta: header executor/game/globals + angka relatif X/total.
- Error = satu baris `[Agent] FAIL <tahap>: <pesan>` — tidak pernah silent (xpcall + warn).

## Referensi
- [docs-capture.md](references/docs-capture.md): prosedur membangun file referensi gabungan (docs
  master, staging devforum, merge skill sharing).

## 6. Pitfalls (universal)
- Lua hoisting: fungsi `local` dideklarasi setelah pemanggilnya = global nil di pemanggil; error
  yang ditelan pcall = no-op diam. Helper sebelum pemakai; pcall tanpa warn dilarang.
- Hook tanpa `checkcaller()` = infinite loop.
- Instance:Destroy() mengunci Parent + memutus koneksi; pakai Parent=nil untuk reuse.
- Set property DULU, Parent terakhir (biaya replikasi).
- PlayerGui di-clone tiap respawn; UI runtime butuh ResetOnSpawn=false atau re-inject.
- filtergc/getgc di sesi ramai lambat; panggil sekali, simpan hasil.
- Frame-callback priority: script lain yang bind render/heartbeat bisa menulis ulang nilai yang kita
  set tiap frame (input kendaraan/kamera). Bind di `Enum.RenderPriority.Last.Value + 1`,
  `UnbindFromRenderStep` dulu saat re-execute, dan pisahkan log diagnostik 'callback ketimpa' vs
  'data tidak ada'.
- Fisika/ownership: perubahan posisi/fisika pada assembly yang dipegang server TIDAK mereplikasi
  dari client; pastikan client pegang otoritas assembly itu dulu (docs resmi:
  create.roblox.com/docs/physics/network-ownership). Teleport jauh bisa kena validator jalur game —
  pertimbangkan langkah per-segmen.
- State detection: pakai field state authoritative (enum status + id aktif dari payload sync), bukan
  scan string ID di seluruh payload (riwayat/log memicu false positive).
- Flow gate: progres sering ditahan interaksi eksplisit (dialog/prompt/confirm) yang harus dijawab
  client. Jika progress nyangkut di satu titik, cari interaksi yang belum dijawab — bukan bug di
  logic gerak.
- Bootstrap/main script = peta integrasi paling padat; BindableFunction bridge di GUI sering jadi
  introspection surface gratis. Payload capture dari capture tool user = template payload resmi;
  jangan mengarang.
- Verifikasi versi file yang di-serve setelah patch (`curl | grep <marker versi>`) — patch berlapis
  sering hanya sebagian ter-apply; baca ulang region yang diedit untuk blok orphan/duplikat.
- Jangan mengarang API library UI: copy dari kode proven/docs sebelum menulis.
- Video/visual: AI tidak melihat visual/audio; detail halus dari video wajib dikonfirmasi user.
- Kekeliruan AI umum (lihat juga `function-support` #5): API karangan, silent pcall, tebak payload,
  anggap semua game sama.


============================================================
# BAGIAN 2 - Game Hierarchy Search
============================================================

---
name: game-hierarchy-search
description: Use when mapping a Roblox game's hierarchy or remotes.
version: 1.0.0
author: Dozen (Hermes agent)
license: MIT
tags: [roblox, hierarchy, recon, bootstrap, remotes, mapping]
related_skills: [zorgent, function-support, roblox-research]
---

# Game Hierarchy Search (universal)

Peta cara menemukan 'jantung' game Roblox apa pun: bootstrap, state hub, multiplexer aksi. Bukan
  spesifik satu game.

## When to Use
- Mulai kerja di game Roblox baru dan perlu memetakan remotes/controllers sebelum menulis script.
- User memberi payload/log yang tidak cukup dan ada risiko menebak struktur game.
- Perlu menentukan jalur resmi (flag, prompt, client-driven sync) vs jalur infeasible.

## Aturan emas: zero-assumption
- TIDAK PERNAH menulis logic di atas payload/field yang belum terlihat. Kalau user tidak memberi
  payload RemoteEvent, JANGAN menebak strukturnya — tangkap sendiri (hook OnClientEvent dan dump
  payload pertama).
- Setiap nama fungsi/field/path yang dipakai WAJIB berasal dari: (1) kode decompiled yang terbaca,
  (2) dump payload nyata, (3) docs resmi (create.roblox.com/docs). Kalau ketiganya tidak ada, tandai
  sebagai HIPOTESIS dan verifikasi dulu sebelum dipakai.
- Berputar-putar di asumsi = buang waktu. Sumber pasti dulu, baru code.

## Protocol: find the heart
1. **Bootstrap dulu, bukan sisanya.** Main script/Bootstrap adalah peta integrasi paling padat:
  daftar semua controller yang di-require, remote yang di-listen, urutan init. Dari sini langsung
  terlihat struktur tanpa baca semua file.
2. **Temukan state hub**: 1 controller yang menerima snapshot state penuh (mis. dari remote sync)
  dan dipasang ke banyak panel/controller lain. Semua keputusan game mengalir dari sini.
3. **Temukan multiplexer aksi**: 1-2 RemoteEvent/RemoteFunction yang nama aksinya jadi argumen
  string pertama (pola `Remote:InvokeServer("NamaAksi", payload)`).
4. **Schema discovery**: OnClientEvent pertama dari remote state penuh = struktur data gratis. Dump
  payload sekali, petakan field, catat enum status resmi, baru tulis logic di atas field itu.
5. **Introspection surface**: cari BindableFunction bridge di PlayerGui/main gui (sering dinamai
  *Bridge*, OnInvoke nama-nama aksi + `GetSnapshot`). Sering jadi jalur debug state gratis.
6. **Intersaksi fisika**: cari remote yang lapor posisi/state fisika dari client (client-driven
  sync) — itu jalur resmi perubahan posisi tanpa menyentuh fisika.

## Hierarki penyangga umum (di luar remotes)
- **Properties**: state visual/fisik langsung di instance (mis. VehicleSeat.ThrottleFloat).
- **Attributes**: flag gameplay di instance (mis. attribute boolean di LocalPlayer). Cek
  `Instance:GetAttribute()` di decompiled — sering ini switch resmi feature game.
- **UI interaction**: ProximityPrompt/HUD/ScreenGui; prompt = gerbang aksi fisik dekat pemain;
  trigger pakai `fireproximityprompt`.
- **Helper scripts**: controller/ModuleScript yang connect hierarchy — file besar (>=2KB) biasanya
  penting; module yang di-require Bootstrap hampir selalu penting.

## Kehati-hatian (pro/kontra)
- Tiap game beda: validator jalur (anti-off-route/road-guard), rate limit, dan server-authoritative
  check bisa ada atau tidak. Cek dulu di hierarchy sebelum menilai sesuatu 'aman'.
- Kontra approach client-side: game server-authoritative = kategori infeasible; laporkan jujur,
  jangan maksa.
- Pro approach client-side: state flag resmi, field sync client-driven, UI prompt — semua lewat
  jalur yang memang disediakan game.
- Snapshot rule: versi lama adalah snapshot — jangan ditimpa; versi baru per build.


============================================================
# BAGIAN 3 - Function Support
============================================================

---
name: function-support
description: Use when writing agent-side Roblox Luau functions safely.
version: 2.0.0
author: Dozen (Hermes agent)
license: MIT
metadata:
  hermes:
    tags: [roblox, luau, xpcall, functions, types, performance]
    related_skills: [zorgent, game-hierarchy-search, dds-kopdes-patching]
---

# Function Support (universal)
Aturan menulis fungsi agent-side Roblox Luau: error selalu tampak, deklarasi bebas race, types,
  mutability, performance. Sumber: create.roblox.com/docs/luau, devforum (tutorials terverifikasi),
  dan repo referensi /workspace/luau-reference (Roblox-Luau-Reference, 16 sections/136 subsections,
  verified Studio 733).

## When to Use
- Menulis/mereview script Luau hasil kerja agent (UI runtime, driver, helper).
- Men-debug silent failure (pcall tanpa handler) atau konflik render/input.
- Menilai apakah operasi fisika/teleport akan mereplikasi (network ownership).
- Memilih type annotations, compiler directive, atau pattern performa.

## 1. Error WAJIB tampak (ganti pcall -> xpcall)
`pcall` tanpa handler = silent no-op, penyebab bug tersulit dilacak. Standar (docs:
  LuaGlobals.xpcall + debug.traceback):
```lua
local function safe(label, fn, ...)
    return xpcall(fn, function(e)
        warn("[Agent] " .. label .. ": " .. tostring(e) .. "\n" .. debug.traceback(tostring(e), 2))
        return e
    end, ...)
end
local ok, result = safe("snapTo", function() ... end)
```
- Setiap aksi critical wajib print attempt/OK/GAGAL. Tanpa log, satu frame gagal = jam debugging.
- `error(msg, 2)` menyalahkan pemanggil (bukan fungsi itu sendiri) — gunakan untuk validasi argumen.

## 2. Deklarasi bebas race
- Lua hoisting: `local function` dideklarasi SETELAH pemanggilnya tidak dikenal pemanggil (dianggap
  global nil) -> "attempt to call nil" yang ditelan pcall = diam total. Definisikan helper SEBELUM
  dipakai, urut dependensi bawah-ke-atas.
- Satu tanggung jawab per fungsi; loop utama (RenderStep/Heartbeat) hanya baca state + tulis output;
  perubahan state lewat callback UI/event (anti conditional race).

## 3. Penamaan
- camelCase (konvensi Luau docs); noun untuk data, verb untuk aksi (`snapTo`, `getSeat`). Nama bisa
  ditebak tanpa baca body; konsisten satu istilah satu konsep.

## 4. Fakta engine (docs resmi)
- **Network ownership** (create.roblox.com/docs/physics/network-ownership): server default pegang
  semua BasePart; server SELALU pegang anchored; unanchored dekat karakter otomatis milik client.
  PivotTo/teleport pada assembly yang dipegang server TIDAK mereplikasi — pastikan client pegang
  ownership dulu (mis. duduk di seat).
- **Render priority**: script lain yang bind render/heartbeat bisa menulis ulang nilai tiap frame.
  Bind di `Enum.RenderPriority.Last.Value + 1`; `UnbindFromRenderStep` dulu saat re-execute.
- **Scope/functions** (docs/luau): parameter kurang = nil, lebih = diabaikan; colon notation kirim
  self otomatis.
- **ProximityPrompt** = gerbang aksi fisik; trigger: `fireproximityprompt`.

## 5. Kekeliruan AI yang harus diwaspadai (self-knowledge)
- Mengarang nama API/field dari ingatan -> copy dari kode proven atau docs.
- Mengaku paham video/visual; AI hanya baca metadata/transcript.
- Silent pcall / log minim -> selalu surface error.
- Menebak payload remote tanpa dump -> padang asumsi.
- Anggap semua game sama; cek dulu, lapor pro/kontra jujur.

## 6. Mutability (binding vs value)
Sumber: devforum Mutability in Luau + koreksi reply.
- Immutable value (number/string/boolean/function/Vector3/CFrame/Color3/TweenInfo): setiap operasi
  bikin COPY. Mutable (table/buffer/thread/userdata/Instance): original bisa berubah.
- **Bug klasik — mutate binding bukan value**: `local hp = humanoid.Health; hp = hp - dmg` TIDAK
  mengurangi HP (cuma reassign binding, kode diam "berhasil"). Wajib tulis balik ke field:
  `humanoid.Health = math.max(hp - dmg, 0)`.
- Konvensi fungsi: no-mut -> return copy; mut -> jangan return data (kecuali chaining); dokumen
  `(mut)`/`(no_mut)` di params bila tidak obvious.
- Userdata/Instance = reference (makanya `local D = workspace.Destroy; D(workspace)` tetap jalan;
  Instance tidak di-GC selama ada referensi Luau).

## 7. Type annotations & --!strict
Sumber: devforum guide MaximumADHD + kritik post #21 (kontrak tipe).
- `--!strict` di atas script = analyzer ketat (jangan fallback `any`).
- Null types: `Instance?` wajib di-refine (`if x then` / `if not x then return end` / `assert(x)` /
  inline `x and x + 1`) sebelum di-index; Luau narrow otomatis di scope itu.
- `any` = mematikan check (hindari); `unknown` wajib di-`type`/`typeof` dulu; `never` = refinement
  mustahil (dipakai untuk exhaustiveness checking tagged union).
- Concrete types: `typeof(x) == "Instance"` cuma top-level; downcast subclass pakai
  `x:IsA("BasePart")` (juga men-refine).
- Function types: `(A) -> Part?` = fungsi return nullable; `((A) -> Part)?` = nullable function.
  Variadic: `(...: unknown)`; nama di vararg type = syntax error.
- Dictionaries: indexer `{ [Player]: Vector3? }` (key bisa Instance) + `type X = { Field: T }`;
  inline via typecast `{} :: { [number]: T }`.
- OOP pattern contract: `export type Class = typeof(setmetatable({} :: {Field: T}, Mt))` ENFORCE
  kontrak (analyzer membandingkan). Alternatif cast-ke-unknown (`(...) :: unknown :: Type`) TIDAK
  enforce — tidak ada warning saat deviasi; hindari kecuali bug generics+metatables memaksa.
- `typeof()` pada class dengan private fields juga expose yang seharusnya private — untuk public
  API, tulis tipe manual (pola keduanya punya trade-off; pilih sadar).
- Type functions (advanced, new solver): `index<Type,"Key">`, `keyof<Type>`, custom `type function
  f(t: type)` + library `types.*` (unionof/intersectionof/singleton/newfunction/generic) untuk
  autocomplete presisi. Masih ada fitur missing (singleton generics/numbers) — gunakan sadar;
  referensi /workspace/luau-reference.

## 8. Compiler directives (fakta, bukan magic)
Sumber: devforum thread directives + reply verified + bytecode thread.
- `--!native` = native code generation (JIT-style). Worth it HANYA untuk math/loop/data-processing
  heavy; untuk UI/instance/remote calls bedanya tidak signifikan. Platform-dependent; server umumnya
  lebih baik. Desain sistem yang baik > directive.
- `--!optimize 2` = compiler agresif (live experiences sudah level 2; Studio default lebih rendah
  untuk debugging). Efek terukur di bytecode: `pairs/next` loop pakai FORGPREP_NEXT khusus; LOADN
  mengganti LOADK untuk literal kecil dipakai sekali.
- `--!strict` = type checking mode (bukan performance); bisa diset via Workspace property untuk
  semua script.
- Fastcalls: builtin (`math.*`, `table.*`, `type`, `rawget`...) dioptimasi VM skip call overhead;
  operator langsung (`//` IDIV, `#` LENGTH) > pemanggilan fungsi setara.
- Benchmark di bytecode, bukan iman: `os.clock()` + loop besar; hati-hati dead-code elimination.

## 9. Performance facts (terverifikasi)
- String: `..` (CONCAT tunggal) > `string.format` > backtick interpolation (backtick = sugar untuk
  format) — verified via bytecode.
- `a ~= a` lebih cepat 1.5x dari `math.isnan(a)` dalam branching if (isnan ok untuk readability non-
  branch).
- Perulangan table: generalized iteration (`for i,v in t`) + idiom ipairs/pairs/next dikompilasi ke
  bytecode khusus.
- Table internals: array part vs hash part; `#t` adalah border bukan length terjamin — jangan
  berandalkan `#` untuk tabel bercampur key.
- Watch berkelanjutan = CollectionService collections (class/tag filter termurah,
  `:has()`/`>>`/`:in-radius()` sangat mahal); scan sekali = GetDescendants + filter (beda tujuan,
  jangan dicampur).

## 10. Modern syntax (opsional — cek kompatibilitas)
- **Conditional bindings (full release Des 2026)**: `if local x = f() then` (narrow + scope sempit),
  `while local job = table.remove(q) do` (drain loop tanpa break), `if const` (immutable). Limit: 1
  nama 1 value, belum multi-return/compound.
- Gunakan bila environment target mendukung (Studio 733+/live release); executor/luau-lsp lama
  mungkin belum parse — jangan jadikan default tanpa cek.
- `const` binding, string interpolation `` `x {y}` ``, generalized iteration — preferensi gaya, cek
  dulu per environment.

## Referensi
- https://create.roblox.com/docs/luau (functions, scope, tables)
- https://create.roblox.com/docs/physics/network-ownership
- /workspace/luau-reference/ (Roblox-Luau-Reference repo — kamus 16 sections, verified)
- Staging devforum: /workspace/REF_*.md / REF_*_RAW.html (type annotations, type functions,
  bytecode, metatables, mutability, cframe, collections, directives)
- Luau bytecode source: github.com/luau-lang/luau (Common/include/Luau/Bytecode.h)


============================================================
# BAGIAN 4 - Ro-Engineer
============================================================

---
name: ro-engineer
description: "Build, debug, review, and design Roblox/Luau gameplay systems. Use for project
  integration, remotes, persistence, lifecycle, architecture, profiling, or gameplay loops."
---

# Ro-Engineer

Inspect existing project code before proposing systems: relevant scripts,
dependencies, call sites, remotes, persistence, and lifecycle conventions.
Reuse suitable interfaces and libraries. Keep unrelated systems intact; a
small fix does not need a new architecture or a game-design phase.

## Available evidence

- **Studio:** use available MCP capabilities to identify the right place,
  read scripts and callers, edit narrowly, run applicable tests/playtests,
  and inspect console results. Select the target if multiple places are open.
- **ROTEX:** retrieve relevant system/library documentation and interfaces
  before integrating them. Use validation if exposed; report what it checks.
- **Repository:** inspect/edit local project files and use configured tooling.
  Filesystem access does not imply access to the running place.
- **Offline:** use supplied code; state assumptions, placement (service/path
  and Script, LocalScript, or ModuleScript), integration points, and manual tests.

Capabilities can combine. Detect actual tool descriptions and permissions;
names and read/write/validation support vary between MCP implementations.
Installing this skill grants no Studio or ROTEX connection. Before MCP
asset generation, store inserts, image uploads, or saves, follow
[asset compliance](references/asset-compliance.md). Never invent
inspection, execution, or test results. Read [tool modes](references/tool-modes.md)
when choosing a target, connecting tools, or handling partial access.

## Load only needed detail

Start with relevant project files. Load references when their detail is needed;
the table is not a bundle to read in full. Templates are optional.

| Task | Start here |
|---|---|
| Small fix / simple module | Project code; [implementation](workflows/implement.md) if useful |
| Plan requested / substantial multi-system work | [planning](workflows/plan.md) |
| New system / significant architecture change | [system design](workflows/design-system.md), then [pattern selection](references/pattern-selection.md) |
| OOP / composition / ECS | Only the relevant [OOP](references/oop-patterns.md), [composition](references/composition.md), or [ECS](references/ecs.md) reference |
| Remotes / trust boundary | [client/server security](references/client-server-boundaries.md); [transport](references/networking-remotes.md) as needed |
| Replicated state | [state management](references/state-management.md) |
| Cleanup / respawn / streaming | [lifecycle](references/cleanup-lifecycle.md) |
| Performance problem | [performance audit](workflows/performance-audit.md); [pooling](references/object-pooling.md) if relevant |
| Review / validation | [review](workflows/code-review.md) / [testing](references/testing.md) |
| Luau API / typing issue | [Luau conventions](references/luau-modern.md) / [types](references/luau-types.md) |
| Known failure modes | [sharp edges](references/sharp-edges.md) |
| Player loop / reference-game analysis | [loop design](workflows/design-game-loop.md) |
| Retention / onboarding | [incentives](references/player-incentives.md); [retention audit](workflows/retention-audit.md) for a review |
| Generating, inserting, uploading, or saving assets via Studio MCP | [asset compliance](references/asset-compliance.md) (Preview mode by default) |
| Economy / progression / events | [economy](references/progression-economy.md), [economy audit](workflows/economy-audit.md), or [events](references/live-ops-events.md) |

Keep game-design references out of unrelated engineering work. For significant
architecture choices, briefly explain fit, trade-offs, and relevant alternatives.
Consider existing architecture, scale, update rate, target devices, maintenance,
integration cost, and available tests. Counts alone do not justify ECS or pooling.

## Roblox safeguards

- Keep gameplay outcomes, economy, inventory, and grants authoritative on the
  server. Validate untrusted requests for type/shape, finite numbers, bounds,
  ownership, legal state, distance where relevant, and rate limits. Typed
  payloads do not replace runtime validation.
- Make purchase grants idempotent and durable through supported server receipt
  processing. Handle save failures, retries, concurrent requests, session
  ownership, and migrations without losing or duplicating progress.
- Assign resource ownership and lifetimes. End subscriptions, delayed work,
  and instance ownership when their owner ends; reset pooled state before
  reuse. Account for respawn, player departure, and client streaming.
- Prefer typed public interfaces and `--!strict` for new Luau where compatible;
  preserve project contracts. A ModuleScript returns exactly one non-nil value,
  which need not be a table. Use supported APIs and project conventions.
- Check current Roblox policy for paid randomness, trading restrictions, or
  purchase pressure. Preserve honest odds and player choice; avoid manipulative
  pressure, particularly on young players.

Scale planning and validation to risk. Continue authorized implementation;
ask only for material missing requirements or actions outside scope. A plan-only
request ends with the plan. Report changes, checks actually run, and unverified
behavior. Distinguish static review, types, runtime tests, security, and profiling.


============================================================
# BAGIAN 5 - Roblox Docs Master
============================================================

# ROBLOX DOCS MASTER (versi satuan)

Kompilasi dokumentasi resmi create.roblox.com — Luau basics, events/remotes, UI, engine API,
  datatypes, globals.
Dikumpulkan otomatis; tiap section menjaga URL sumbernya. Untuk versi terbaru per halaman, buka URL
  di header section.

## Indeks
1. https://create.roblox.com/docs/luau/scope
2. https://create.roblox.com/docs/luau/tables
3. https://create.roblox.com/docs/luau/numbers
4. https://create.roblox.com/docs/luau/type-checking
5. https://create.roblox.com/docs/luau/functions
6. https://create.roblox.com/docs/luau/variables
7. https://create.roblox.com/docs/luau/operators
8. https://create.roblox.com/docs/luau/strings
9. https://create.roblox.com/docs/scripting/events
10. https://create.roblox.com/docs/reference/engine/classes/RemoteEvent
11. https://create.roblox.com/docs/reference/engine/classes/RemoteFunction
12. https://create.roblox.com/docs/reference/engine/classes/BindableEvent
13. https://create.roblox.com/docs/reference/engine/classes/BindableFunction
14. https://create.roblox.com/docs/reference/engine/classes/ScreenGui
15. https://create.roblox.com/docs/reference/engine/classes/TextButton
16. https://create.roblox.com/docs/reference/engine/classes/GuiObject
17. https://create.roblox.com/docs/reference/engine/classes/TextBox
18. https://create.roblox.com/docs/reference/engine/classes/UIListLayout
19. https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt
20. https://create.roblox.com/docs/reference/engine/classes/UserInputService
21. https://create.roblox.com/docs/reference/engine/classes/CollectionService
22. https://create.roblox.com/docs/reference/engine/classes/DataStoreService
23. https://create.roblox.com/docs/reference/engine/classes/TweenService
24. https://create.roblox.com/docs/reference/engine/classes/RunService
25. https://create.roblox.com/docs/reference/engine/libraries/task [curl]
26. https://create.roblox.com/docs/reference/engine/globals/LuaGlobals
27. https://create.roblox.com/docs/reference/engine/datatypes/Vector3
28. https://create.roblox.com/docs/reference/engine/datatypes/CFrame
29. https://create.roblox.com/docs/reference/engine/classes/Frame
30. https://create.roblox.com/docs/reference/engine/classes/Instance

Total sections: 30

---


---
# SOURCE: https://create.roblox.com/docs/luau/scope
---
# Scope | Documentation - Roblox Creator Hub
URL: https://create.roblox.com/docs/luau/scope

Scope | Documentation - Roblox Creator Hub

# Scope

In scripting, a block of code is the body of a control structure or function. The scope of a
  variable or function is the block of code that can access it, and it can be global or local. All
  blocks can access global variables and functions. A block can access local variables and functions
  in its parent block, but not in any of its child blocks.

Variables and functions have global scope by default, but it's almost always better to declare them
  with local scope because Luau accesses local variables and functions faster than global ones. To
  give a variable or function local scope, put the keyword local before its name when you declare
  it.

Scripts cannot access global and local variables or functions in other scripts. If you want to share
  values and functions between scripts, use ModuleScripts.

local helloWorld = 'Hello World!' local function printHelloWorld() print(helloWorld) end
  printHelloWorld() -- Hello World!

- Block B can access the local variable in block A.
- Block C can access the local variables and functions in blocks A and B.
- Block A cannot access the local variables and functions in blocks B or C.
- Block B cannot access the local variable in block C.

## Global scope

After you declare a global variable or function, any block of code in the same script can access it.
  Variables and functions have global scope unless you declare them with the local keyword.

In the following code, testVar has global scope within the local testFunc() function. When Luau
  calls the testFunc(), it assigns testVar the value 64. The testVar has global scope, so the
  print() function outside testFunc() can access it and print 64.

Example of global functions and variables

local function testFunc() -- local scope testVar = 64 -- global scope end testFunc() print(testVar)
  -- 64

In the following code, the global variable x starts at 0, increments by 1 with each iteration of the
  for loop, and prints again afterward with a final value of 4.

x = 0 -- Global variable "x"

for i = 1, 4 do

 x += 1

 print("Global 'x' = " .. x)

end

print("Global 'x' = " .. x)

--[[ Resulting output:

Global 'x' = 1

Global 'x' = 2

Global 'x' = 3

Global 'x' = 4

Global 'x' = 4

It's easier to declare global variables and functions because you don't need to type as much, but
  global variables and functions have the following disadvantages compared to local ones:

- Luau accesses global variables and functions with a hash lookup, so it's expensive to use in terms
  of performance. Using a global variable in a time-critical loop can make it perform more than 10%
  slower than using a local variable in the same loop.
- Luau disposes of local variables after their scope ends, reducing memory usage.
- You can access global variables and functions within the same script, but not between multiple
  scripts. Therefore, a global variable or function doesn't provide any benefit over an in-scope
  local equivalent, an upvalue, or a shadow.

## Local scope

Luau can only access a local variable or function in the block of code where you declare it.
  Creating a variable with local scope gives you tighter control over when and where its value
  changes.

In the following code, the testFunc() function and testVar variable have local scope. Only the code
  within testFunc() can access the testVar variable. The testVar variable doesn't have a value
  outside testFunc(), so calling print(testVar) within testFunc() prints the value of testVar, but
  calling print(testVar) outside testFunc() prints nil.

local function testFunc() -- local scope local testVar = 64 -- local scope print(testVar) -- 64 end
  testFunc() print(testVar) -- nil

In the following code, the local variable x has value 0 at line 1. As Luau iterates through the for
  loop, a different local variable x has value 1. Then, Luau prints the initial variable x with an
  unchanged value 0.

local x = 0 -- Local variable "x"

for i = 1, 4 do

 local x = 1 -- Different variable "x", local to this "for" loop

 print("Loop 'x' = " .. x)

end

print("Initial 'x' = " .. x)

--[[ Resulting output:

Loop 'x' = 1

Loop 'x' = 1

Loop 'x' = 1

Loop 'x' = 1

Initial 'x' = 0

const variables and functions follow the same scope rules as local ones. You can declare them in any
  block, including inside another function. For more information on const, see Const variables.

### Capture

After you declare and assign a local variable, you can read it in its scope level and functions
  whose scopes is enclosed by the same scope containing the local variable. This technique is known
  as capturing.

In the following code, the function f captures the local variable x. The variable x in f() is an
  upvalue.

local x = 5 local function f() print(x) end f() -- 5 print(x) -- 5

### Shadow

After you declare and assign a local variable, you can read it in its scope level and descendant
  scope levels. If you redeclare and reassign the variable in a descendant scope level, then you
  create a new local variable with the same name but different value from the most previous
  assignment. The new local variable doesn't affect the local variable from the previous assignment.
  This technique, known as shadowing, helps you reuse the name of a variable without reusing its
  value.

In the following code, Luau shadows the variable x. The variable x in f() is a shadow variable.

local x = 5 local function f() local x = 7 print(x) end f() -- 7 print(x) -- 5

You can also redeclare a local variable without assigning a value to it so you can reassign the
  variable in both its scope level and descendant scope levels. Redeclaring a local variable without
  assigning a value to it sets its value to nil.

In the following code, Luau shadows the local variable fruitName in the function getFruitByColor().
  The function redeclares fruitName as a new shadow variable and sets its value to nil. The function
  has a descendant scope level, a for loop, that assigns a value to fruitName. After the for loop,
  the function returns the fruitName shadow variable. Throughout the entire function, fruitName is
  the same local variable that doesn't overwrite the initial fruitName local variable.

local fruitName = "Chocolate"

local fruitTable = {

 Lemon = "Yellow",

 Apple = "Red",

 Orange = "Orange"

}

local function getFruitByColor(color)

 local fruitName

 for key, value in fruitTable do

 if value == color then

 fruitName = key

 return fruitName

local fruit = getFruitByColor("Yellow")

print(fruit) -- Lemon

print(fruit .. ", not " .. fruitName) -- Lemon, not Chocolate

©2026 Roblox Corporation. Roblox, the Roblox logo and Powering Imagination are among our registered
  and unregistered trademarks in the U.S. and other countries.


---
# SOURCE: https://create.roblox.com/docs/luau/tables
---
# Tables | Documentation - Roblox Creator Hub
URL: https://create.roblox.com/docs/luau/tables

Tables | Documentation - Roblox Creator Hub

# Tables

The table data type can store multiple values of any type that isn't nil, including booleans,
  numbers, strings, functions, and other tables. Construct tables with curly braces ({}):

-- Construct an empty table assigned to variable "t" local t = {} print(t) -- {}

You can use a table as an array or dictionary. Arrays use an ordered list of numbers as indices, but
  dictionaries can have numbers, strings, and objects as indices.

For more information on built-in functions for working with tables, see the table library.

## Arrays

An array is an ordered list of values. Arrays are useful for storing collections of data, such as a
  group of players with special permissions.

### Create arrays

To create an array using a Luau table, declare the values in sequential order, separated by commas.

-- Construct an array with three items local testArray = {"A string", 3.14159, true}
  print(testArray)

### Read from arrays

To read from an array, add a pair of square brackets after its reference and specify the index
  number of the element inside ([pos]):

-- Construct an array with three items

local testArray = {"A string", 3.14159, true}

print(testArray [1]) -- A string

print(testArray [2]) -- 3.14159

print(testArray [3]) -- true

Unlike some languages, Luau uses 1-based indexing for arrays, so the first item in the array is [1],
  not [0].

### Write to arrays

To define or rewrite the value of an array at an index, declare the index number in square brackets
  ([index]) followed by = and the value:

local testArray = {"A string", 3.14159, true}

testArray [2] = 12345

testArray [4] = "New string"

print(testArray [2]) --12345

print(testArray [4]) -- New string

### Iterate over arrays

To iterate over an array, you can use a for loop. Because the arrays have numerical indices, you can
  also use a numeric for loop from 1 to the length of the array (#array).

local testArray = {"A string", 3.14159, true, "New string"}

-- Loop using general iteration

for index, value in testArray do

 print(index, value)

-- Iterate using the array length operator (#)

for index = 1, # testArray do

 print(index, testArray [index])

### Insert items

There are two built-in ways to insert an item to the end of an array:

- Pass a reference to the array and the item value to Luau's table.insert() function.
- Add the new item to the array using the array[#array+1] syntax.

local testArray = {"A string", 3.14159}

table. insert(testArray, "New string")

testArray [# testArray+ 1] = "Another new string"

print(testArray [3]) -- New string

print(testArray [4]) -- Another new string

To insert an item between the start and end of an array, include a position value as the second
  argument of table.insert(). This inserts the new item and pushes the following items up one index
  position.

local testArray = {"First item", "Next item"}

table. insert(testArray, 2, "NEW ITEM #2")

print(testArray [1]) -- First item

print(testArray [2]) -- NEW ITEM #2

print(testArray [3]) -- Next item

### Remove items

To remove an item from an array, use table.remove(). This removes the item at the specified position
  and moves any following items back one index position.

local testArray = {"First item", "Next item", "Last item"}

table. remove(testArray, 2)

print(testArray [1]) -- First item

## Dictionaries

Dictionaries are an extension of arrays. Dictionaries store a set of key-value pairs, where the keys
  can be any number, string, or object.

### Create dictionaries

To create a dictionary table, define each key followed by = and the value. Separate each key-value
  pair with a comma:

local testDictionary = { fruitName = "Lemon", fruitColor = "Yellow", sour = true }

The keys for dictionaries can be numbers, strings, and objects. For example, a key may also be an
  Instance. To use objects as keys, declare the key in square brackets ([key]):

local part = Instance. new("Part") local testDictionary = { partType = "Block", [part] = true }

### Read from dictionaries

To read from a dictionary, add a pair of brackets after its reference and specify the key name.
  Directly reference a string key using either (["key"]) or (.key), or instead use a variable value
  ([key]).

local part = Instance. new("Part")

local testDictionary = {

 partType = "Block",

 [part] = true

-- Include quotes for string keys

print(testDictionary ["partType"]) -- Block

-- Or use . to index string keys without spaces

print(testDictionary. partType) -- Block

-- Omit quotes for non-string keys

print(testDictionary [part]) -- true

### Write to dictionaries

To define or rewrite the value of a new or existing dictionary key, declare the key name in brackets
  ([key]) or, if the key is a string, use (.key) followed by = and the value:

local testDictionary = {

 fruitName = "Lemon",

 sour = true

-- Change value of existing keys

testDictionary ["fruitName"] = "Cherry"

testDictionary. sour = false

-- Insert new key-value pair

testDictionary. fruitCount = 10

print(testDictionary. fruitName) -- Cherry

print(testDictionary. sour) -- false

print(testDictionary. fruitCount) -- 10

### Iterate over dictionaries

To iterate over a dictionary, use a for loop:

local testDictionary = {

 fruitName = "Lemon",

 fruitColor = "Yellow",

 sour = true

for key, value in testDictionary do

 print(key, value)

--[[ Resulting output:

fruitName Lemon

sour true

fruitColor Yellow

### Remove key-value pairs

To remove or erase a key-value pair from a dictionary, set its value for a key to nil.

local testDictionary = {

 fruitName = "Lemon",

 fruitColor = "Yellow",

 sour = true

testDictionary. sour = nil

for key, value in testDictionary do

 print(key, value)

--[[ Resulting output:

fruitName Lemon

fruitColor Yellow

## Tables as references

If you store a table in a new variable, Luau doesn't create a copy of that table. Instead, the
  variable becomes a reference, or pointer, to the original table. Any reference to a table reflects
  any changes to the original table:

local originalArray = { 10, 20}

local arrayReference = originalArray

print("Original:", originalArray [1], originalArray [2])

print("Reference:", arrayReference [1], arrayReference [2])

-- Change values in original array

originalArray [1] = 1000

originalArray [2] = 2000

print("Reference:", arrayReference [1], arrayReference [2])

--[[ Resulting output:

Original: 10 20

Reference: 10 20

Reference: 1000 2000

## Clone tables

### Shallow clones

To copy a table without any nested tables, Luau offers the table.clone() method.

local original = { key = "value", engine = "Roblox", playerID = 505306092 } local clone = table.
  clone(original)

### Deep clones

To copy a more complex table with nested tables inside it, you'll need to use a recursive function
  similar to the following:

-- The function used for deep cloning a table

local function deepClone(original)

 -- Define the new table for the copy

 local clone = table. clone(original)

 -- Loop through the original table to check for table values

 -- If a table is found as a value, deep clone it to the key (index)

 for key, value in original do

 if type(value) == "table" then

 clone [key] = deepClone(value)

 end

 -- Return the finalized copy of the deep cloned table

 return clone

With the function in place, you can make a deep copy as follows:

local original = {

 key = "value",

 playerInfo = {

 playerID = 505306092,

 playerName = "PlayerName"

 otherInfo = {

 { 1, 3, 5, 7, 9}

local clone = deepClone(original)

## Freeze tables

Freezing a table makes it read-only, which is useful for creating constant values that you don't
  want to change. Freezing is permanent; there's no "unfreeze" or "thaw" method. To check if a table
  is frozen, use table.isfrozen().

### Shallow freezes

To freeze a table without any nested tables, Luau offers the table.freeze() method.

local target = {

 key = "value",

 engine = "Roblox",

 playerID = 505306092

table. freeze(target)

target. playerID = 1 --> attempt to modify a readonly table

### Deep freezes

To freeze a more complex table with nested tables inside it, use a recursive function similar to the
  following:

local function deepFreeze(target)

 -- Shallow freeze the table

 table. freeze(target)

 -- Check each key of the table and freeze it if it's a table

 for _, value in target do

 -- Make sure the value isn't frozen; if it already is, an error will occur

 if type(value) == "table" and table. isfrozen(value) == false then

 deepFreeze(value)

With the function in place, you can deep freeze a table as follows:

local target = {

 key = "value",

 playerInfo = {

 playerID = 505306092,

 playerName = "PlayerName"

 otherInfo = {

 { 1, 3, 5, 7, 9}

deepFreeze(target)

target. playerInfo. playerID = 1 --> attempt to modify a readonly table

©2026 Roblox Corporation. Roblox, the Roblox logo and Powering Imagination are among our registered
  and unregistered trademarks in the U.S. and other countries.


---
# SOURCE: https://create.roblox.com/docs/luau/numbers
---
# Numbers
English
Feedback
[Edit](https://github.com/Roblox/creator-docs/blob/main/content/en-us/luau/numbers.md)
The number data type, or double , represents a [double-precision (64-bit) floating-
  point](https://wikipedia.org/wiki/Double-precision_floating-point_format) number. Numbers can
  range from -1.7 * 10 ³⁰⁸ to 1.7 * 10 ³⁰⁸ (around 15 digits of precision, positive or negative).

## Signed and unsigned
The sign of the number indicates whether it's positive or negative. For example, 1 is positive and
  -1 is negative. In Luau, the number -0 is equivalent to 0 .
```
print ( 0 == -0 ) --> true

print ( -0 > 1 ) --> false

print ( -0 < 1 ) --> true

print ( -0 > -1 ) --> true

print ( -0 < -1 ) --> false
```

## Number classifications
Luau doesn't distinguish between integers and numbers, but the API reference sometimes distinguishes
  between them to be more specific about how to use each API.

### float
The float number type refers to a real number with a decimal place. In computer science terms, they
  are [single-precision (32-bit) floating-point number](https://wikipedia.org/wiki/Single-
  precision_floating-point_format) , which isn't as precise as double-precision floating-point
  numbers, but is sufficiently precise for most use cases and requires less memory and storage.

### int
The integer number type, or int , refers to a 32-bit whole number, which ranges from -2 ³¹ to 2 ³¹ -
  1. Properties and functions that expect integers may automatically round or raise errors when you
  assign or pass non-integers to them.

### int64
The int64 number type refers to a signed 64-bit integer, which ranges from -2 ⁶³ to 2 ⁶³ - 1. This
  type of integer is common for methods that use ID numbers from the Roblox website.
For example, [Player.UserId](https://create.roblox.com/docs/reference/engine/classes/Player) is an
  int64 , and [MarketplaceService:PromptPurchase()](https://create.roblox.com/docs/reference/engine/
  classes/MarketplaceService) and [TeleportService:Teleport()](https://create.roblox.com/docs/refere
  nce/engine/classes/TeleportService) each expect int64 for the ID arguments.

...

## Operations
You can use logical and relational [operators](https://create.roblox.com/docs/luau/operators) to
  manipulate and compare numbers.
You can also use mathematical functions such as
  [math.sqrt()](https://create.roblox.com/docs/reference/engine/libraries/math) and
  [math.exp()](https://create.roblox.com/docs/reference/engine/libraries/math) in the
  [math](https://create.roblox.com/docs/reference/engine/libraries/math) library and bitwise
  operations in the [bit32](https://create.roblox.com/docs/reference/engine/libraries/bit32)
  library.

## Type introspection
You can determine if a value x is a number by using type(x) or typeof(x) . Both return the string
  number if x is a number.
```
local  testInt  = 5

local  testDecimal  = 9.12761656

local  testString  = "Hello"

print ( type ( testInt ) ) --> number

print ( type ( testDecimal ) ) --> number

print ( type ( testString ) ) --> string

print ( typeof ( testInt ) ) --> number

print ( typeof ( testDecimal ) ) --> number

print ( typeof ( testString ) ) --> string
```

## Round functions
You can round numbers using
  [math.floor()](https://create.roblox.com/docs/reference/engine/libraries/math) ,
  [math.ceil()](https://create.roblox.com/docs/reference/engine/libraries/math) , or
  [math.modf()](https://create.roblox.com/docs/reference/engine/libraries/math) . These functions
  return an integer result if Luau can represent it as an integer. If the number is too large, Luau
  returns it as a float.
* To determine if a number x is an integer, use math.floor(x) == x .
* To round a number down, use
  [math.floor()](https://create.roblox.com/docs/reference/engine/libraries/math) .
* To round a number up, use
  [math.ceil()](https://create.roblox.com/docs/reference/engine/libraries/math) .
* To round a number towards zero, use
  [math.modf()](https://create.roblox.com/docs/reference/engine/libraries/math) .
It also returns the fractional difference of the rounded number as a second result.
```
print ( math . floor ( 3.3 ) ) --> 3

print ( math . floor ( -3.3 ) ) --> -4

print ( math . ceil ( 3.3 ) ) --> 4

print ( math . ceil ( -3.3 ) ) --> -3

print ( math . modf ( 3.3 ) ) --> 3 0.2999999999999998

print ( math . modf ( -3.3 ) ) --> -3 -0.2999999999999998
```
[Terms](https://www.roblox.com/info/terms) · [Privacy](https://www.roblox.com/info/privacy) ·
  [Accessibility](https://www.roblox.com/info/accessibility) ·
  [Support](https://www.roblox.com/info/help)


---
# SOURCE: https://create.roblox.com/docs/luau/type-checking
---
# Type checking
English
[Edit](https://github.com/Roblox/creator-docs/blob/main/content/en-us/luau/type-checking.md)
For the latest and most complete type checking documentation, see [here](https://luau.org/typecheck)
  .
Luau supports a gradual type system through the use of type annotations and type inference. These
  types are used to provide better warnings, errors, and suggestions in the [Script
  Editor](https://create.roblox.com/docs/studio/script-editor) .

## Define a type
Use the type keyword to define your own types:
```
type  Vector2  = { x :  number ,  y :  number }
```

## Inference modes
There are three Luau type inference modes that can be set on the first line of a
  [Script](https://create.roblox.com/docs/reference/engine/classes/Script) :
* --!nocheck — Don't check types.
* --!nonstrict — Only asserts variable types if they are explicitly annotated.
* --!strict — Asserts all types based off the inferred or explicitly annotated type.
The --!nonstrict and --!strict modes control how strict the type checker is with inferring and
  checking types for variables and functions. Any type mismatches in scripts are highlighted in the
  [Script Editor](https://create.roblox.com/docs/studio/script-editor) and surfaced as warnings in
  the [Script Analysis](https://create.roblox.com/docs/studio/script-editor) window.

...

## Types
A type annotation can be defined using the : operator after a local variable, followed by a type
  definition. By default, in nonstrict mode, all variables are assigned the type any .
```
local  foo :  string  = "bar"

local  x :  number  = 5
```
There are four primitive types that can be used in an annotation:
* nil - no value
* boolean - true or false
* number - a numeric value
* string - text
Within Roblox, all classes, data types, and enums have their own types that you can check against:
```
local  somePart :  Part  =  Instance . new ( "Part" )

local  brickColor :  BrickColor  =  somePart . BrickColor

local  material : Enum . Material  =  somePart . Material
```
To make a type optional, use a ? at the end of the annotation:
```
local  foo :  string ? = nil
```

...

## Function typing
Consider the following function:
```
local function add (x, y)

return  x  +  y

end
```
This function adds x to y , but errors if one or both of them is a string. Luau doesn't know that
  this function can only use numbers. To prevent this category of problem, add types to the
  parameters:
```
local function add (x: number, y: number)

return  x  +  y

end
```
Luau now knows that the function takes two numbers and throws a warning if you try to pass anything
  that isn't a number into the function:
```
add ( 5 , 10 )

add ( 5 , "foo" ) -- Type error: string could not be converted into number
```
To define a return type, put a : operator at the end of the function definition:
```
local function add (x: number, y: number) :  number
```
To return multiple types, place the types in parentheses:
```
local function FindSource (script: BaseScript, pattern: string) : ( string ,  number )

return 42 , true -- Type errors

end
```

...

### Define a functional type
```
type  add  = ( x :  number ,  y :  number ) ->  number

type  FindSource  = ( script :  BaseScript ,  pattern :  string ) -> ( string ,  number )
```

...

## Table types
```
type  Car  = {

Speed :  number ,

Drive : ( Car ) -> ( )

}

local function drive (car)

-- Always go the speed limit

end

local  taxi :  Car  = { Speed  = 30 ,  Drive  =  drive }
```

## Variadics
Here's a function that calculates the sum of an arbitrary amount of numbers:
```
local function addLotsOfNumbers (...)

local  sum  = 0

for  _ ,  v  in { ... } do

sum  +=  v

end

return  sum

end
```
As expected, this function can take any value, and the typechecker won't raise a warning if you
  provide an invalid type, such as a string .
```
print ( addLotsOfNumbers ( 1 , 2 , 3 , 4 , 5 ) ) -- 15

print ( addLotsOfNumbers ( 1 , 2 , "car" , 4 , 5 ) ) -- Attempt to add string to number
```
Instead, assign a type to the ... , just like how you assign any other type:
```
local function addLotsOfNumbers (...: number)
```
And now, the second line raises a type error.
```
print ( addLotsOfNumbers ( 1 , 2 , 3 , 4 , 5 ) )

print ( addLotsOfNumbers ( 1 , 2 , "car" , 4 , 5 ) ) -- Type error: string could not be converted into number
```
However, this does not work when writing a functional type definition:
```
type  addLotsOfNumbers  = ( ... :  number ) ->  number   -- Expected type, got ':'
```
Instead, use the syntax ...type to define a variadic type.
```
type  addLotsOfNumbers  = ( ... number ) ->  number
```

...

## Unions and intersections
```
type  numberOrString  =  number  |  string

type  type1  = { foo :  string }

type  type2  = { bar :  number }

type  type1and2  =  type1  &  type2   -- {foo: string} & {bar: number}

local  numString1 :  numberOrString  = true -- Type error

local  numString2 :  type1and2  = { foo  = "hello" ,  bar  = 1 }
```

## Define an inferred type
You can use the typeof function in a type definition for inferred types:
```
type  Car  = typeof ( {

Speed  = 0 ,

Wheels  = 4

} ) --> Car: {Speed: number, Wheels: number}
```
One way to use typeof is to define a metatable type using setmetatable inside the typeof function:


---
# SOURCE: https://create.roblox.com/docs/luau/functions
---
# Functions
English
[Edit](https://github.com/Roblox/creator-docs/blob/main/content/en-us/luau/functions.md)
Functions are [blocks of code](https://create.roblox.com/docs/luau/scope) that you can execute
  multiple times on command. You can also connect them to events or assign them as callbacks .

...

## Basic functions
The body of the function executes when you call the function. To call a function, type its name
  followed by parentheses. You can define a variable to accept the return value or use the return
  value in place of a variable.
```
-- This function has no parameters and returns nil

local function addOneAndTwo ()

local  result  = 1 + 2

print ( result )

end

-- Calling a function without a return

addOneAndTwo ( ) -- 3
```

...

### Parameters
```
-- This function has two parameters: num1 and num2

local function addNumbers (num1, num2)

print ( num1  +  num2 )

end

addNumbers ( 2 , 3 ) -- 5

addNumbers ( 5 , 6 , 7 ) -- 11

addNumbers ( 9 ) -- attempt to perform arithmetic (add) on number and nil
```

...

### Return
```
-- This function returns one return value

local function addNumbers (num1, num2)

local  result  =  num1  +  num2

return  result

end

print ( addNumbers ( 1 , 2 ) ) -- 3

local  seven  = addNumbers ( 3 , 4 )

print ( seven ) -- 7

-- This function returns multiple values: sum and difference

local function addAndSubtract (num1, num2)

local  sum  =  num1  +  num2

local  difference  =  num1  -  num2

return  sum ,  difference

end

-- Calling a function and expecting multiple return values

local  sum ,  difference  = addAndSubtract ( 2 , 3 )

print ( sum ) -- 5

print ( difference ) -- -1
```

...

## Callbacks
### Basic callbacks
```
local  bindableFunction  =  Instance . new ( "BindableFunction" )

bindableFunction . OnInvoke  = function (number)

return 2 *  number

end

print ( bindableFunction : Invoke ( 42 ) ) -- 84
```

...

## Function techniques
### Functions in module scripts
You can reuse functions across multiple scripts by storing them in
  [ModuleScripts](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) . Functions
  are a Luau data type, so you can store them in tables with other data.

### Variadic functions
A variadic function accepts any number of arguments. For example, Globals.LuaGlobals.print() is a
  variadic function.

...

#### Call a variadic function with arrays
```
local  squares  = { 1 , 4 , 9 , 16 , 25 }

print ( "The first 5 square numbers are:" , unpack ( squares ) )

-- The first 5 square numbers are 1 4 9 16 25
```


---
# SOURCE: https://create.roblox.com/docs/luau/variables
---
# Variables

A variable is a name that holds a value. Variable values can be
  [numbers](https://create.roblox.com/docs/luau/numbers),
  [strings](https://create.roblox.com/docs/luau/strings),
  [booleans](https://create.roblox.com/docs/luau/booleans), [data
  types](https://create.roblox.com/docs/reference/engine/datatypes), and more.

## Name variables

Variable names can be any non-reserved string of letters, digits, and underscores that don't start
  with a digit.

```luau
LETTERS   -- valid
a1        -- valid
var_name  -- valid
_test     -- valid

if        -- NOT valid
25th      -- NOT valid
```

Variable names are case-sensitive, so TestVar and TESTVAR are different names. Avoid naming
  variables with an underscore and all uppercase letters, such as _VERSION, because Luau may reserve
  them for internal global variables.

### Best practices

It's best practice to spell out words fully. Abbreviations generally make code easier to write, but
  harder to read. Following common naming practices when naming your variables can help you and
  others understand their meaning or purpose:

- Use PascalCase names for class and enum-like objects.
- Use PascalCase names for all Roblox APIs. camelCase APIs are mostly deprecated.
- Use camelCase names for local variables, member values, and
  [functions](https://create.roblox.com/docs/luau/functions).
- Use LOUD_SNAKE_CASE names for constants, such as const values or other values that you don't
  expect to change.
- Don't capitalize entire acronyms within names. For example, write aJsonVariable or MakeHttpCall.

### Reserved names

Luau reserves the following keywords, so you can't use them to name variables or
  [functions](https://create.roblox.com/docs/luau/functions):

- and
- for
- or
- break
- function
- repeat
- do
- if
- return
- else
- in
- then
- elseif
- local
- true
- end
- nil
- until
- false
- not
- while

## Assign values

To create a variable and assign a value to it, use the = operator. Put the variable on the left of
  the = and the value on the right. If you don't put a value, the value is nil.

Variables can have global or local [scopes](https://create.roblox.com/docs/luau/scope). They have
  global scope by default, but it's almost always better to create them with local scope because
  Luau accesses local variables faster than global ones. To give a variable local scope, put the
  keyword local before a variable's name when you assign a value to it. To give it local scope and
  also prevent reassigning it, use const instead of local. For more information, see
  [Scope](https://create.roblox.com/docs/luau/scope).

```luau
local nilVar
local x = 10
local word = "Hello"
local boolean = true

print(nilVar) -- nil
print(x) -- 10
print(word) -- Hello
print(boolean) -- true
```

### Assign values to multiple variables

You can assign values to multiple variables in one line by separating each variable-value pair with
  a comma. If you have more variables than values, then Luau assigns nil to the extra variables. If
  you have more values than variables, Luau doesn't assign the extra values to any variables.

```luau
local a, b, c = 1, 2, 3
local d, e, f = 4, 5 -- extra variable
local g, h = 7, 8, 9 -- extra value

print(a, b, c) -- 1, 2, 3
print(d, e, f) -- 4, 5, nil
print(g, h) -- 7, 8
```

## Change values

To change a value of a variable, assign another value to it.

```luau
local x, y = 10, 20
print(x) -- 10
print(y) -- 20

x = 1000
y = 2000
print(x) -- 1000
print(y) -- 2000
```

## Const variables

To create a variable that you can't reassign, use const instead of local. Trying to reassign a const
  variable causes an error, including through a [compound assignment
  operator](https://create.roblox.com/docs/luau/operators#compound-assignment) such as +=.

```luau
const MAX_HEALTH = 100

MAX_HEALTH = 50 -- error: cannot reassign a const variable
MAX_HEALTH += 1 -- error: cannot reassign a const variable
```

Like local, const accepts a [type annotation](https://create.roblox.com/docs/luau/type-checking),
  such as const MAX_HEALTH: number = 100.

You can also declare a function with const, which prevents reassigning the name of the function.

```luau
const function addOneAndTwo()
	local result = 1 + 2
	print(result)
end

addOneAndTwo = nil -- error: cannot reassign a const variable
```

const makes the variable itself immutable, not the value that it holds. If a const variable holds a
  [table](https://create.roblox.com/docs/luau/tables), you can still change the contents of the
  table. To make the contents immutable as well, use
  [table.freeze()](https://create.roblox.com/docs/reference/engine/libraries/table#freeze).

```luau
const SETTINGS = { volume = 0 }

SETTINGS.volume = 1 -- ok, changes a value inside the table
SETTINGS = {} -- error: cannot reassign a const variable
```

Unlike the keywords in Reserved names, const is contextual. Luau only treats it as a keyword where
  local is valid, so existing code that uses const as a variable name still works.

```luau
local const = 1
print(const) -- 1

const = 2 -- ok, `const` is a variable name here
```

For more information and edge cases, see the [Luau documentation](https://luau.org/syntax/#const-
  bindings).


---
# SOURCE: https://create.roblox.com/docs/luau/operators
---
# Operators

An operator is a symbol for performing an operation or conditional evaluation.

## Logical

Logical operators return values depending on the boolean values of the given arguments. If an
  argument isn't false or nil, then the operator evaluates it as true. Unlike many other languages,
  Luau considers both zero and the empty string as true. The following table summarizes how logical
  operators behave in [conditionals](/docs/luau/control-structures#if-statements).

| Operator | Descriptions |
|---|---|
| and | Evaluates as true only if both conditions are true |
| or | Evaluates as true if either condition is true |
| not | Evaluates as the opposite of the condition |

### and

The binary operator and returns one of the two arguments. If the first argument evaluates to true,
  then it returns the second argument. Otherwise, it returns the first argument.

```luau
print(4 and 5) -- 5
print(nil and 12) -- nil
print(false and 12) -- false
print(false and true) -- false
print(false and false) -- false
print(true and false) -- false
print(true and true) -- true
```

You can use and to test multiple conditions in [control structures](/docs/luau/control-structures)
  such as [if statements](/docs/luau/control-structures#if-statements) and [while
  loops](/docs/luau/control-structures#while-loops). For example, the following if‑then statement
  tests that two conditions are both true:

```luau
local pasta = true
local tomatoSauce = true

if pasta == true and tomatoSauce == true then
	print("We have spaghetti dinner")
else
	print("Something is missing...")
end
-- Output: We have spaghetti dinner
```

### or

The binary operator or returns one of the two arguments. If the first argument evaluates to true,
  then it returns the first argument. Otherwise, it returns the second argument.

```luau
local y = x or 1
print(y) -- 1 because x doesn't exist and is therefore nil

local d = false
local e = d or 1
print(e) -- 1 because d is false

print(4 or 5) -- 4
print(nil or 12) -- 12
print(false or 12) -- 12
print(false or true) -- true
print(false or false) -- false
print(true or false) -- true
print(true or true) -- true
```

You can use or to perform complex logical tests in [control structures](/docs/luau/control-
  structures). For example, the following if‑then statement tests whether two conditions are true or
  a third condition is true:

```luau
local pasta = false
local tomatoSauce = true
local garlicBread = true

if (pasta == true and tomatoSauce == true) or garlicBread == true then
	print("We have either spaghetti dinner OR garlic bread")
else
	print("Something is missing...")
end

-- Output: We have either spaghetti dinner OR garlic bread
```

### not

The unary operator not returns the opposite boolean value of the argument. If the argument is false
  or nil, then it returns true. Otherwise, it returns false.

```luau
print(not true) -- false
print(not false) -- true
print(not nil) -- true
print(not "text") -- false
print(not 0) -- false
```

You can use the not operator to trigger a conditional or loop if a variable is false or nil.

```luau
local nilVariable  -- Variable is declared but has no value, so it's nil
local falseVariable = false  -- Variable is declared with value of false

if not nilVariable then
	print(nilVariable)  -- Outputs "nil" because nil isn't true
end

if not falseVariable then
	print(falseVariable)  -- Outputs "false" because false isn't true
end
```

You can also use the not operator to test for the opposite of an entire multi-condition statement.
  In the following code sample, the if‑then conditional tests that it's neither true that three is
  greater than four nor is it true that five is greater than four.

```luau
local three = 3
local four = 4
local five = 5

if not (three > four or five < four) then
	print("Three is less than 4 and five is greater than 4.")
end

-- Output: Three is less than 4 and five is greater than 4.
```

## Relational

Relational operators compare two parameters and return a [boolean](/docs/luau/booleans): true or
  false.

| Operator | Description | Example | Associated metamethod |
|---|---|---|---|
| == | Equal to | 3 == 5 → false | __eq |
| ~= | Not equal to | 3 ~= 5 → true | |
| > | Greater than | 3 > 5 → false | |
| < | Less than | 3 < 5 → true | __lt |
| >= | Greater than or equal to | 3 >= 5 → false | |
| <= | Less than or equal to | 3 <= 5 → true | __le |

## Arithmetic

Luau supports the usual binary operators along with exponentiation, modulus, and unary negation.

| Operator | Description | Example | Associated metamethod |
|---|---|---|---|
| + | Addition | 1 + 1 = 2 | __add |
| - | Subtraction | 1 - 1 = 0 | __sub |
| * | Multiplication | 5 * 5 = 25 | __mul |
| / | Division | 10 / 5 = 2 | __div |
| // | Floor Division | 10 // 4 = 2 -10 // 4 = -3 | __idiv |
| ^ | Exponentiation | 2 ^ 4 = 16 | __pow |
| % | Modulus | 13 % 7 = 6 | __mod |
| - | Unary negation | -2 = 0 - 2 | __unm |

## Compound assignment

You can use compound assignment operators to set a variable equal to the result of an operation
  where the first parameter is the variable's current value.

The operation in a compound assignment occurs once. For example, if an expression generates a random
  index in a table, Luau uses the same index for both the operation and the assignment.

In the following examples, suppose local x = 3.

| Operator | Operation | Example | New Value of x |
|---|---|---|---|
| += | Addition | x += 2 | 5 |
| -= | Subtraction | x -= 2 | 1 |
| *= | Multiplication | x *= 2 | 6 |
| /= | Division | x /= 2 | 1.5 |
| //= | Floor Division | x //= 2 | 1 |
| %= | Modulus | x %= 2 | 1 |
| ^= | Exponentiation | x ^= 2 | 9 |
| ..= | Concatenation | x ..= " World!" | "3 World!" |

## Miscellaneous

Miscellaneous operators include concatenation and length.

| Operator | Description | Example | Associated metamethod |
|---|---|---|---|
| .. | Concatenates two strings | print("Hello " .. "World!") | __concat |
| # | Length of table | If tableVar = {1, 2, 3}, then #tableVar == 3. | __len |


---
# SOURCE: https://create.roblox.com/docs/luau/strings
---
# Strings

The string data type is a sequence of characters, such as letters, numbers, and symbols. It's the
  data type for storing most text-based information.

## Declare strings

To declare a string variable, put quotes around the characters. It's more common to use double
  quotes ("), but single quotes (') also work. If you want to include a single or double quote in
  your string, enclose your string in the other type of quote, or use an escaped quote.

```luau
local string1 = "Hello world!"
print(string1)  --> Hello world!

local string2 = 'Hello "world"!'
print(string2)  --> Hello "world"!
```

To include both single and double quotes in a string, or to create multi-line strings, declare them
  using double brackets:

```luau
local string1 = [[Hello
world!
Hello "world"!
Hello 'world'!]]

print(string1)
--> Hello
--> world!
--> Hello "world"!
--> Hello 'world'!
```

If necessary, you can nest multiple brackets inside a string using the same number of equal signs in
  both the beginning and ending bracket:

```luau
local string1 = [=[Hello
[[world!]]
]=]

print(string1)
--> Hello
--> [[world!]]
```

## Combine strings

To combine strings, concatenate them with two dots (..). Concatenating strings doesn't insert a
  space between them, so you'll need to include space(s) at the end/beginning of a
  preceding/subsequent string, or concatenate a space between the two strings.

```luau
local hello = "Hello"
local helloWithSpace = "Hello "
local world = "world!"

local string1 = hello .. world
local string2 = helloWithSpace .. world
local string3 = hello .. " " .. world

print(string1)  --> Helloworld!
print(string2)  --> Hello world!
print(string3)  --> Hello world!
```

Note that the print() command takes multiple arguments and combines them with spaces, so you can use
  , instead of .. to yield spaces in print() outputs.

```luau
local hello = "Hello"
local world = "world"
local exclamationMark = "!"

print(hello .. world .. exclamationMark)  --> Helloworld!
print(hello, world .. exclamationMark)  --> Hello world!
print(hello, world, exclamationMark)  --> Hello world !
```

## Convert strings

To convert a string to a number, use the
  [tonumber()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#tonumber)
  function. If the string doesn't have a number representation,
  [tonumber()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#tonumber) returns
  nil.

```luau
local numericString = "123"
print(tonumber(numericString))  --> 123

local alphanumericString = "Hello123"
print(tonumber(alphanumericString))  --> nil
```

## Escape strings

To escape a double- or single-quote string declaration and embed almost any character, put a
  backslash (\) before the character. For example:

- To embed a single quote in a single-quote string, use \'.
- To embed a double quote in a double-quote string, use \".

```luau
local string1 = 'Hello \'world\'!'
print(string1)  --> Hello 'world'!

local string2 = "Hello \"world\"!"
print(string2)  --> Hello "world"!
```

Certain characters following backslashes produce special characters rather than escaped characters:

- To embed a new line, use \n.
- To embed a horizontal tab, use \t.

```luau
local string1 = "Hello\nworld!"
print(string1)
--> Hello
--> world!

local string2 = "Hello\tworld!"
print(string2)  --> Hello	world!
```

## String interpolation

Luau supports string interpolation, a feature that lets you insert expressions into strings. Use
  backticks (`) to declare an interpolated string, then add expressions inside of curly brackets:

```luau
local world = "world"

local string1 = `Hello {world}!`
print(string1)  --> Hello world!
```

Although variables are the most common usage, you can use any expression, including math:

```luau
local world = "world"
local number = 1
local letters = {"w", "o", "r", "l", "d"}

local string1 = `Hello {world}, {number} time!`
local string2 = `Hello {world}, {number + 1} times!`
local string3 = `Hello {table.concat(letters)} a third time!`

print(string1)  --> Hello world, 1 time!
print(string2)  --> Hello world, 2 times!
print(string3)  --> Hello world a third time!
```

Standard escape rules apply for backticks, curly brackets, and backslashes:

```luau
local string1 = `Hello \`\{world\}\`!`
print(string1)  --> Hello `{world}`!
```

## Math conversion

If you perform math operations on a string, Luau automatically converts the string to a number. If
  the string doesn't have a number representation, it throws an error.

```luau
print("55" + 10)  --> 65
print("55" - 10)  --> 45
print("55" * 10)  --> 550
print("55" / 10)  --> 5.5
print("55" % 10)  --> 5
print("Hello" + 10)	 --> print("Hello" + 10):1: attempt to perform arithmetic (add) on string and number
```

## Comparisons

Strings can be compared using the <, <=, > and >= operators which compare using lexicographical
  order based on the ASCII codes of each character in a string. This will result in numbers in
  strings not being compared correctly, for example, "100" will be less than "20", since the bytes
  "0" and "1" have lower ASCII codes than byte "2".

```luau
print("Apple" < "apple") --> true
print("Banana" < "apple") --> true (B is before a in ASCII)
print("number100" < "number20") --> true
```

## String pattern reference

A string pattern is a combination of characters that you can use with
  [string.match()](https://create.roblox.com/docs/reference/engine/libraries/string#match),
  [string.gmatch()](https://create.roblox.com/docs/reference/engine/libraries/string#gmatch), and
  other functions to find a piece, or substring, of a longer string.

### Direct matches

You can use direct matches in a Luau function like
  [string.match()](https://create.roblox.com/docs/reference/engine/libraries/string#match), except
  for magic characters. For example, these commands look for the word Roblox within a string:

```luau
local match1 = string.match("Welcome to Roblox!", "Roblox")
local match2 = string.match("Welcome to my awesome game!", "Roblox")
print(match1)  --> Roblox
print(match2)  --> nil
```

### Character classes

Character classes are essential for more advanced string searches. You can use them to search for
  something that isn't necessarily character-specific but fits within a known category (class),
  including letters, digits, spaces, punctuation, and more.

The following table shows the official character classes for Luau string patterns:

| Class | Represents | Example Match |
|---|---|---|
| . | Any character | 32kasGJ1%fTlk?@94 |
| %a | An uppercase or lowercase letter | aBcDeFgHiJkLmNoPqRsTuVwXyZ |
| %l | A lowercase letter | abcdefghijklmnopqrstuvwxyz |
| %u | An uppercase letter | ABCDEFGHIJKLMNOPQRSTUVWXYZ |
| %d | Any digit (number) | 0123456789 |
| %p | Any punctuation character | !@#;,. |
| %w | An alphanumeric character (either a letter **or** a number) | aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456789 |
| %s | A space or whitespace character | , \n, and \r |
| %c | A special [control character](https://wikipedia.org/wiki/Control_character) | |
| %x | A hexadecimal character | 0123456789ABCDEF |
| %z | The NULL character (\0) | |

For single-letter character classes such as %a and %s, the corresponding uppercase letter represents
  the "opposite" of the class. For instance, %p represents a punctuation character while %P
  represents all characters except punctuation.

### Magic characters

There are 12 "magic characters" which are reserved for special purposes in patterns:

| $ | % | ^ | * | ( | ) |
|---|---|---|---|---|---|
| . | [ | ] | + | - | ? |

You can escape and search for magic characters using the % symbol. For example, to search for
  roblox.com, escape the . (period) symbol by preceding it with a % as in %..

```luau
-- "roblox.com" matches "roblox#com" because the period is interpreted as "any character"
local match1 = string.match("What is roblox#com?", "roblox.com")
print(match1)  --> roblox#com

-- Escape the period with % so it is interpreted as a literal period character
local match2 = string.match("I love roblox.com!", "roblox%.com")
print(match2)  --> roblox.com
```

### Anchors

You can search for a pattern at the beginning or end of a string by using the ^ and $ symbols.

```luau
local start1 = string.match("first second third", "^first")  -- Matches because "first" is at the beginning
print(start1)  --> first

local start2 = string.match("third second first", "^first")  -- Doesn't match because "first" isn't at the beginning
print(start2)  --> nil

local end1 = string.match("first second third", "third$")  -- Matches because "third" is at the end
print(end1)  --> third

local end2 = string.match("third second first", "third$")  -- Doesn't match because "third" isn't at the end
print(end2)  --> nil
```

You can also use both ^ and $ together to ensure a pattern matches only the full string and not just
  some portion of it.

```luau
-- Using both ^ and $ to match across a full string
local match1 = string.match("Roblox", "^Roblox$")  -- Matches because "Roblox" is the entire string (equality)
print(match1)  --> Roblox

local match2 = string.match("I play Roblox", "^Roblox$")  -- Doesn't match because "Roblox" isn't at the beginning AND end
print(match2)  --> nil

local match3 = string.match("I play Roblox", "Roblox")  -- Matches because "Roblox" is contained within "I play Roblox"
print(match3)  --> Roblox
```

### Class modifiers

By itself, a character class only matches one character in a string. For instance, the following
  pattern ("%d") starts reading the string from left to right, finds the first digit (2), and stops.

```luau
local match = string.match("The Cloud Kingdom has 25 power gems", "%d")
print(match)  --> 2
```

You can use modifiers with any character class to control the result:

| Quantifier | Meaning |
|---|---|
| + | Match 1 or more of the preceding character class |
| - | Match as few of the preceding character class as possible |
| * | Match 0 or more of the preceding character class |
| ? | Match 1 or less of the preceding character class |
| %n | For n between **1** and **9**, matches a substring equal to the nth captured string. |
| %bxy | The balanced capture matching x, y, and everything between (for example, %b() matches a pair of parentheses and everything between them) |

Adding a modifier to the same pattern ("%d+" instead of "%d"), outputs 25 instead of 2:

```luau
local match1 = string.match("The Cloud Kingdom has 25 power gems", "%d")
print(match1)  --> 2

local match2 = string.match("The Cloud Kingdom has 25 power gems", "%d+")
print(match2)  --> 25
```

### Class sets

Sets should be used when a single character class can't do the whole job. For instance, you might
  want to match both lowercase letters (%l) and punctuation characters (%p) using a single pattern.

Sets are defined by brackets [] around them. In the following example, notice the difference between
  using a set ("[%l%p]+") and not using a set ("%l%p+").

```luau
local match1 = string.match("Hello!!! I am another string.", "[%l%p]+")  -- Set
print(match1)  --> ello!!!

local match2 = string.match("Hello!!! I am another string.", "%l%p+")  -- Non-set
print(match2)  --> o!!!
```

The first command (set) tells Luau to find both lowercase characters and punctuation. With the +
  quantifier added after the entire set, it finds all of those characters (ello!!!), stopping when
  it reaches the space.

In the second command (non-set), the + quantifier only applies to the %p class before it, so Luau
  grabs only the first lowercase character (o) before the series of punctuation (!!!).

Like character classes, sets can be "opposites" of themselves. This is done by adding a ^ character
  at the beginning of the set, directly after the opening [. For instance, "[%p%s]+" represents both
  punctuation and spaces, while "[^%p%s]+" represents all characters except punctuation and spaces.

Sets also support ranges which let you find an entire range of matches between a starting and ending
  character. This is an advanced feature which is outlined in more detail on the [Lua 5.1
  Manual](https://www.lua.org/manual/5.1/manual.html#5.4.1).

### String captures

String captures are sub-patterns within a pattern. These are enclosed in parentheses () and are used
  to get (capture) matching substrings and save them to variables. For example, the following
  pattern contains two captures, (%a+) and (%d+), which return two substrings upon a successful
  match.

```luau
local pattern = "(%a+)%s?=%s?(%d+)"

local key1, val1 = string.match("TwentyOne = 21", pattern)
print(key1, val1)  --> TwentyOne 21

local key2, val2 = string.match("TwoThousand= 2000", pattern)
print(key2, val2)  --> TwoThousand 2000

local key3, val3 = string.match("OneMillion=1000000", pattern)
print(key3, val3)  --> OneMillion 1000000
```

The ? quantifier that follows both of the %s classes is a safe addition because it makes the space
  on either side of the = sign optional. That means the match succeeds if one (or both) spaces are
  missing around the equal sign.

In the [string.gsub()](https://create.roblox.com/docs/reference/engine/libraries/string#gsub)
  function, you can include capture groups in the replacement string using %1, %2, %3, etc., up to
  %9. Even though Luau supports up to 32 capture groups before throwing an error, you can only
  reference the first nine with this syntax:

```luau
local str = "love2play Roblox"
local pattern = "(%w+)(%d+)(%w+)%s+(%w+)"
local replacement = "I %1 %2 %3 %4!"

local result = string.gsub(str, pattern, replacement)
print(result) --> I love 2 play Roblox!
```

You can also nest string captures:

```luau
local places = "The Cloud Kingdom is heavenly, The Forest Kingdom is peaceful"
local pattern = "(The%s(%a+%sKingdom)[%w%s]+)"

for description, kingdom in string.gmatch(places, pattern) do
	print(description)
	print(kingdom)
end
--> The Cloud Kingdom is heavenly
--> Cloud Kingdom
--> The Forest Kingdom is peaceful
--> Forest Kingdom
```

This pattern search works as follows:

The [string.gmatch()](https://create.roblox.com/docs/reference/engine/libraries/string#gmatch)
  iterator looks for a match on the entire "description" pattern defined by the outer pair of
  parentheses. This stops at the first comma and captures the following:

| # | Pattern | Capture |
|---|---|---|
| **1** | (The%s(%a+%sKingdom)[%w%s]+) | The Cloud Kingdom is heavenly |

Using its successful first capture, the iterator then looks for a match on the "kingdom" pattern
  defined by the inner pair of parentheses. This nested pattern simply captures the following:

| # | Pattern | Capture |
|---|---|---|
| **2** | (%a+%sKingdom) | Cloud Kingdom |

The iterator then backs out and continues searching the full string, capturing the following:

| # | Pattern | Capture |
|---|---|---|
| **3** | (The%s(%a+%sKingdom)[%w%s]+) | The Forest Kingdom is peaceful |
| **4** | (%a+%sKingdom) | Forest Kingdom |

In addition to all of the above, there is a special case with an empty capture (()). If a capture is
  empty, then the position in the string will be captured:

```luau
local match1 = "Where does the capture happen? Who knows!"
local match2 = "This string is longer than the first one. Where does the capture happen? Who knows?!"

local pattern = "()Where does the capture happen%? Who knows!()"

local start1, finish1 = string.match(match1, pattern)
print(start1, finish1)  --> 1 42

local start2, finish2 = string.match(match2, pattern)
print(start2, finish2)  --> 43 84
```

These special captures may be nested like normal ones:

```luau
local places = "The Cloud Kingdom is heavenly, The Forest Kingdom is peaceful."
local pattern = "The (%a+()) Kingdom is %a+"

for kingdom, position in string.gmatch(places, pattern) do
	print(kingdom, position)
end
--> Cloud 10
--> Forest 42
```

The returned values are unusual in that they are numbers rather than strings:

```luau
local match = "This is an example"
local pattern = "This is an ()example"

local position = string.match(match, pattern)
print(typeof(position))  --> number
```


---
# SOURCE: https://create.roblox.com/docs/scripting/events
---
# Events

Events are occurrences within your game that you can listen for and respond to. Many Roblox services
  and objects have built-in events that automatically fire in response to specific actions or
  changes.

For example, a player's
  [Character](https://create.roblox.com/docs/reference/engine/classes/Player#Character) touching a
  [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart) automatically fires a
  [Touched](https://create.roblox.com/docs/reference/engine/classes/BasePart#Touched) event. Each
  time a player joins your game, the
  [Players.PlayerAdded](https://create.roblox.com/docs/reference/engine/classes/Players#PlayerAdded)
  event fires.

Due to the sheer number of events and client-server architecture, Roblox scripting is often referred
  to as event-driven. This approach is different from many other game engines, which emphasize
  running code on a frame-by-frame basis.

You don't have to listen for events or take any action in response to them, but the events are
  firing and available nevertheless. When you do want to respond to an event, you connect a function
  to it.

## Connect functions to events

You connect a function to an event using
  [Connect()](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptSignal#Connect) to
  execute code each time the event fires. Most events pass arguments to their connected functions.
  For example, the
  [BasePart.Touched](https://create.roblox.com/docs/reference/engine/classes/BasePart#Touched) event
  passes the object that touched the part (such as a left hand or car wheel), and the
  [Players.PlayerAdded](https://create.roblox.com/docs/reference/engine/classes/Players#PlayerAdded)
  event passes the [Player](https://create.roblox.com/docs/reference/engine/classes/Player) that
  joined your game.

The following code sample demonstrates how to connect a function named onPartTouched() to the
  [Touched](https://create.roblox.com/docs/reference/engine/classes/BasePart#Touched) event of a
  part:

```luau
-- Assumes the script is parented to the part
local part = script.Parent

-- The function you want to run
local function onPartTouched(object)
	print("Part was touched by", object:GetFullName())
end

-- Connect the function to the part's Touched event
part.Touched:Connect(onPartTouched)
```

You can also connect [anonymous functions](https://create.roblox.com/docs/luau/functions#anonymous-
  functions) to events when you want to use variables in the parent scope and don't need to use the
  function elsewhere. For example, this code sample avoids the awkward intermediary function from
  the similar sample in [Services](https://create.roblox.com/docs/scripting/services):

```luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SaveManager = require(ReplicatedStorage:WaitForChild("SaveManager"))

local function saveProgress(character)
	local position = character:FindFirstChild("HumanoidRootPart").Position
	SaveManager.saveData(character, position)
end

-- Anonymous function that calls saveProgress() when a character is removed
-- from the game (in this case, when the player leaves).
Players.PlayerAdded:Connect(function(player)
	player.CharacterRemoving:Connect(saveProgress)
end)
```

## Disconnect functions from events

The [Connect()](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptSignal#Connect)
  method returns an [RBXScriptConnection](https://create.roblox.com/docs/reference/engine/datatypes/
  RBXScriptConnection) object. If you connect a function to an event, but don't want to call the
  function the next time an event fires (such as after some condition is met), disconnect it by
  calling [Disconnect()](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptConnecti
  on#Disconnect) on the [RBXScriptConnection](https://create.roblox.com/docs/reference/engine/dataty
  pes/RBXScriptConnection) object.

The following code sample shows how to connect and disconnect a function from the
  [Part.Touched](https://create.roblox.com/docs/reference/engine/classes/BasePart#Touched) event:

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace.Part
local targetPart = Workspace.TargetPart

-- Declare an empty placeholder variable for the connection
local connection

local function onPartTouched(otherPart)
	if otherPart == targetPart then
		print("The part hit the target!")
		-- Disconnect the connection
		connection:Disconnect()
	end
end

-- Connect the above function to the Touched event
connection = part.Touched:Connect(onPartTouched)
```

## Wait for events to fire

If you want a script to yield until a specific event fires, use the
  [Wait()](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptSignal#Wait) method.
  This method returns the event's arguments, which you can assign to variables for later use:

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace.Part
local touchedPart = part.Touched:Wait()
print("The part was touched by", touchedPart:GetFullName())
```

## Other types of events

- [Bindable events](https://create.roblox.com/docs/scripting/events/bindable) let you communicate
  between scripts on the same side of the client-server boundary.
- [Remote events](https://create.roblox.com/docs/scripting/events/remote) let you communicate across
  the client-server boundary.
- [Deferred engine events](https://create.roblox.com/docs/scripting/events/deferred) defer event
  handlers until certain resumption points.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/RemoteEvent
---
![RemoteEvent](https://assets.create.roblox.com/docs/774be26093884901a2cbd6a558c0f2ad63af0d9e/assets
  /engine-reference-icons/RemoteEvent-Dark.webp)RemoteEvent

An object which facilitates asynchronous, one-way communication across the client-server boundary.
  Scripts firing a
  [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) do not yield.

The RemoteEvent object facilitates asynchronous, one-way communication across the [client-
  server](https://create.roblox.com/docs/projects/client-server) boundary without yielding for a
  response. This communication can be directed from one client to the server, from the server to a
  specific client, or from the server to all clients.

In order for both the server and clients to access a
  [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) instance, it
  must be in a place where both sides can see it, such as
  [ReplicatedStorage](https://create.roblox.com/docs/reference/engine/classes/ReplicatedStorage),
  although in some cases it's appropriate to store it in
  [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace) or inside a
  [Tool](https://create.roblox.com/docs/reference/engine/classes/Tool).

If no connected listener exists to handle an event, you might see a Remote event invocation
  discarded error in the log to indicate that the event was discarded and that you need to implement
  either OnClientEvent or OnServerEvent. Unlike [UnreliableRemoteEvents](https://create.roblox.com/d
  ocs/reference/engine/classes/UnreliableRemoteEvent),
  [RemoteEvents](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) buffer a large
  number of events before throwing this error.

If you need the result of the call, you should use a
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) instead.
  Otherwise a remote event is recommended since it will minimize network traffic/latency and won't
  yield the script to wait for a response.

See [Remote events and callbacks](https://create.roblox.com/docs/scripting/events/remote) for code
  samples and further details.

#### Throttling

Remote events are subject to rate limits when sent from the client to the server with the
  [FireServer()](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#FireServer)
  method. [RemoteEvents](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) and [U
  nreliableRemoteEvents](https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEve
  nt) both have a limit of approximately 500 requests per second, per client. This limit is shared
  among all remote events of the same type. To avoid throttling and latency issues, limit recurring
  remote events whenever possible.

#### Parameter limitations

Any type of Roblox object ([Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), etc.) can be passed
  as a parameter when a
  [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) is fired, as
  well as Luau types such as numbers, strings, and booleans, although you should carefully explore
  the [limitations](https://create.roblox.com/docs/scripting/events/remote#argument-limitations).

API Reference

Methods

FireAllClients

RemoteEvent:FireAllClients(arguments:[Tuple](https://create.roblox.com/docs/luau/tuples)):()

Returns
()

Fires the
  [OnClientEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#OnClientEvent)
  event for each connected client. Unlike
  [FireClient()](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#FireClient),
  this event does not take a target
  [Player](https://create.roblox.com/docs/reference/engine/classes/Player) as the first argument,
  since it fires to multiple clients. Since this method is used to communicate from the server to
  clients, it only works when used in a
  [Script](https://create.roblox.com/docs/reference/engine/classes/Script).

FireClient

RemoteEvent:FireClient(

):()

Returns
()

Fires the
  [OnClientEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#OnClientEvent)
  event for the specific client in the required
  [Player](https://create.roblox.com/docs/reference/engine/classes/Player) argument. Since this
  method is used to communicate from the server to a client, it only works when used in a
  [Script](https://create.roblox.com/docs/reference/engine/classes/Script).

FireServer

Fires the
  [OnServerEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#OnServerEvent)
  event on the server from one connected client.

RemoteEvent:FireServer(arguments:[Tuple](https://create.roblox.com/docs/luau/tuples)):()

Returns
()

Fires the
  [OnServerEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent#OnServerEvent)
  event on the server from one client. Connected events receive the
  [Player](https://create.roblox.com/docs/reference/engine/classes/Player) argument of the firing
  client. Since this method is used to communicate from a client to the server, it only works when
  used in a client script.

Events


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/RemoteFunction
---
![RemoteFunction](https://assets.create.roblox.com/docs/ce2ac23457e1703885799d21055e1b44c0231eef/ass
  ets/engine-reference-icons/RemoteFunction-Dark.webp)RemoteFunction

An object which facilitates synchronous, two-way communication across the client-server boundary.
  Scripts invoking a
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) yield
  until they receive a response from the recipient.

The RemoteFunction object facilitates synchronous, two-way communication across the [client-
  server](https://create.roblox.com/docs/projects/client-server) boundary. You can use it to define
  a custom callback function and invoke it manually by calling [RemoteFunction:InvokeClient()](https
  ://create.roblox.com/docs/reference/engine/classes/RemoteFunction#InvokeClient) or [RemoteFunction
  :InvokeServer()](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction#InvokeServ
  er). The code invoking the function yields until it receives a response from the recipient.

In order for both the server and clients to access a
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) instance,
  it must be in a place where both sides can see it, such as
  [ReplicatedStorage](https://create.roblox.com/docs/reference/engine/classes/ReplicatedStorage),
  although in some cases it's appropriate to store it in
  [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace) or inside a
  [Tool](https://create.roblox.com/docs/reference/engine/classes/Tool).

If the result is not needed, it is recommended that you use a
  [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) instead, since
  its call is asynchronous and doesn't need to wait for a response to continue execution. See
  [Remote Events and Callbacks](https://create.roblox.com/docs/scripting/events/remote) for code
  samples and further details on
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction).

#### Streaming Precautions

Note that if an invoked
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) creates
  an instance on the server, there is no guarantee that it exists on the client when the function
  returns. This is particularly important in places where instance
  [streaming](https://create.roblox.com/docs/workspace/streaming) is enabled and when the created
  instances are [BaseParts](https://create.roblox.com/docs/reference/engine/classes/BasePart) or
  [Models](https://create.roblox.com/docs/reference/engine/classes/Model), since parts that are far
  away from the player's character may not be streamed to the client, and models that are
  [Atomic](https://create.roblox.com/docs/reference/engine/enums/ModelStreamingMode) depend on
  whether their parts are streamed. Even if a model is
  [Persistent](https://create.roblox.com/docs/reference/engine/enums/ModelStreamingMode), there may
  be some delay between the creation of the model and when it is replicated to the client.

#### Parameter Limitations

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter when a
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) is
  invoked, as well as Luau types such as numbers, strings, and booleans, although you should
  carefully explore the
  [limitations](https://create.roblox.com/docs/scripting/events/remote#argument-limitations).

API Reference

Methods

InvokeClient

Invokes the [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction)
  which in turn calls the [OnClientInvoke](https://create.roblox.com/docs/reference/engine/classes/R
  emoteFunction#OnClientInvoke) callback. Since this method is used to communicate from the server
  to a client, it will only work when used in a
  [Script](https://create.roblox.com/docs/reference/engine/classes/Script).

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter to [InvokeClient()](https://create.roblox.com/docs/reference/engine/classes/
  RemoteFunction#InvokeClient), as well as Luau types such as numbers, strings, and booleans,
  although you should carefully explore the
  [limitations](https://create.roblox.com/docs/scripting/events/remote#argument-limitations).

See [Remote Events and Callbacks](https://create.roblox.com/docs/scripting/events/remote) for code
  samples and further details on
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction).

#### Warning

In practice, the server does not often invoke the client, as clients typically do not have
  information that the server doesn't have, and actions that only a client can take, such as
  displaying a GUI, typically do not require a callback. As such, [RemoteEvent:FireClient()](https:/
  /create.roblox.com/docs/reference/engine/classes/RemoteEvent#FireClient) is recommended as an
  asynchronous method that doesn't need to wait for a response to continue execution.

If you legitimately need to invoke a client from the server, note the following risks:

- If the client throws an error, the server throws the error too.
- If the client disconnects while it's being invoked, [InvokeClient()](https://create.roblox.com/doc
  s/reference/engine/classes/RemoteFunction#InvokeClient) throws an error.
- If the client doesn't return a value, the server yields forever.

Callbacks


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/BindableEvent
---
![BindableEvent](https://assets.create.roblox.com/docs/774be26093884901a2cbd6a558c0f2ad63af0d9e/asse
  ts/engine-reference-icons/BindableEvent-Dark.webp)BindableEvent

An object which enables custom events through asynchronous one-way communication between scripts on
  the same side of the client-server boundary. Scripts firing a
  [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent) do not
  yield.

The BindableEvent object enables custom events through asynchronous one-way communication between
  scripts on the same side of the [client-server](https://create.roblox.com/docs/projects/client-
  server) boundary. When you fire a
  [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent) through the
  [BindableEvent:Fire()](https://create.roblox.com/docs/reference/engine/classes/BindableEvent#Fire)
  method, the firing script does not yield and the target function receives the passed arguments
  with certain limitations.
  [BindableEvents](https://create.roblox.com/docs/reference/engine/classes/BindableEvent) create
  threads of each connected function, so even if one firing errors, others continue.

As an alternative for two-way communication between two scripts on the same side of the client-
  server boundary, consider
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction).

As stated, [BindableEvents](https://create.roblox.com/docs/reference/engine/classes/BindableEvent)
  do not allow for communication between the server and clients. If you are looking for this
  functionality, use a
  [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) as outlined in
  [Remote Events and Callbacks](https://create.roblox.com/docs/scripting/events/remote).

See [Bindable events and callbacks](https://create.roblox.com/docs/scripting/events/bindable) for
  code samples and further details on
  [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent).

#### Parameter Limitations

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter when a
  [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent) is fired,
  as well as Luau types such as numbers, strings, and booleans, although you should carefully
  explore the [limitations](https://create.roblox.com/docs/scripting/events/bindable#argument-
  limitations).

API Reference

Methods

Fire

BindableEvent:Fire(arguments:[Tuple](https://create.roblox.com/docs/luau/tuples)):()

Returns
()

Fires the [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent)
  which in turn fires the
  [Event](https://create.roblox.com/docs/reference/engine/classes/BindableEvent#Event) event. This
  method does not yield, even if no script has connected to the event, and even if a connected
  function yields.

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter to
  [Fire()](https://create.roblox.com/docs/reference/engine/classes/BindableEvent#Fire), as well as
  Luau types such as numbers, strings, and booleans, although you should carefully explore the
  [limitations](https://create.roblox.com/docs/scripting/events/bindable#argument-limitations).

See [Bindable events and callbacks](https://create.roblox.com/docs/scripting/events/bindable) for
  code samples and further details on
  [Fire()](https://create.roblox.com/docs/reference/engine/classes/BindableEvent#Fire).

Events


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/BindableFunction
---
![BindableFunction](https://assets.create.roblox.com/docs/ce2ac23457e1703885799d21055e1b44c0231eef/a
  ssets/engine-reference-icons/BindableFunction-Dark.webp)BindableFunction

An object which allows for synchronous two-way communication between scripts on the same side of the
  client-server boundary. Scripts invoking a
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction) yield
  until the corresponding callback is found.

The BindableFunction object allows for synchronous two-way communication between scripts on the same
  side of the [client-server](https://create.roblox.com/docs/projects/client-server) boundary. You
  can use it to define a custom callback function and invoke it manually by calling [BindableFunctio
  n:Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke). The
  code invoking the function yields until the corresponding callback is found, and the callback
  receives the arguments that you passed to
  [Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke). If
  the callback was never set, the script that invokes it will not resume execution.

As an alternative for one-way communication between two scripts on the same side of the client-
  server boundary, consider
  [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent) which does
  not yield for a return.

As stated,
  [BindableFunctions](https://create.roblox.com/docs/reference/engine/classes/BindableFunction) do
  not allow for communication between the server and clients. If you are looking for this
  functionality, use a
  [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction) as
  outlined in [Remote events and callbacks](https://create.roblox.com/docs/scripting/events/remote).

See [Bindable events and callbacks](https://create.roblox.com/docs/scripting/events/bindable) for
  code samples and further details on
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction).

#### Parameter Limitations

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter when a
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction) is
  invoked, as well as Luau types such as numbers, strings, and booleans, although you should
  carefully explore the
  [limitations](https://create.roblox.com/docs/scripting/events/bindable#argument-limitations).

API Reference

Methods

Invoke

Parameters

| arguments:[Tuple](https://create.roblox.com/docs/luau/tuples) Values to pass to the [OnInvoke](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#OnInvoke) callback. |
|---|

Invokes the
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction) which
  in turn calls the
  [OnInvoke](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#OnInvoke)
  callback, returning any values returned by the callback. Invocations yield until the corresponding
  callback is found, and if the callback was never set, the script that invokes it will not resume
  execution.

Any type of Roblox object such as an
  [Enum](https://create.roblox.com/docs/reference/engine/datatypes/Enum),
  [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), or others can be
  passed as a parameter to
  [Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke), as
  well as Luau types such as numbers, strings, and booleans, although you should carefully explore
  the [limitations](https://create.roblox.com/docs/scripting/events/bindable#argument-limitations).

Only one function can be bound to
  [Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke) at a
  time. If you assign multiple functions, only the last one assigned will be used.

See [Bindable events and callbacks](https://create.roblox.com/docs/scripting/events/bindable) for
  code samples and further details on
  [Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke).

Callbacks

OnInvoke

Returns

Values returned by the callback function.

This callback is called when the
  [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction) is
  invoked with
  [Invoke()](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#Invoke). It
  can be set multiple times but cannot be called directly. Invocations will yield until this
  callback is found and, if it is never set, the script that invoked it will not resume execution.

See [Bindable events and callbacks](https://create.roblox.com/docs/scripting/events/bindable) for
  code samples and further details on
  [OnInvoke](https://create.roblox.com/docs/reference/engine/classes/BindableFunction#OnInvoke).


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/ScreenGui
---
# ScreenGui | Documentation - Roblox Creator Hub
URL: https://create.roblox.com/docs/reference/engine/classes/ScreenGui

ScreenGui | Documentation - Roblox Creator Hub

## Summary

Properties

| ClipToDeviceSafeArea: boolean |
| --- |
| DisplayOrder: number |
| IgnoreGuiInset: boolean |
| SafeAreaCompatibility: Enum.SafeAreaCompatibility |
| ScreenInsets: Enum.ScreenInsets |

Inherited Members

4 inherited from LayerCollector

12 inherited from GuiBase2d

58 inherited from Instance

6 inherited from Object

Inherited by GuiMain

ScreenGui is a storage container for 2D GuiObjects displayed on the user's screen. A ScreenGui only
  shows if parented to a player's PlayerGui; parenting a ScreenGui to StarterGui ensures it clones
  into each player's PlayerGui when they join the experience and their character first spawns. See
  On‑Screen UI Containers for further details.

For performance improvements, the appearance of a ScreenGui is cached until one of the following
  events occurs:

- A descendant is added to or removed from it.
- A property of a descendant changes.
- A property of the ScreenGui itself changes.

If any of these events occur, the ScreenGui appearance is recomputed on the next frame it gets
  rendered.

Clip

To

Device

Safe

Area

Read Parallel

Capabilities: UI

Whether to clip the contents of this ScreenGui to the device's safe area.

Screen

Gui.

Clip

To

Device

Safe

Area

: boolean

If this property is true, all GuiObject descendants of the ScreenGui will be clipped to the device's
  safe area (see Enum.ScreenInsets). The default is true to maintain backwards compatibility of UI
  that is intentionally hidden offscreen, such as objects that slide into view from a screen edge
  when they're needed.

If this property is false, GuiObject descendants will not be clipped to the device's safe area and
  may be obscured by the camera notch or other screen cutouts.

Note that this property will be ignored if you set ScreenInsets to None, as doing so implies that
  you intentionally want to disregard the device's safe insets.

Display

Order

Read Parallel

Capabilities: UI

Controls the Z-index order in which multiple ScreenGui containers are drawn.

Gui.

Display

: number

This property controls the Z-index order in which multiple ScreenGui containers are drawn. Those
  with a higher DisplayOrder will be drawn on top of those with a lower value.

Send feedback

Ignore

Gui

Inset

Not Replicated

Read Parallel

Capabilities: UI

Determines whether the ScreenGui overflows into the range of Roblox's core UI elements.

Screen

Gui.

Ignore

Gui

Inset

: boolean

If this property is false (default), ScreenInsets is set to CoreUISafeInsets, effectively keeping
  its bounds below the Roblox top bar core UI.

If this property is changed to true and ScreenInsets is currently set to CoreUISafeInsets,
  ScreenInsets will be set to DeviceSafeInsets.

See ScreenInsets for details on how screen insets affect the contents of a ScreenGui.

Compatibility

Read Parallel

Capabilities: UI

Specifies whether automatic UI compatibility transformations are applied to descendant "fullscreen"
  GuiObjects on displays with screen cutouts.

Screen

Gui.

Safe

Area

Compatibility

: Enum.SafeAreaCompatibility

This property specifies whether automatic UI compatibility transformations are applied to descendant
  "fullscreen" GuiObjects of the ScreenGui on displays with screen cutouts. Eligibility occurs if
  the total area of the descendant GuiObject (including any applied border or UIStroke) covers the
  device's safe area both horizontally and vertically. See the Enum.SafeAreaCompatibility enum
  reference for details.

The default value is FullscreenExtension in order to automatically improve the appearance of UI that
  was authored for screens without any cutouts. However, it's recommended that you avoid fullscreen
  extensions for new work; instead, use the ScreenInsets property to specify which insets should be
  respected for different ScreenGui containers.

Note that descendant UI objects will continue to be clipped by the device's safe area if
  ClipToDeviceSafeArea is set to true.

Insets

Read Parallel

Capabilities: UI

Controls the safe area insets that are applied to the contents of the ScreenGui.

Screen

Gui.

Screen

Insets

: Enum.ScreenInsets

This property controls the safe area insets that are applied to the contents of the ScreenGui.

The default of CoreUISafeInsets keeps all descendant GuiObjects inside the core UI safe area, clear
  of the Roblox top bar buttons and other screen cutouts like the device's camera notch.

If you set this property to None, UI objects may be obscured behind core UI objects or device
  cutouts like the camera notch. As a result, you should only use None for a ScreenGui that contains
  noninteractive content like background images.

See On-Screen UI Containers for alternative examples.

©2026 Roblox Corporation. Roblox, the Roblox logo and Powering Imagination are among our registered
  and unregistered trademarks in the U.S. and other countries.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/TextButton
---
# TextButton | Documentation - Roblox Creator Hub
URL: https://create.roblox.com/docs/reference/engine/classes/TextButton

TextButton | Documentation - Roblox Creator Hub

A 2D user interface element that displays interactive text.

## Summary

Properties

| ContentText: string |
| --- |
| Font: Enum.Font |
| FontFace: Font |
| FontSize: Enum.FontSize Deprecated |
| LineHeight: number |
| LocalizedText: string |
| MaxVisibleGraphemes: number |
| OpenTypeFeatures: string |
| OpenTypeFeaturesError: string |
| RichText: boolean |
| Text: string |
| TextBounds: Vector2 |
| TextColor: BrickColor Deprecated |
| TextColor3: Color3 |
| TextDirection: Enum.TextDirection |
| TextFits: boolean |
| TextScaled: boolean |
| TextSize: number |
| TextStrokeColor3: Color3 |
| TextStrokeTransparency: number |
| TextTransparency: number |
| TextTruncate: Enum.TextTruncate |
| TextWrap: boolean Deprecated |
| TextWrapped: boolean |
| TextXAlignment: Enum.TextXAlignment |
| TextYAlignment: Enum.TextYAlignment |

Inherited Members

14 inherited from GuiButton

51 inherited from GuiObject

12 inherited from GuiBase2d

58 inherited from Instance

6 inherited from Object

A TextButton behaves similarly to TextLabel in regards to rendering, with the additional behaviors
  of a GuiButton.

You can disable text rendering by setting TextTransparency to 1. This will result in a plain
  rectangle that can be used as a button.

Content

Text

Not Replicated

Read Parallel

Capabilities: UI

A copy of TextButton.Text that contains exactly what is being rendered by the TextButton.

Text

Button.

Content

: string

This property provides a copy of Text that contains exactly what is being rendered by the
  TextButton. This is useful for eliminating style tags used for rich text markup; for example, when
  RichText is enabled, the ContentText property shows the text as it appears to the user.

| RichText | Text | ContentText |
| --- | --- | --- |
| false | Hello, world! | Hello, world! |
| true | Hello, world! | Hello, world! |

Font

Hidden

Not Replicated

Read Parallel

Capabilities: UI

Determines the font used to render text.

Text

Button.

Font

: Enum.Font

This property selects one of several pre-defined fonts with which the TextButton will render its
  text. Some fonts have bold, italic and/or light variants.

With the exception of the Enum.Font.Legacy font, each font will render text with the line height
  equal to the TextSize property.

The Enum.Font.Code font is the only monospace font. It has the unique property that each character
  has the exact same width and height ratio of 1:2, where the width of each character is
  approximately half the TextSize property.

This property is kept in sync with the FontFace property.

Code Samples

Show All Fonts

This code sample renders a list of all the available fonts.

local frame = script. Parent

-- Create a TextLabel displaying each font

for _, font in pairs(Enum. Font: GetEnumItems()) do

 local textLabel = Instance. new("TextLabel")

 textLabel. Name = font. Name

 -- Set the text properties

 textLabel. Text = font. Name

 textLabel. Font = font

 -- Some rendering properties

 textLabel. TextSize = 24

 textLabel. TextXAlignment = Enum. TextXAlignment. Left

 -- Size the frame equal to the height of the text

 textLabel. Size = UDim2. new(1, 0, 0, textLabel. TextSize)

 -- Add to the parent frame

 textLabel. Parent = frame

end

-- Layout the frames in a list (if they aren't already)

if not frame: FindFirstChildOfClass("UIListLayout") then

 local uiListLayout = Instance. new("UIListLayout")

 uiListLayout. Parent = frame

Send feedback

Font

Face

Read Parallel

Capabilities: UI

Determines the font used to render text.

Text

Button.

Font

Face

: Font

This property is similar to the Font property but allows setting fonts that don't exist in
  Enum.Font.

This property is kept in sync with the Font property, such that when setting FontFace, the font is
  set to the corresponding Enum.Font value or to Enum.Font.Unknown if there are no matches.

Font

Size

Deprecated

Line

Height

Read Parallel

Capabilities: UI

Scales the spacing between lines of text in the TextButton.

Text

Button.

Line

Height

: number

Controls the height of lines as a multiple of the font's em square size by scaling the spacing
  between lines of text in the TextButton. Valid values range from 1.0 to 3.0, defaulting to 1.0.

Send feedback

Localized

Text

Hidden

Read Only

Not Replicated

Read Parallel

Capabilities: UI

Sets whether a TextButton should be GuiBase2d.Localize or not.

Text

Button.

Localized

Text

: string

This property sets whether a TextButton should regard GuiBase2d.Localize or not.

Send feedback

Max

Visible

Graphemes

Read Parallel

Capabilities: UI

The maximum number of graphemes the TextButton can show.

Text

Button.

Max

Visible

Graphemes

: number

This property controls the maximum number of graphemes (or units of text) that are shown on the
  TextButton. It is primarily provided as an easy way to create a typewriter effect where the
  characters appear one at a time.

Changing the property does not change the position or size of the visible graphemes; the layout will
  be calculated as if all graphemes are visible.

Setting the property to -1 disables the limit and shows the entirety of the Text.

Type

Features

Read Parallel

Capabilities: UI

Applies OpenType font features, such as stylistic sets, to the text rendered by the TextButton.

Text

Button.

Open

Type

Features

: string

A comma-separated list of OpenType feature tags applied to text rendered by the TextButton (for
  example, zero for slashed zeros). Whitespace around each tag is ignored. Defaults to an empty
  string, which applies no additional features.

Only a supported subset of tags is applied. If a tag can't be parsed, isn't supported, or uses
  unsupported partial enabling with brackets, all tags are discarded. OpenTypeFeaturesError.

Send feedback

Open

Type

Features

Error

Read Only

Not Replicated

Read Parallel

Capabilities: UI

Read-only property that contains the error message, if any, produced while applying
  OpenTypeFeatures.

Button.

Open

Type

Features

Error

: string

Read-only message produced when a tag in OpenTypeFeatures can't be applied — for example, when a tag
  fails to parse, isn't supported, or uses unsupported partial (bracketed) enabling. Empty while the
  current OpenTypeFeatures value applies successfully.

Send feedback

Rich

Text

Read Parallel

Capabilities: UI

Determines whether the TextButton renders its text using rich text formatting.

Text

Button.

Rich

Text

: boolean

This property determines whether the TextButton renders its text using rich text markup to style
  sections of the string in bold, italics, specific colors, and more.

To use rich text, simply include rich text formatting tags in the Text string.

Send feedback

Text

Read Parallel

Capabilities: UI

Determines the string rendered by the TextButton.

Text

Button.

Text

: string

This property determines the text content rendered by the TextButton. The visual properties of the
  string rendered to the screen is determined by TextColor3, TextTransparency, TextSize, Font,
  TextScaled, TextWrapped, TextXAlignment and TextYAlignment.

It is possible to render emoji such as 🔒 and other symbols which aren't affected by the TextColor3
  property. These can be pasted into Script and LocalScript objects, as well as the field within the
  Properties window.

This property may contain newline characters. Similarly, this property may contain a tab character,
  but it will render as a space instead.

Fading Banner

This code sample creates a fading banner for a TextLabel. It fades text out, chooses a random string
  (avoiding repetition), and fades back in.

local TweenService = game: GetService("TweenService")

local textLabel = script. Parent

local content = {

 "Welcome to my game!",

 "Be sure to have fun!",

 "Please give suggestions!",

 "Be nice to other players!",

 "Don't grief other players!",

 "Check out the shop!",

 "Tip: Don't die!",

local tweenInfo = TweenInfo. new(1, Enum. EasingStyle. Sine, Enum. EasingDirection. InOut)

local RNG = Random. new()

local fadeIn = TweenService: Create(textLabel, tweenInfo, {

 TextTransparency = 0,

})

local fadeOut = TweenService: Create(textLabel, tweenInfo, {

 TextTransparency = 1,

})

local lastIndex

while true do

 -- Step 0: Fade out before doing anything

 fadeOut: Play()

 task. wait(tweenInfo. Time)

 -- Step 1: pick content that wasn't the last displayed

 local index

 repeat

 index = RNG: NextInteger(1, # content)

 until lastIndex ~= index

 -- Make sure we don't show the same thing next time

 lastIndex = index

 -- Step 2: show the content

 textLabel. Text = content [index]

 fadeIn: Play()

 task. wait(tweenInfo. Time + 1)

Emoji in Text

This code sample demonstrates emoji rendering using the Text property.

local textLabel = script. Parent

local moods = {

 ["happy"] = "😃",

 ["sad"] = "😢",

 ["neutral"] = "😐",

 ["tired"] = "😫",

while true do

 for mood, face in pairs(moods) do

 textLabel. Text = "I am feeling " .. mood .. "! " .. face

 task. wait(1)

Send feedback

Bounds

Not Replicated

Read Parallel

Capabilities: UI

Read-only property which reflects the absolute size of rendered text in offsets.

Button.

Bounds

: Vector2

This read-only property reflects the absolute size of rendered text in offsets, meaning that if you
  try to fit text into a rectangle, this property would reflect the minimum dimensions of the
  rectangle you'd need in order to fit the text.

Using TextService:GetTextSize(), you can predict what TextBounds will be given a string, Font,
  TextSize, and frame size.

Text

Color

Deprecated

Text

Color3

Read Parallel

Capabilities: UI

Determines the color of rendered text.

Text

Button.

Text

Color3

: Color3

This property determines the color of all the text rendered by the TextButton element.

Code Samples

Countdown Text

This code sample makes a TextLabel or TextButton count backwards from 10, setting the text color as
  it does so.

-- Place this code in a LocalScript within a TextLabel/TextButton

local textLabel = script. Parent

-- Some colors we'll use with TextColor3

local colorNormal = Color3. new(0, 0, 0) -- black

local colorSoon = Color3. new(1, 0.5, 0.5) -- red

local colorDone = Color3. new(0.5, 1, 0.5) -- green

-- Loop infinitely

while true do

 -- Count backwards from 10 to 1

 for i = 10, 1, -1 do

 -- Set the text

 textLabel. Text = "Time: " .. i

 -- Set the color based on how much time is left

 if i > 3 then

 textLabel. TextColor3 = colorNormal

 else

 textLabel. TextColor3 = colorSoon

 end

 task. wait(1)

 textLabel. Text = "GO!"

 textLabel. TextColor3 = colorDone

 task. wait(2)

Send feedback

Text

Direction

Read Parallel

Capabilities: UI

Direction in which the text is rendered.

Text

Button.

Text

Direction

: Enum.TextDirection

Enum.TextDirection in which the text is rendered.

Text

Fits

Read Only

Not Replicated

Read Parallel

Capabilities: UI

A boolean representation of whether the button's text fits within the size of it.

Text

Button.

Text

Fits

: boolean

A boolean representation of whether the button's text fits within the size of it.

Send feedback

Scaled

Read Parallel

Capabilities: UI

Changes whether text is resized to fit within the TextButton.

Text

Button.

Scaled

: boolean

This property determines whether text is scaled so that it fills the button's entire space. When
  enabled, TextSize is ignored and TextWrapped is automatically enabled. This property is useful for
  rendering text elements within BillboardGuis. When this property is used for on-screen UI, it may
  be helpful to use a UITextSizeConstraint to restrict the range of possible text sizes.

##### Automatic Sizing

It's recommended that you avoid usage of TextScaled and adjust UI to take advantage of the
  AutomaticSize property instead. Here are the core differences between the two properties:

- TextScaled scales the content (text) to accommodate the UI. Without careful consideration, some
  text may become unreadable if scaled too small.
- AutomaticSize resizes the UI to accommodate content while maintaining a consistent font size. For
  more information, see here.

Additionally, it's recommended that you avoid applying both AutomaticSize and TextScaled and to the
  same TextButton. AutomaticSize determines the maximum amount of available space that a GuiObject
  can use (in this case, text), while TextScaled uses the available space determined by
  AutomaticSize to scale the font size up to the maximum font size (100) if there are no size
  constraints.

Size

Read Parallel

Capabilities: UI

Determines the line height of text in offsets.

Button.

Size

: number

This property determines the height of one line of rendered text. The unit is in offsets, not points
  (which is used in most document editing programs). The Enum.Font.Legacy font does not hold this
  property.

Stroke

Color3

Read Parallel

Capabilities: UI

Determines the color of the text stroke (outline).

Text

Button.

Stroke

Color3

: Color3

This property sets the color of the stroke, or outline, of rendered text. Along with
  TextStrokeTransparency, it determines the final visual appearance of the text stroke.

As a powerful alternative which supports color gradients, see UIStroke.

Transparency

Read Parallel

Capabilities: UI

Determines the transparency of the text stroke (outline).

Text

Button.

Stroke

Transparency

: number

This property sets the transparency of the stroke, or outline, of rendered text. Along with
  TextStrokeColor3, it determines the final visual appearance of the text stroke.

Note that text stroke is multiple renderings of the same transparency, so this property is
  essentially multiplicative on itself four times over. Therefore, it's recommended to set
  TextStrokeTransparency to a value in the range of 0.75 to 1 for more a more subtle effect.

As a powerful alternative which supports color gradients, see UIStroke.

Transparency

Read Parallel

Capabilities: UI

Determines the transparency of rendered text.

Button.

Transparency

: number

This property determines the transparency of all the text rendered by the TextButton.

Text

Truncate

Read Parallel

Capabilities: UI

Button.

Truncate

: Enum.TextTruncate

Wrapped

Read Parallel

Capabilities: UI

Determines if text wraps to multiple lines within the TextButton element's space, truncating excess
  text.

Text

Button.

Wrapped

: boolean

When enabled, this property will render text on multiple lines within a TextButton element's space
  so that TextBounds will never exceed the GuiBase2d.AbsoluteSize of the element. This is achieved
  by breaking long lines of text into multiple lines.

Line breaks will prefer whitespace; should a long unbroken word exceed the width of the element,
  that word will be broken into multiple lines.

If further line breaks would cause the vertical height of the text (the Y component of TextBounds)
  to exceed the vertical height of the element (the Y component of GuiBase2d.AbsoluteSize), then
  that line will not be rendered at all.

X

Alignment

Read Parallel

Capabilities: UI

Determines the horizontal alignment of rendered text.

X

Alignment

: Enum.TextXAlignment

This property determines the horizontal alignment of text rendered within the object's space. It is
  used in conjunction with TextYAlignment to fully determine text alignment on both axes.

Note that this property won't affect the read-only properties TextBounds and TextFits.

Y

Alignment

Read Parallel

Capabilities: UI

Determines the vertical alignment of rendered text.

Button.

Y

Alignment

: Enum.TextYAlignment

This property determines the vertical alignment of text rendered within the object's space. It is
  used in conjunction with TextXAlignment to fully determine text alignment on both axes.

Note that this property won't affect the read-only properties TextBounds and TextFits.

Properties

Properties

ContentText

FontFace

FontSize

LineHeight

MaxVisibleGraphemes

OpenTypeFeatures

OpenTypeFeaturesError

RichText

Text

TextBounds

TextColor

TextColor3

TextDirection

TextFits

TextScaled

TextStrokeColor3

TextStrokeTransparency

TextTransparency

TextTruncate

TextWrap

TextWrapped

TextXAlignment

TextYAlignment

©2026 Roblox Corporation. Roblox, the Roblox logo and Powering Imagination are among our registered
  and unregistered trademarks in the U.S. and other countries.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/GuiObject
---
GuiObject

An abstract class for all 2D user interface objects.

## Summary

Methods

| TweenPosition(endPosition: [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2),easingDirection: [Enum.EasingDirection](https://create.roblox.com/docs/reference/engine/enums/EasingDirection),easingStyle: [Enum.EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle),time: [number](https://create.roblox.com/docs/luau/numbers),override: [boolean](https://create.roblox.com/docs/luau/booleans),callback: [function](https://create.roblox.com/docs/luau/functions)):[boolean](https://create.roblox.com/docs/luau/booleans) |
|---|
| TweenSize(endSize: [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2),easingDirection: [Enum.EasingDirection](https://create.roblox.com/docs/reference/engine/enums/EasingDirection),easingStyle: [Enum.EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle),time: [number](https://create.roblox.com/docs/luau/numbers),override: [boolean](https://create.roblox.com/docs/luau/booleans),callback: [function](https://create.roblox.com/docs/luau/functions)):[boolean](https://create.roblox.com/docs/luau/booleans) |
| TweenSizeAndPosition(endSize: [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2),endPosition: [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2),easingDirection: [Enum.EasingDirection](https://create.roblox.com/docs/reference/engine/enums/EasingDirection),easingStyle: [Enum.EasingStyle](https://create.roblox.com/docs/reference/engine/enums/EasingStyle),time: [number](https://create.roblox.com/docs/luau/numbers),override: [boolean](https://create.roblox.com/docs/luau/booleans),callback: [function](https://create.roblox.com/docs/luau/functions)):[boolean](https://create.roblox.com/docs/luau/booleans) |

Events

Inherited Members

Inherited by

API Reference

Properties

Active

Determines whether this UI element sinks input.

Code Samples

TextButton Active Debounce

This code sample demonstrates the usage of the Active property as a debounce for the Activated
  event.

```luau
-- Place this LocalScript within a TextButton (or ImageButton)
local textButton = script.Parent

textButton.Text = "Click me"
textButton.Active = true

local function onActivated()
	-- This acts like a debounce
	textButton.Active = false

	-- Count backwards from 5
	for i = 5, 1, -1 do
		textButton.Text = "Time: " .. i
		task.wait(1)
	end
	textButton.Text = "Click me"

	textButton.Active = true
end

textButton.Activated:Connect(onActivated)
```

AnchorPoint

Determines the origin point of a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject), relative to its
  absolute size.

This property determines the origin point of a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject), relative to its
  absolute size. The origin point determines from where the element is positioned (through
  [GuiObject.Position](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Position))
  and from which the rendered
  [GuiObject.Size](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Size) expands.

See [here](https://create.roblox.com/docs/ui/position-and-size#anchorpoint) for illustrated diagrams
  and details.

Code Samples

AnchorPoint Demo

This code sample moves a UI element to different sides of the parent element. It starts at the top-
  left and ends at the bottom-right. Paste into a LocalScript in a Frame, within a ScreenGui.

```luau
local guiObject = script.Parent

while true do
	-- Top-left
	guiObject.AnchorPoint = Vector2.new(0, 0)
	guiObject.Position = UDim2.new(0, 0, 0, 0)
	task.wait(1)
	-- Top
	guiObject.AnchorPoint = Vector2.new(0.5, 0)
	guiObject.Position = UDim2.fromScale(0.5, 0)
	task.wait(1)
	-- Top-right
	guiObject.AnchorPoint = Vector2.new(1, 0)
	guiObject.Position = UDim2.fromScale(1, 0)
	task.wait(1)
	-- Left
	guiObject.AnchorPoint = Vector2.new(0, 0.5)
	guiObject.Position = UDim2.fromScale(0, 0.5)
	task.wait(1)
	-- Dead center
	guiObject.AnchorPoint = Vector2.new(0.5, 0.5)
	guiObject.Position = UDim2.fromScale(0.5, 0.5)
	task.wait(1)
	-- Right
	guiObject.AnchorPoint = Vector2.new(1, 0.5)
	guiObject.Position = UDim2.fromScale(1, 0.5)
	task.wait(1)
	-- Bottom-left
	guiObject.AnchorPoint = Vector2.new(0, 1)
	guiObject.Position = UDim2.fromScale(0, 1)
	task.wait(1)
	-- Bottom
	guiObject.AnchorPoint = Vector2.new(0.5, 1)
	guiObject.Position = UDim2.fromScale(0.5, 1)
	task.wait(1)
	-- Bottom-right
	guiObject.AnchorPoint = Vector2.new(1, 1)
	guiObject.Position = UDim2.fromScale(1, 1)
	task.wait(1)
end
```

AutomaticSize

Determines whether resizing occurs based on child content.

This property is used to automatically size parent UI objects based on the size of its descendants.
  You can use this property to dynamically add text and other content to a UI object at edit or run
  time, and the size will adjust to fit that content.

When
  [AutomaticSize](https://create.roblox.com/docs/reference/engine/classes/GuiObject#AutomaticSize)
  is set to an
  [Enum.AutomaticSize](https://create.roblox.com/docs/reference/engine/enums/AutomaticSize) value to
  anything other than [None](https://create.roblox.com/docs/reference/engine/enums/AutomaticSize),
  this UI object may resize depending on its child content.

For more information on how to use this property and how it works, please see
  [here](https://create.roblox.com/docs/ui/size-modifiers#automatic-sizing).

Code Samples

LocalScript in a ScreenGui

The following script creates an automatically-sized parent frame with aUIListLayout, then it inserts
  several automatically-sized TextLabel objects. Note how the parent UIListLayout automatically
  resizes to fit its child content and the labels automatically resize to fit their text content.
  This script can be parented to a ScreenGui.

```luau
-- Array of text labels/fonts/sizes to output
local labelArray = {
	{ text = "Lorem", font = Enum.Font.Creepster, size = 50 },
	{ text = "ipsum", font = Enum.Font.IndieFlower, size = 35 },
	{ text = "dolor", font = Enum.Font.Antique, size = 55 },
	{ text = "sit", font = Enum.Font.SpecialElite, size = 65 },
	{ text = "amet", font = Enum.Font.FredokaOne, size = 40 },
}

-- Create an automatically-sized parent frame
local parentFrame = Instance.new("Frame")
parentFrame.AutomaticSize = Enum.AutomaticSize.XY
parentFrame.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
parentFrame.Size = UDim2.fromOffset(25, 100)
parentFrame.Position = UDim2.fromScale(0.1, 0.1)
parentFrame.Parent = script.Parent

-- Add a list layout
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.Parent = parentFrame

-- Set rounded corners and padding for visual aesthetics
local roundedCornerParent = Instance.new("UICorner")
roundedCornerParent.Parent = parentFrame
local uiPaddingParent = Instance.new("UIPadding")
uiPaddingParent.PaddingTop = UDim.new(0, 5)
uiPaddingParent.PaddingLeft = UDim.new(0, 5)
uiPaddingParent.PaddingRight = UDim.new(0, 5)
uiPaddingParent.PaddingBottom = UDim.new(0, 5)
uiPaddingParent.Parent = parentFrame

for i = 1, #labelArray do
	-- Create an automatically-sized text label from array
	local childLabel = Instance.new("TextLabel")
	childLabel.AutomaticSize = Enum.AutomaticSize.XY
	childLabel.Size = UDim2.fromOffset(75, 15)
	childLabel.Text = labelArray[i]["text"]
	childLabel.Font = labelArray[i]["font"]
	childLabel.TextSize = labelArray[i]["size"]
	childLabel.TextColor3 = Color3.new(1, 1, 1)
	childLabel.Parent = parentFrame

	-- Visual aesthetics
	local roundedCorner = Instance.new("UICorner")
	roundedCorner.Parent = childLabel
	local uiPadding = Instance.new("UIPadding")
	uiPadding.PaddingTop = UDim.new(0, 5)
	uiPadding.PaddingLeft = UDim.new(0, 5)
	uiPadding.PaddingRight = UDim.new(0, 5)
	uiPadding.PaddingBottom = UDim.new(0, 5)
	uiPadding.Parent = childLabel

	task.wait(2)
end
```

BackgroundColor3

GuiObject.BackgroundColor3:[Color3](https://create.roblox.com/docs/reference/engine/datatypes/Color3
  )

This property determines the color of a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) background (the
  fill color). If your element contains text, such as a
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox),
  [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton), or
  [TextLabel](https://create.roblox.com/docs/reference/engine/classes/TextLabel), make sure the
  color of your background contrasts the text's color.

Another property that determines the visual properties of the background is [GuiObject.BackgroundTra
  nsparency](https://create.roblox.com/docs/reference/engine/classes/GuiObject#BackgroundTransparenc
  y); if this is set to 1, neither the background nor the border will render.

See also
  [BorderColor3](https://create.roblox.com/docs/reference/engine/classes/GuiObject#BorderColor3).

Code Samples

Rainbow Frame

This code sample causes a parent Frame to loop through all colors of the rainbow using
  Color3.fromHSV.

```luau
-- Put this code in a LocalScript in a Frame
local frame = script.Parent

while true do
	for hue = 0, 255, 4 do
		-- HSV = hue, saturation, value
		-- If we loop from 0 to 1 repeatedly, we get a rainbow!
		frame.BorderColor3 = Color3.fromHSV(hue / 256, 1, 1)
		frame.BackgroundColor3 = Color3.fromHSV(hue / 256, 0.5, 0.8)
		task.wait()
	end
end
```

BorderColor3

Determines the color of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) border.

Code Samples

Button Highlight

This code sample causes the border of a parent GuiObject to highlight when the user hovers their
  mouse over the element.

```luau
-- Put me inside some GuiObject, preferrably an ImageButton/TextButton
local button = script.Parent

local function onEnter()
	button.BorderSizePixel = 2
	button.BorderColor3 = Color3.new(1, 1, 0) -- Yellow
end

local function onLeave()
	button.BorderSizePixel = 1
	button.BorderColor3 = Color3.new(0, 0, 0) -- Black
end

-- Connect events
button.MouseEnter:Connect(onEnter)
button.MouseLeave:Connect(onLeave)
-- Our default state is "not hovered"
onLeave()
```

BorderMode

Determines in what manner the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) border is laid out
  relative to its dimensions.

This property determines in what manner the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) border is laid out
  relative to its dimensions using the enum of the same name,
  [Enum.BorderMode](https://create.roblox.com/docs/reference/engine/enums/BorderMode).

Note that [UIStroke](https://create.roblox.com/docs/reference/engine/classes/UIStroke) can override
  this property and allow for more advanced border effects.

BorderSizePixel

Determines the pixel width of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) border.

GuiObject.BorderSizePixel:[number](https://create.roblox.com/docs/luau/numbers)

This property determines how wide the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) border renders, in
  pixels. Setting this to 0 disables the border altogether.

Note that [UIStroke](https://create.roblox.com/docs/reference/engine/classes/UIStroke) can override
  this property and allow for more advanced border effects.

Code Samples

Button Highlight

This code sample causes the border of a parent GuiObject to highlight when the user hovers their
  mouse over the element.

```luau
-- Put me inside some GuiObject, preferrably an ImageButton/TextButton
local button = script.Parent

local function onEnter()
	button.BorderSizePixel = 2
	button.BorderColor3 = Color3.new(1, 1, 0) -- Yellow
end

local function onLeave()
	button.BorderSizePixel = 1
	button.BorderColor3 = Color3.new(0, 0, 0) -- Black
end

-- Connect events
button.MouseEnter:Connect(onEnter)
button.MouseLeave:Connect(onLeave)
-- Our default state is "not hovered"
onLeave()
```

ClipsDescendants

Determines if descendant
  [GuiObjects](https://create.roblox.com/docs/reference/engine/classes/GuiObject) outside of the
  bounds of a parent GUI element should render.

This property determines if the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) will clip (make
  invisible) any portion of descendant GUI elements that would otherwise render outside the bounds
  of the rectangle.

#### Rotation Behavior

When [StarterGui.ClipsDescendantsSupportsRotation](https://create.roblox.com/docs/reference/engine/c
  lasses/StarterGui#ClipsDescendantsSupportsRotation) is enabled, clipping works correctly for
  rotated shapes. However, clipping by rotated shapes (when the clipping parent itself is rotated)
  or by rounded corners
  ([UICorner](https://create.roblox.com/docs/reference/engine/classes/UICorner)) is not supported.

When [StarterGui.ClipsDescendantsSupportsRotation](https://create.roblox.com/docs/reference/engine/c
  lasses/StarterGui#ClipsDescendantsSupportsRotation) is not enabled and this
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) or any ancestor
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) has a non‑zero
  [Rotation](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Rotation), this
  property is ignored and descendant GUI elements will render regardless of this property's value.

InputSink

Controls whether, and how, the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) sinks input that
  occurs over it.

Controls whether, and to what degree, the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) sinks input that
  occurs over it, using
  [Enum.InputSink](https://create.roblox.com/docs/reference/engine/enums/InputSink). Sinking input
  prevents it from passing through to objects behind the element, including 3D objects in the world
  such as those with a
  [ClickDetector](https://create.roblox.com/docs/reference/engine/classes/ClickDetector) or
  [DragDetector](https://create.roblox.com/docs/reference/engine/classes/DragDetector). It defaults
  to [Enum.InputSink.None](https://create.roblox.com/docs/reference/engine/enums/InputSink#None),
  except on [GuiButton](https://create.roblox.com/docs/reference/engine/classes/GuiButton) objects
  ([ImageButton](https://create.roblox.com/docs/reference/engine/classes/ImageButton) and
  [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton)), where it
  defaults to [Enum.InputSink.Activate](https://create.roblox.com/docs/reference/engine/enums/InputS
  ink#Activate).

- [Enum.InputSink.None](https://create.roblox.com/docs/reference/engine/enums/InputSink#None) — the
  object does not sink input on its own.
-
  [Enum.InputSink.Activate](https://create.roblox.com/docs/reference/engine/enums/InputSink#Activate
  ) — the object sinks the mouse-button and touch press/release input used to activate it, but lets
  other input (such as mouse movement) pass through.
- [Enum.InputSink.All](https://create.roblox.com/docs/reference/engine/enums/InputSink#All) — the
  object sinks all input that occurs over it.

This property is a more granular successor to the boolean
  [Active](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Active) property, which
  can only sink all input or none. The
  [InputBegan](https://create.roblox.com/docs/reference/engine/classes/GuiObject#InputBegan),
  [InputChanged](https://create.roblox.com/docs/reference/engine/classes/GuiObject#InputChanged),
  and [InputEnded](https://create.roblox.com/docs/reference/engine/classes/GuiObject#InputEnded)
  events fire regardless of this property's value.

LayoutOrder

This property controls the sorting order of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) when using a
  [UIGridStyleLayout](https://create.roblox.com/docs/reference/engine/classes/UIGridStyleLayout)
  (such as [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) or
  [UIPageLayout](https://create.roblox.com/docs/reference/engine/classes/UIPageLayout)) with
  [SortOrder](https://create.roblox.com/docs/reference/engine/classes/UIGridStyleLayout#SortOrder)
  set to [Enum.SortOrder.LayoutOrder](https://create.roblox.com/docs/reference/engine/enums/SortOrde
  r#LayoutOrder). It has no functionality if the object does not have a sibling UI layout structure.

[GuiObjects](https://create.roblox.com/docs/reference/engine/classes/GuiObject) are sorted in
  ascending order where lower values take priority over higher values. Objects with equal values
  fall back to the order they were added in.

If you are unsure if you'll need to add an element between two existing elements in the future, it's
  a good practice to use multiples of 100 (0, 100, 200, etc.). This ensures a large gap of layout
  order values which you can use for elements ordered in-between other elements.

See also [ZIndex](https://create.roblox.com/docs/reference/engine/classes/GuiObject#ZIndex) which
  determines the object's rendering order instead of sorting order.

NextSelectionDown

Sets the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) which will
  be selected when the gamepad selector is moved downward.

Code Samples

Creating a Gamepad Selection Grid

This example demonstrates how to enable Gamepad navigation through a grid of GuiObject|GUI elements
  without manually having to connect the [GuiObject.NextSelectionUp](https://create.roblox.com/docs/
  reference/engine/classes/GuiObject#NextSelectionUp), [GuiObject.NextSelectionDown](https://create.
  roblox.com/docs/reference/engine/classes/GuiObject#NextSelectionDown), and
  GuiObject|NextSelectionRight, and [GuiObject.NextSelectionLeft](https://create.roblox.com/docs/ref
  erence/engine/classes/GuiObject#NextSelectionLeft) properties for every element in the grid.

Note that this code sample assumes your UIGridLayout is sorted by
  [name](https://create.roblox.com/docs/reference/engine/classes/UIGridLayout#SortOrder), where
  elements are named in successive numerical order.

The code relies on this to set the NextSelection properties for all GuiObjects in the same level as
  the UIGridLayout. In our example, the UIGridLayoutObject and GUI elements within the grid are all
  children of a Frame named *"Container"*. The code [gets the
  children](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) of
  *"Container"* and loops through each child. Children that are not GuiObjects are ignored. For each
  GUI element, the code attempts to assigned the NextSelection properties using the following logic:

1. Starting with 1, the name of all GUI elements match their position in the grid
2. Left: The item to the left will always be numbered 1 less than the current element
3. Right: The item to the left will always be numbered 1 more than the current element
4. Up: The item above (up) will always be number of GUIs in a row 1 less than the current element
5. Down: The item below (down) will always be the number of GUIs in a row more than the current
  element This logic also allows for the GUI elements at the begging and end of rows (excluding the
  first and last element) to wrap around to the next and previous rows. If an element doesn't exist
  to the left, right, up, or down, the NextSelection will remain nil and moving the Gamepad selector
  in the direction will not change the selected GUI.

This example also contains code to test the grid using the arrow keys (Up, Down, Left, Right) of
  your keyboard instead of a gamepad, just in case you don't have a gamepad to test with. This
  portion of code initially selects the element named *"1"* by assigning it to the [GuiService.Selec
  tedObject](https://create.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject)
  property.

```luau
-- Setup the Gamepad selection grid using the code below
local container = script.Parent:FindFirstChild("Container")
local grid = container:GetChildren()
local rowSize = container:FindFirstChild("UIGridLayout").FillDirectionMaxCells

for _, gui in pairs(grid) do
	if gui:IsA("GuiObject") then
		local pos = gui.Name

		-- Left edge
		gui.NextSelectionLeft = container:FindFirstChild(pos - 1)
		-- Right edge
		gui.NextSelectionRight = container:FindFirstChild(pos + 1)
		-- Above
		gui.NextSelectionUp = container:FindFirstChild(pos - rowSize)
		-- Below
		gui.NextSelectionDown = container:FindFirstChild(pos + rowSize)
	end
end

-- Test the Gamepad selection grid using the code below
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

GuiService.SelectedObject = container:FindFirstChild("1")

function updateSelection(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local key = input.KeyCode

		local selectedObject = GuiService.SelectedObject
		if not selectedObject then
			return
		end

		if key == Enum.KeyCode.Up then
			if not selectedObject.NextSelectionUp then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Down then
			if not selectedObject.NextSelectionDown then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Left then
			if not selectedObject.NextSelectionLeft then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Right then
			if not selectedObject.NextSelectionRight then
				GuiService.SelectedObject = selectedObject
			end
		end
	end
end

UserInputService.InputBegan:Connect(updateSelection)
```

NextSelectionLeft

Sets the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) which will
  be selected when the gamepad selector is moved to the left.

This property sets the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) selected when the
  user moves the [gamepad](https://create.roblox.com/docs/input/gamepad) selector to the left. If
  this property is empty, moving the gamepad to the left will not change the selected GUI.

Moving the gamepad selector to the left sets the [GuiService.SelectedObject](https://create.roblox.c
  om/docs/reference/engine/classes/GuiService#SelectedObject) to this object unless the GUI is not
  [Selectable](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Selectable). Note
  that this property can be set to a GUI element even if it is not
  [Selectable](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Selectable), so you
  should ensure that the value of a GUI's selectable property matches your expected behavior.

See also [NextSelectionUp](https://create.roblox.com/docs/reference/engine/classes/GuiObject#NextSel
  ectionUp), [NextSelectionDown](https://create.roblox.com/docs/reference/engine/classes/GuiObject#N
  extSelectionDown), and [NextSelectionRight](https://create.roblox.com/docs/reference/engine/classe
  s/GuiObject#NextSelectionRight).

Code Samples

Creating a Gamepad Selection Grid

This example demonstrates how to enable Gamepad navigation through a grid of GuiObject|GUI elements
  without manually having to connect the [GuiObject.NextSelectionUp](https://create.roblox.com/docs/
  reference/engine/classes/GuiObject#NextSelectionUp), [GuiObject.NextSelectionDown](https://create.
  roblox.com/docs/reference/engine/classes/GuiObject#NextSelectionDown), and
  GuiObject|NextSelectionRight, and [GuiObject.NextSelectionLeft](https://create.roblox.com/docs/ref
  erence/engine/classes/GuiObject#NextSelectionLeft) properties for every element in the grid.

Note that this code sample assumes your UIGridLayout is sorted by
  [name](https://create.roblox.com/docs/reference/engine/classes/UIGridLayout#SortOrder), where
  elements are named in successive numerical order.

The code relies on this to set the NextSelection properties for all GuiObjects in the same level as
  the UIGridLayout. In our example, the UIGridLayoutObject and GUI elements within the grid are all
  children of a Frame named *"Container"*. The code [gets the
  children](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) of
  *"Container"* and loops through each child. Children that are not GuiObjects are ignored. For each
  GUI element, the code attempts to assigned the NextSelection properties using the following logic:

1. Starting with 1, the name of all GUI elements match their position in the grid
2. Left: The item to the left will always be numbered 1 less than the current element
3. Right: The item to the left will always be numbered 1 more than the current element
4. Up: The item above (up) will always be number of GUIs in a row 1 less than the current element
5. Down: The item below (down) will always be the number of GUIs in a row more than the current
  element This logic also allows for the GUI elements at the begging and end of rows (excluding the
  first and last element) to wrap around to the next and previous rows. If an element doesn't exist
  to the left, right, up, or down, the NextSelection will remain nil and moving the Gamepad selector
  in the direction will not change the selected GUI.

This example also contains code to test the grid using the arrow keys (Up, Down, Left, Right) of
  your keyboard instead of a gamepad, just in case you don't have a gamepad to test with. This
  portion of code initially selects the element named *"1"* by assigning it to the [GuiService.Selec
  tedObject](https://create.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject)
  property.

```luau
-- Setup the Gamepad selection grid using the code below
local container = script.Parent:FindFirstChild("Container")
local grid = container:GetChildren()
local rowSize = container:FindFirstChild("UIGridLayout").FillDirectionMaxCells

for _, gui in pairs(grid) do
	if gui:IsA("GuiObject") then
		local pos = gui.Name

		-- Left edge
		gui.NextSelectionLeft = container:FindFirstChild(pos - 1)
		-- Right edge
		gui.NextSelectionRight = container:FindFirstChild(pos + 1)
		-- Above
		gui.NextSelectionUp = container:FindFirstChild(pos - rowSize)
		-- Below
		gui.NextSelectionDown = container:FindFirstChild(pos + rowSize)
	end
end

-- Test the Gamepad selection grid using the code below
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

GuiService.SelectedObject = container:FindFirstChild("1")

function updateSelection(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local key = input.KeyCode

		local selectedObject = GuiService.SelectedObject
		if not selectedObject then
			return
		end

		if key == Enum.KeyCode.Up then
			if not selectedObject.NextSelectionUp then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Down then
			if not selectedObject.NextSelectionDown then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Left then
			if not selectedObject.NextSelectionLeft then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Right then
			if not selectedObject.NextSelectionRight then
				GuiService.SelectedObject = selectedObject
			end
		end
	end
end

UserInputService.InputBegan:Connect(updateSelection)
```

NextSelectionRight

Sets the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) which will
  be selected when the gamepad selector is moved to the right.

This property sets the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) selected when the
  user moves the [gamepad](https://create.roblox.com/docs/input/gamepad) selector to the right. If
  this property is empty, moving the gamepad to the right will not change the selected GUI.

Moving the gamepad selector to the right sets the [GuiService.SelectedObject](https://create.roblox.
  com/docs/reference/engine/classes/GuiService#SelectedObject) to this object unless the GUI is not
  [Selectable](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Selectable). Note
  that this property can be set to a GUI element even if it is not
  [Selectable](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Selectable), so you
  should ensure that the value of a GUI's selectable property matches your expected behavior.

See also [NextSelectionUp](https://create.roblox.com/docs/reference/engine/classes/GuiObject#NextSel
  ectionUp), [NextSelectionDown](https://create.roblox.com/docs/reference/engine/classes/GuiObject#N
  extSelectionDown), and [NextSelectionLeft](https://create.roblox.com/docs/reference/engine/classes
  /GuiObject#NextSelectionLeft).

Code Samples

Creating a Gamepad Selection Grid

This example demonstrates how to enable Gamepad navigation through a grid of GuiObject|GUI elements
  without manually having to connect the [GuiObject.NextSelectionUp](https://create.roblox.com/docs/
  reference/engine/classes/GuiObject#NextSelectionUp), [GuiObject.NextSelectionDown](https://create.
  roblox.com/docs/reference/engine/classes/GuiObject#NextSelectionDown), and
  GuiObject|NextSelectionRight, and [GuiObject.NextSelectionLeft](https://create.roblox.com/docs/ref
  erence/engine/classes/GuiObject#NextSelectionLeft) properties for every element in the grid.

Note that this code sample assumes your UIGridLayout is sorted by
  [name](https://create.roblox.com/docs/reference/engine/classes/UIGridLayout#SortOrder), where
  elements are named in successive numerical order.

The code relies on this to set the NextSelection properties for all GuiObjects in the same level as
  the UIGridLayout. In our example, the UIGridLayoutObject and GUI elements within the grid are all
  children of a Frame named *"Container"*. The code [gets the
  children](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) of
  *"Container"* and loops through each child. Children that are not GuiObjects are ignored. For each
  GUI element, the code attempts to assigned the NextSelection properties using the following logic:

1. Starting with 1, the name of all GUI elements match their position in the grid
2. Left: The item to the left will always be numbered 1 less than the current element
3. Right: The item to the left will always be numbered 1 more than the current element
4. Up: The item above (up) will always be number of GUIs in a row 1 less than the current element
5. Down: The item below (down) will always be the number of GUIs in a row more than the current
  element This logic also allows for the GUI elements at the begging and end of rows (excluding the
  first and last element) to wrap around to the next and previous rows. If an element doesn't exist
  to the left, right, up, or down, the NextSelection will remain nil and moving the Gamepad selector
  in the direction will not change the selected GUI.

This example also contains code to test the grid using the arrow keys (Up, Down, Left, Right) of
  your keyboard instead of a gamepad, just in case you don't have a gamepad to test with. This
  portion of code initially selects the element named *"1"* by assigning it to the [GuiService.Selec
  tedObject](https://create.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject)
  property.

```luau
-- Setup the Gamepad selection grid using the code below
local container = script.Parent:FindFirstChild("Container")
local grid = container:GetChildren()
local rowSize = container:FindFirstChild("UIGridLayout").FillDirectionMaxCells

for _, gui in pairs(grid) do
	if gui:IsA("GuiObject") then
		local pos = gui.Name

		-- Left edge
		gui.NextSelectionLeft = container:FindFirstChild(pos - 1)
		-- Right edge
		gui.NextSelectionRight = container:FindFirstChild(pos + 1)
		-- Above
		gui.NextSelectionUp = container:FindFirstChild(pos - rowSize)
		-- Below
		gui.NextSelectionDown = container:FindFirstChild(pos + rowSize)
	end
end

-- Test the Gamepad selection grid using the code below
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

GuiService.SelectedObject = container:FindFirstChild("1")

function updateSelection(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local key = input.KeyCode

		local selectedObject = GuiService.SelectedObject
		if not selectedObject then
			return
		end

		if key == Enum.KeyCode.Up then
			if not selectedObject.NextSelectionUp then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Down then
			if not selectedObject.NextSelectionDown then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Left then
			if not selectedObject.NextSelectionLeft then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Right then
			if not selectedObject.NextSelectionRight then
				GuiService.SelectedObject = selectedObject
			end
		end
	end
end

UserInputService.InputBegan:Connect(updateSelection)
```

NextSelectionUp

Sets the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) which will
  be selected when the gamepad selector is moved upward.

Code Samples

Creating a Gamepad Selection Grid

This example demonstrates how to enable Gamepad navigation through a grid of GuiObject|GUI elements
  without manually having to connect the [GuiObject.NextSelectionUp](https://create.roblox.com/docs/
  reference/engine/classes/GuiObject#NextSelectionUp), [GuiObject.NextSelectionDown](https://create.
  roblox.com/docs/reference/engine/classes/GuiObject#NextSelectionDown), and
  GuiObject|NextSelectionRight, and [GuiObject.NextSelectionLeft](https://create.roblox.com/docs/ref
  erence/engine/classes/GuiObject#NextSelectionLeft) properties for every element in the grid.

Note that this code sample assumes your UIGridLayout is sorted by
  [name](https://create.roblox.com/docs/reference/engine/classes/UIGridLayout#SortOrder), where
  elements are named in successive numerical order.

The code relies on this to set the NextSelection properties for all GuiObjects in the same level as
  the UIGridLayout. In our example, the UIGridLayoutObject and GUI elements within the grid are all
  children of a Frame named *"Container"*. The code [gets the
  children](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) of
  *"Container"* and loops through each child. Children that are not GuiObjects are ignored. For each
  GUI element, the code attempts to assigned the NextSelection properties using the following logic:

1. Starting with 1, the name of all GUI elements match their position in the grid
2. Left: The item to the left will always be numbered 1 less than the current element
3. Right: The item to the left will always be numbered 1 more than the current element
4. Up: The item above (up) will always be number of GUIs in a row 1 less than the current element
5. Down: The item below (down) will always be the number of GUIs in a row more than the current
  element This logic also allows for the GUI elements at the begging and end of rows (excluding the
  first and last element) to wrap around to the next and previous rows. If an element doesn't exist
  to the left, right, up, or down, the NextSelection will remain nil and moving the Gamepad selector
  in the direction will not change the selected GUI.

This example also contains code to test the grid using the arrow keys (Up, Down, Left, Right) of
  your keyboard instead of a gamepad, just in case you don't have a gamepad to test with. This
  portion of code initially selects the element named *"1"* by assigning it to the [GuiService.Selec
  tedObject](https://create.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject)
  property.

```luau
-- Setup the Gamepad selection grid using the code below
local container = script.Parent:FindFirstChild("Container")
local grid = container:GetChildren()
local rowSize = container:FindFirstChild("UIGridLayout").FillDirectionMaxCells

for _, gui in pairs(grid) do
	if gui:IsA("GuiObject") then
		local pos = gui.Name

		-- Left edge
		gui.NextSelectionLeft = container:FindFirstChild(pos - 1)
		-- Right edge
		gui.NextSelectionRight = container:FindFirstChild(pos + 1)
		-- Above
		gui.NextSelectionUp = container:FindFirstChild(pos - rowSize)
		-- Below
		gui.NextSelectionDown = container:FindFirstChild(pos + rowSize)
	end
end

-- Test the Gamepad selection grid using the code below
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

GuiService.SelectedObject = container:FindFirstChild("1")

function updateSelection(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local key = input.KeyCode

		local selectedObject = GuiService.SelectedObject
		if not selectedObject then
			return
		end

		if key == Enum.KeyCode.Up then
			if not selectedObject.NextSelectionUp then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Down then
			if not selectedObject.NextSelectionDown then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Left then
			if not selectedObject.NextSelectionLeft then
				GuiService.SelectedObject = selectedObject
			end
		elseif key == Enum.KeyCode.Right then
			if not selectedObject.NextSelectionRight then
				GuiService.SelectedObject = selectedObject
			end
		end
	end
end

UserInputService.InputBegan:Connect(updateSelection)
```

Position

Determines the pixel and scalar position of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject).

This property determines the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) pixel and scalar
  position using a [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2).
  Position is centered around the object's [GuiObject.AnchorPoint](https://create.roblox.com/docs/re
  ference/engine/classes/GuiObject#AnchorPoint).

The scalar position is relative to the size of the parent GUI element, if any.

The pixel portions of the [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2)
  value are the same regardless of the parent GUI's size. The values represent the position of the
  object in pixels. An object's actual pixel position can be read from the [GuiBase2d.AbsolutePositi
  on](https://create.roblox.com/docs/reference/engine/classes/GuiBase2d#AbsolutePosition) property.

Rotation

Determines the number of degrees by which the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) is rotated.

This property determines the number of degrees by which the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) is rotated.
  Rotation is relative to the center of the object, not the
  [AnchorPoint](https://create.roblox.com/docs/reference/engine/classes/GuiObject#AnchorPoint),
  meaning you cannot change the point of rotation. Additionally, this property is not compatible
  with [ClipsDescendants](https://create.roblox.com/docs/reference/engine/classes/GuiObject#ClipsDes
  cendants).

Selectable

Determine whether the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject)
  can be selected by a gamepad.

This property determines whether the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) can be selected
  when navigating GUIs using a gamepad.

If this property is true, a GUI can be selected. Selecting a GUI also sets the [GuiService.SelectedO
  bject](https://create.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject) property
  to that object.

When this is false, the GUI cannot be selected. However, setting this to false when a GUI is
  selected will not deselect it nor change the value of the [GuiService.SelectedObject](https://crea
  te.roblox.com/docs/reference/engine/classes/GuiService#SelectedObject) property.

Add [GuiObject.SelectionGained](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Se
  lectionGained) and [GuiObject.SelectionLost](https://create.roblox.com/docs/reference/engine/class
  es/GuiObject#SelectionLost) will not fire for the element. To deselect a GuiObject, you must
  change the [GuiService.SelectedObject](https://create.roblox.com/docs/reference/engine/classes/Gui
  Service#SelectedObject) property.

This property is useful if a GUI is connected to several GUIs via properties such as this [GuiObject
  .NextSelectionUp](https://create.roblox.com/docs/reference/engine/classes/GuiObject#NextSelectionU
  p), [GuiObject.NextSelectionDown](https://create.roblox.com/docs/reference/engine/classes/GuiObjec
  t#NextSelectionDown),
  [NextSelectionRight](https://create.roblox.com/docs/reference/engine/classes/GuiObject), or
  [NextSelectionLeft](https://create.roblox.com/docs/reference/engine/classes/GuiObject). Rather
  than change all of the properties so that the Gamepad cannot select the GUI, you can disable its
  Selectable property to temporarily prevent it from being selected. Then, when you want the gamepad
  selector to be able to select the GUI, simply re-enable its selectable property.

Code Samples

Limiting TextBox Selection

The example below offers a simple demonstration on how to use the
  [GuiObject.Selectable](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Selectabl
  e) property to limit when a GUI element can be selected by the Gamepad navigator.

When a TextBox has gains focus, it can be selected. However, when a TextBox loses focus it can no
  longer be selected.

Although this is a simple demonstration, the property can also be used to prevent the navigator from
  selecting UI elements that exist for cosmetic rather than functional purposes. For instance, while
  the buttons on a menu screen should be selectable, the title image should not be.

```luau
local GuiService = game:GetService("GuiService")

local textBox = script.Parent

local function gainFocus()
	textBox.Selectable = true
	GuiService.SelectedObject = textBox
end

local function loseFocus(_enterPressed, _inputObject)
	GuiService.SelectedObject = nil
	textBox.Selectable = false
end

-- The FocusLost and FocusGained event will fire because the textBox
-- is of type TextBox
textBox.Focused:Connect(gainFocus)
textBox.FocusLost:Connect(loseFocus)
```

SelectionOrder

The order of [GuiObjects](https://create.roblox.com/docs/reference/engine/classes/GuiObject)
  selected by the gamepad UI selection.

GuiObject.SelectionOrder:[number](https://create.roblox.com/docs/luau/numbers)

GuiObjects with a lower SelectionOrder are selected earlier than GuiObjects with a higher
  SelectionOrder when starting the gamepad selection or calling
  [GuiService:Select()](https://create.roblox.com/docs/reference/engine/classes/GuiService#Select)
  on an ancestor. This property does not affect directional navigation. Default value is 0.

Size

Determines the pixel and scalar size of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject).

This property determines the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) scalar and pixel
  size using a [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2).

The scalar size is relative to the size of the parent GUI element, if any.

The pixel portions of the [UDim2](https://create.roblox.com/docs/reference/engine/datatypes/UDim2)
  value are the same regardless of the parent GUI's size. The values represent the size of the
  object in pixels. An object's actual pixel size can be read from the [GuiBase2d.AbsoluteSize](http
  s://create.roblox.com/docs/reference/engine/classes/GuiBase2d#AbsoluteSize) property.

If the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) has a parent,
  its size along each axis is also influenced by the parent's [SizeConstraint](https://create.roblox
  .com/docs/reference/engine/classes/GuiObject#SizeConstraint).

Code Samples

Health Bar

This code sample allows you to create a simple color-changing health bar using two nested Frames.
  Paste this into a LocalScript on the inner frame.

```luau
local Players = game:GetService("Players")

local player = Players.LocalPlayer

-- Paste script into a LocalScript that is
-- parented to a Frame within a Frame
local frame = script.Parent
local container = frame.Parent
container.BackgroundColor3 = Color3.new(0, 0, 0) -- black

-- This function is called when the humanoid's health changes
local function onHealthChanged()
	local human = player.Character.Humanoid
	local percent = human.Health / human.MaxHealth
	-- Change the size of the inner bar
	frame.Size = UDim2.fromScale(percent, 1)
	-- Change the color of the health bar
	if percent < 0.1 then
		frame.BackgroundColor3 = Color3.new(1, 0, 0) -- black
	elseif percent < 0.4 then
		frame.BackgroundColor3 = Color3.new(1, 1, 0) -- yellow
	else
		frame.BackgroundColor3 = Color3.new(0, 1, 0) -- green
	end
end

-- This function runs is called the player spawns in
local function onCharacterAdded(character)
	local human = character:WaitForChild("Humanoid")
	-- Pattern: update once now, then any time the health changes
	human.HealthChanged:Connect(onHealthChanged)
	onHealthChanged()
end

-- Connect our spawn listener; call it if already spawned
player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end
```

SizeConstraint

Sets the [Size](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Size) axes that
  the [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) will be based
  on, relative to the size of its parent.

This property sets the
  [Size](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Size) axes that the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) will be based on,
  relative to the size of its parent.

This property is useful for creating GUI objects that are meant to scale with either the width or
  height of a parent object, but not both, effectively preserving the aspect ratio of the object.

Visible

Determines whether the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) and its descendants
  will be rendered.

Code Samples

UI Window

This code sample adds open/close functionality to a Window UI. Paste as a LocalScript that is a
  sibling of a Frame named Window, a TextButton/ImageButton named Window, and a
  TextButton/ImageButton within the Window called Close.

```luau
local gui = script.Parent
local window = gui:WaitForChild("Window")
local toggleButton = gui:WaitForChild("ToggleWindow")
local closeButton = window:WaitForChild("Close")

local function toggleWindowVisbility()
	-- Flip a boolean using the `not` keyword
	window.Visible = not window.Visible
end

toggleButton.Activated:Connect(toggleWindowVisbility)
closeButton.Activated:Connect(toggleWindowVisbility)
```

ZIndex

Determines the order in which a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) renders relative to
  others.

This property determines the order in which a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) renders relative to
  others.

By default, [GuiObjects](https://create.roblox.com/docs/reference/engine/classes/GuiObject) render
  in ascending priority order where those with lower
  [ZIndex](https://create.roblox.com/docs/reference/engine/classes/GuiObject#ZIndex) values are
  rendered under those with higher values. You can change the render order within a
  [ScreenGui](https://create.roblox.com/docs/reference/engine/classes/ScreenGui),
  [SurfaceGui](https://create.roblox.com/docs/reference/engine/classes/SurfaceGui), or
  [BillboardGui](https://create.roblox.com/docs/reference/engine/classes/BillboardGui) by changing
  the value of its [ZIndexBehavior](https://create.roblox.com/docs/reference/engine/classes/LayerCol
  lector#ZIndexBehavior).

If you are unsure if you'll need to add an element between two existing elements in the future, it's
  a good practice to use multiples of 100 (0, 100, 200, etc.). This ensures a large gap of render
  order values which you can use for elements layered in-between other elements.

See also
  [LayoutOrder](https://create.roblox.com/docs/reference/engine/classes/GuiObject#LayoutOrder) which
  controls the sorting order of a
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) when used with a
  layout structure such as
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) or
  [UIGridLayout](https://create.roblox.com/docs/reference/engine/classes/UIGridLayout).

Methods

Events

InputBegan

Fired when a user begins interacting via a Human-Computer Interface device (Mouse button down, touch
  begin, keyboard button down, etc).

Code Samples

Tracking the Beginning of Input on a GuiObject

The following example demonstrates one of many usage examples of handling user input from InputBegan
  depending on its type.

In order for this to work as expected, it must be placed in a LocalScript and a child of *gui*.

```luau
-- In order to use the InputBegan event, you must specify the GuiObject
local gui = script.Parent

-- A sample function providing multiple usage cases for various types of user input
local function inputBegan(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		print("A key is being pushed down! Key:", input.KeyCode)
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		print("The left mouse button has been pressed down at", input.Position)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		print("The right mouse button has been pressed down at", input.Position)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		print("A touchscreen input has started at", input.Position)
	elseif input.UserInputType == Enum.UserInputType.Gamepad1 then
		print("A button is being pressed on a gamepad! Button:", input.KeyCode)
	end
end

gui.InputBegan:Connect(inputBegan)
```

InputChanged

Fired when a user changes how they're interacting via a Human-Computer Interface device (Mouse
  button down, touch begin, keyboard button down, etc).

Code Samples

GuiObject InputChang...


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/TextBox
---
![TextBox](https://assets.create.roblox.com/docs/ce2ac23457e1703885799d21055e1b44c0231eef/assets/eng
  ine-reference-icons/TextBox-Dark.webp)TextBox

A 2D user interface element that displays player-editable text.

A TextBox allows the player to provide text input. It behaves similarly to a
  [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton), except that a
  single TextBox can be put in focus by clicking, tapping, or gamepad selection. While in focus, the
  player can use a keyboard to change the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) property.

- If there is no text, the
  [PlaceholderText](https://create.roblox.com/docs/reference/engine/classes/TextBox#PlaceholderText)
  will be visible. This is useful prompting players of the kind or format of data they should input.
- By default, the
  [ClearTextOnFocus](https://create.roblox.com/docs/reference/engine/classes/TextBox#ClearTextOnFocu
  s) property is enabled and ensures there is no existing text when a TextBox is focused. This may
  not be desirable for text that should be editable by the player.
- The [MultiLine](https://create.roblox.com/docs/reference/engine/classes/TextBox#MultiLine)
  property allows players to enter multiple lines of text with newline characters (\n).

#### Focus State

It is possible to detect and change the focus state of a TextBox:

- You can use
  [CaptureFocus](https://create.roblox.com/docs/reference/engine/classes/TextBox#CaptureFocus) when
  a dialogue appears so that the player doesn't have to click on a TextBox when it becomes
  available; you can use [ContextActionService:BindAction()](https://create.roblox.com/docs/referenc
  e/engine/classes/ContextActionService#BindAction) to bind a certain key to focus a TextBox using
  this function. When a TextBox comes into focus, the
  [Focused](https://create.roblox.com/docs/reference/engine/classes/TextBox#Focused) event fires.
- You can detect if a certain TextBox is in focus by using
  [IsFocused](https://create.roblox.com/docs/reference/engine/classes/TextBox#IsFocused).
  Alternatively, [UserInputService:GetFocusedTextBox()](https://create.roblox.com/docs/reference/eng
  ine/classes/UserInputService#GetFocusedTextBox) can be used to check if any TextBox is in focus.
- When the player is done inputting text, the
  [FocusLost](https://create.roblox.com/docs/reference/engine/classes/TextBox#FocusLost) event
  fires, indicating if the player pressed Enter to submit text along with the
  [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) that caused the
  loss of focus. When using on-screen keyboards on mobile and console, [ReturnPressedFromOnScreenKey
  board](https://create.roblox.com/docs/reference/engine/classes/TextBox#ReturnPressedFromOnScreenKe
  yboard) may also fire.
- If some more important matter comes up during gameplay, you can
  [ReleaseFocus](https://create.roblox.com/docs/reference/engine/classes/TextBox#ReleaseFocus) of
  the TextBox so that a player's keyboard input returns to your game.

#### Text Editing

A TextBox supports text selection through its
  [CursorPosition](https://create.roblox.com/docs/reference/engine/classes/TextBox#CursorPosition)
  and
  [SelectionStart](https://create.roblox.com/docs/reference/engine/classes/TextBox#SelectionStart)
  properties. Using [GetPropertyChangedSignal](https://create.roblox.com/docs/reference/engine/class
  es/Object#GetPropertyChangedSignal), you can detect when a selection changes. Additionally, it is
  possible for players to copy and paste text within a TextBox, enabling basic clipboard support.
  When the cursor moves outside the visible area while typing or navigating, the TextBox
  automatically scrolls its viewport to keep the cursor in view.

Text Filtering Notice Games that facilitate player-to-player communication using text, such as
  custom chat or nametags, must properly filter such text using [TextService:FilterStringAsync()](ht
  tps://create.roblox.com/docs/reference/engine/classes/TextService#FilterStringAsync) or [Chat:Filt
  erStringAsync()](https://create.roblox.com/docs/reference/engine/classes/Chat#FilterStringAsync).
  If this is not properly done, your game may receive moderation action.

Code Samples

TextBox Secret Word

This code sample creates a password-like interface for a TextBox, giving visual feedback on the
  player's input.

```luau
-- Place this code in a LocalScript inside a TextBox
local textBox = script.Parent

local secretWord = "roblox"
local colorNormal = Color3.new(1, 1, 1) -- white
local colorWrong = Color3.new(1, 0, 0) -- red
local colorCorrect = Color3.new(0, 1, 0) -- green

-- Initialize the state of the textBox
textBox.ClearTextOnFocus = true
textBox.Text = ""
textBox.Font = Enum.Font.Code
textBox.PlaceholderText = "What is the secret word?"
textBox.BackgroundColor3 = colorNormal

local function onFocused()
	textBox.BackgroundColor3 = colorNormal
end

local function onFocusLost(enterPressed, _inputObject)
	if enterPressed then
		local guess = textBox.Text
		if guess == secretWord then
			textBox.Text = "ACCESS GRANTED"
			textBox.BackgroundColor3 = colorCorrect
		else
			textBox.Text = "ACCESS DENIED"
			textBox.BackgroundColor3 = colorWrong
		end
	else
		-- The player stopped editing without pressing Enter
		textBox.Text = ""
		textBox.BackgroundColor3 = colorNormal
	end
end

textBox.FocusLost:Connect(onFocusLost)
textBox.Focused:Connect(onFocused)
```

API Reference

Properties

ClearTextOnFocus

Determines whether clicking on the TextBox will clear its
  [TextBox.Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) property.

Determines whether clicking on the TextBox will clear its
  [TextBox.Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) property

ContentText

This property provides a copy of
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) that contains exactly
  what is being rendered by the
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox). This is useful for
  eliminating style tags used for [rich text](https://create.roblox.com/docs/ui/rich-text) markup;
  for example, when
  [RichText](https://create.roblox.com/docs/reference/engine/classes/TextBox#RichText) is enabled,
  the [ContentText](https://create.roblox.com/docs/reference/engine/classes/TextBox#ContentText)
  property shows the text as it appears to the user.

| RichText | Text | ContentText |
|---|---|---|
| false | <b>Hello,<br/> world!</b> | <b>Hello,<br/> world!</b> |
| true | <b>Hello,<br/> world!</b> | Hello, world! |

CursorPosition

Determines the offset of the text cursor in bytes, or -1 if there is no cursor.

This property determines the offset of the text cursor in bytes, or -1 if the TextBox is not
  currently being edited. A value of 1 represents the position before the first byte in the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) property. When used
  in conjunction with the
  [SelectionStart](https://create.roblox.com/docs/reference/engine/classes/TextBox#SelectionStart)
  property, it is possible to both get and set selected text within a TextBox.

Note that the units of this property are bytes and that many unicode characters such as emoji are
  longer than 1 byte. For instance, if a player types in "Hello👋" ("Hello" immediately followed by
  the waving hand sign), the cursor position would be 10, not 7, since the emoji uses 4 bytes.

Code Samples

TextBox Selections

```luau
local textBox = script.Parent

local function showSelection()
	if textBox.CursorPosition == -1 or textBox.SelectionStart == -1 then
		print("No selection")
	else
		local selectedText = string.sub(
			textBox.Text,
			math.min(textBox.CursorPosition, textBox.SelectionStart),
			math.max(textBox.CursorPosition, textBox.SelectionStart)
		)
		print('The selection is:"', selectedText, '"')
	end
end

textBox:GetPropertyChangedSignal("CursorPosition"):Connect(showSelection)
textBox:GetPropertyChangedSignal("SelectionStart"):Connect(showSelection)
```

Font

Determines the font used to render text.

This property selects one of several pre-defined
  [Enum.Font](https://create.roblox.com/docs/reference/engine/enums/Font) fonts with which the UI
  element will render its text. Some fonts have bold, italic, and/or light variants.

This property is kept in sync with the
  [TextBox.FontFace](https://create.roblox.com/docs/reference/engine/classes/TextBox#FontFace)
  property. When setting Font, the
  [FontFace](https://create.roblox.com/docs/reference/engine/classes/TextBox#FontFace) property will
  be set to
  [Font.fromEnum(value)](https://create.roblox.com/docs/reference/engine/datatypes/Font#fromEnum).

FontFace

Determines the font face used to render text.

This property is similar to the
  [Font](https://create.roblox.com/docs/reference/engine/classes/TextBox#Font) property but allows
  setting fonts that don't exist in
  [Enum.Font](https://create.roblox.com/docs/reference/engine/enums/Font).

This property is kept in sync with the
  [TextBox.Font](https://create.roblox.com/docs/reference/engine/classes/TextBox#Font) property.
  When setting FontFace, the
  [Font](https://create.roblox.com/docs/reference/engine/classes/TextBox#Font) property is set to
  the corresponding enum value, or to
  [Enum.Font.Unknown](https://create.roblox.com/docs/reference/engine/enums/Font#Unknown) if there
  are no matches.

LineHeight

Scales the spacing between lines of text in the TextBox.

Controls the height of lines, as a multiple of the font's em square size, by scaling the spacing
  between lines of text in the TextBox. Valid values range from 1.0 (default) to 3.0.

MaxVisibleGraphemes

The maximum number of graphemes the TextBox can show.

TextBox.MaxVisibleGraphemes:[number](https://create.roblox.com/docs/luau/numbers)

This property controls the maximum number of graphemes (or units of text) that are shown on the
  TextBox, regardless of whether it's showing the
  [PlaceholderText](https://create.roblox.com/docs/reference/engine/classes/TextBox#PlaceholderText)
  or [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text).

Changing the property does not change the position or size of the visible graphemes; the layout will
  be calculated as if all graphemes are visible.

Setting the property to -1 disables the limit and shows the entirety of the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text).

MultiLine

When set to true, text inside a TextBox is able to move onto multiple lines.

When set to true, text inside a TextBox is able to move onto multiple lines. This also enables
  players to use the Enter key to move onto a new line.

OpenTypeFeatures

Applies OpenType typographic features to the text rendered by the
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox).

TextBox.OpenTypeFeatures:[string](https://create.roblox.com/docs/luau/strings)

Comma-separated list of OpenType feature tags applied when the
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) shapes and renders its
  text, such as zero for slashed zeros or ss03 for a stylistic set. Defaults to an empty string (no
  additional features).

Each entry uses standard OpenType feature-string syntax (for example, zero or ss03). Only a
  supported subset is applied; an unsupported feature, malformed string, or bracketed partial-
  enabling syntax (for example, zero[1:3]) is rejected, with the reason in [OpenTypeFeaturesError](h
  ttps://create.roblox.com/docs/reference/engine/classes/TextBox#OpenTypeFeaturesError).

Supports [styling](https://create.roblox.com/docs/ui/styling).

OpenTypeFeaturesError

TextBox.OpenTypeFeaturesError:[string](https://create.roblox.com/docs/luau/strings)

Read-only error, if any, from parsing and applying [OpenTypeFeatures](https://create.roblox.com/docs
  /reference/engine/classes/TextBox#OpenTypeFeatures). Defaults to an empty string when the
  requested features applied successfully.

An error is produced when:

- The feature string is malformed and cannot be parsed.
- A requested feature is not in the supported set.
- A bracketed range syntax is used (partial feature enabling is not supported).

PlaceholderColor3

Sets the text color that gets used when no text has been entered into the TextBox.

TextBox.PlaceholderColor3:[Color3](https://create.roblox.com/docs/reference/engine/datatypes/Color3)

Sets the text color that gets used when no text has been entered into the TextBox.

PlaceholderText

Sets the text that gets displayed when no text has been entered into the TextBox.

TextBox.PlaceholderText:[string](https://create.roblox.com/docs/luau/strings)

Sets the text that gets displayed when no text has been entered into the TextBox.

RichText

Determines whether the TextBox renders the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) string using rich
  text formatting.

This property determines whether the TextBox renders the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) string using [rich
  text](https://create.roblox.com/docs/ui/rich-text) formatting. Rich text uses simple markup tags
  to style sections of the string in bold, italics, specific colors, and more.

Note that when the TextBox has this property enabled and the box gains focus, the player will be
  able to edit and interact with the complete XML string, including all of the formatting tags. When
  focus is lost, the text will automatically parse and render the tags as rich text.

SelectionStart

Determines the starting position of a text selection.

Determines the starting position of a text selection, or -1 if the TextBox has no range of selected
  text. This property uses the same positioning logic as
  [CursorPosition](https://create.roblox.com/docs/reference/engine/classes/TextBox#CursorPosition).
  SelectionStart will be greater than
  [CursorPosition](https://create.roblox.com/docs/reference/engine/classes/TextBox#CursorPosition)
  if the cursor is at the beginning of a selection, and less than
  [CursorPosition](https://create.roblox.com/docs/reference/engine/classes/TextBox#CursorPosition)
  if the cursor is at the end.

Code Samples

TextBox Selections

```luau
local textBox = script.Parent

local function showSelection()
	if textBox.CursorPosition == -1 or textBox.SelectionStart == -1 then
		print("No selection")
	else
		local selectedText = string.sub(
			textBox.Text,
			math.min(textBox.CursorPosition, textBox.SelectionStart),
			math.max(textBox.CursorPosition, textBox.SelectionStart)
		)
		print('The selection is:"', selectedText, '"')
	end
end

textBox:GetPropertyChangedSignal("CursorPosition"):Connect(showSelection)
textBox:GetPropertyChangedSignal("SelectionStart"):Connect(showSelection)
```

ShowNativeInput

If set to true, input native to the platform is used instead of Roblox's built-in keyboard.

If set to true, input native to the platform is used instead of Roblox's built-in keyboard.

Text

Determines the string rendered by the TextBox element.

This property determines the text content rendered by the TextBox element. The visual properties of
  the string rendered to the screen is determined by
  [TextColor3](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextColor3), [TextTra
  nsparency](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextTransparency),
  [TextSize](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextSize),
  [FontFace](https://create.roblox.com/docs/reference/engine/classes/TextBox#FontFace), and other
  properties.

It is possible to render emoji such as 👋 and other symbols. These special symbols aren't affected by
  the [TextColor3](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextColor3)
  property.

This property may contain newline characters, but it is not possible to type newline characters
  within the Properties window. Similarly, this property may contain a tab character, but it will
  render as a space instead.

TextBounds

The size of a TextBox element's text in offsets.

This read-only property reflects the absolute size of rendered text in offsets. In other words, if
  you were to try to fit text into a rectangle, this property would reflect the minimum dimensions
  of the rectangle you would need in order to fit the text.

Using [TextService:GetTextSize()](https://create.roblox.com/docs/reference/engine/classes/TextServic
  e#GetTextSize), you can predict what TextBounds will be on a TextLabel given a string,
  [Font](https://create.roblox.com/docs/reference/engine/classes/TextBox#Font),
  [TextSize](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextSize) and frame
  size.

TextColor3

Determines the color of non-placeholder rendered text.

This property determines the color of non-placeholder text rendered by the TextBox. Text is rendered
  after the text stroke.

Code Samples

Vowel Detector

This code sample, when placed within a TextBox, will turn the text color red if the typed string
  contains no vowels (A, E, I, O or U).

```luau
local textBox = script.Parent

local function hasVowels(str)
	return str:lower():find("[aeiou]")
end

local function onTextChanged()
	local text = textBox.Text
	-- Check for vowels
	if hasVowels(text) then
		textBox.TextColor3 = Color3.new(0, 0, 0) -- Black
	else
		textBox.TextColor3 = Color3.new(1, 0, 0) -- Red
	end
end

textBox:GetPropertyChangedSignal("Text"):Connect(onTextChanged)
```

TextEditable

Determines whether the player can change the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text).

This property determines whether the player can change the
  [Text](https://create.roblox.com/docs/reference/engine/classes/TextBox#Text) through input. It is
  recommended to disable [ClearTextOnFocus](https://create.roblox.com/docs/reference/engine/classes/
  TextBox#ClearTextOnFocus) when this property is disabled, otherwise the text can be cleared on-
  focus.

TextFits

Whether the text fits within the constraints of the TextBox.

Whether the text fits within the constraints of the TextBox.

TextScaled

Changes whether text is resized to fit within the TextBox.

This property determines whether text is scaled so that it fills the box's entire space. When
  enabled, [TextSize](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextSize) is
  ignored and
  [TextWrapped](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextWrapped) is
  automatically enabled. When this property is used for on-screen UI, it may be helpful to use a [UI
  TextSizeConstraint](https://create.roblox.com/docs/reference/engine/classes/UITextSizeConstraint)
  to restrict the range of possible text sizes.

See
  [TextLabel.TextScaled](https://create.roblox.com/docs/reference/engine/classes/TextLabel#TextScale
  d) for additional recommendations when using this property.

TextSize

Determine the line height of text in offsets.

This property determines the height in offsets of one line of rendered text. The unit is in offsets,
  not points as in many document editing programs.

TextStrokeColor3

Determines the color of the text stroke (outline).

TextBox.TextStrokeColor3:[Color3](https://create.roblox.com/docs/reference/engine/datatypes/Color3)

This property sets the color of the stroke (outline) of the rendered text. This property and [TextSt
  rokeTransparency](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextStrokeTransp
  arency) determine the visual appearance of the text stroke.

TextStrokeTransparency

Determines the transparency of the text stroke (outline).

TextBox.TextStrokeTransparency:[number](https://create.roblox.com/docs/luau/numbers)

This property sets the transparency of the stroke (outline) of the rendered text. This property and
  [TextStrokeColor3](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextStrokeColor
  3) determine the visual appearance of the text stroke.

Since text stroke is simply multiple renderings of the same transparency, this property is
  essentially multiplicative on itself four times over; for example a TextStrokeTransparency of 0.5
  appears about the same as [TextTransparency](https://create.roblox.com/docs/reference/engine/class
  es/TextBox#TextTransparency) of 0.0625, or 0.5^4.

TextTransparency

Determines the transparency of the rendered text.

TextBox.TextTransparency:[number](https://create.roblox.com/docs/luau/numbers)

This property determines the transparency of all the text rendered by the TextBox.

TextTruncate

Controls the truncation of the text displayed in the TextBox.

Controls the truncation of the text displayed in the TextBox.

TextWrapped

Determines if text wraps to multiple lines within the TextBox element space, truncating excess text.

When enabled, this property will render text on multiple lines within a TextBox element's space so
  that [TextBounds](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextBounds) will
  never exceed the [GuiBase2d.AbsoluteSize](https://create.roblox.com/docs/reference/engine/classes/
  GuiBase2d#AbsoluteSize) of the element.

This is achieved by breaking long lines of text into multiple lines. Line breaks will prefer
  whitespace; should a long unbroken word exceed the width of the element, that word will be broken
  into multiple lines.

If further line breaks would cause the vertical height of the text (the Y component of
  [TextBox.TextBounds](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextBounds))
  to exceed the vertical height of the element (the Y component of [GuiBase2d.AbsoluteSize](https://
  create.roblox.com/docs/reference/engine/classes/GuiBase2d#AbsoluteSize)), then that line will not
  be rendered at all.

TextXAlignment

Determines the horizontal alignment of the rendered text.

This property determines the horizontal alignment of text rendered within the TextBox element's
  space. It can be used in conjunction with
  [TextYAlignment](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextYAlignment)
  to fully determine text alignment on both axes.

This property does not affect the read-only properties
  [TextBounds](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextBounds) and
  [TextFits](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextFits).

TextYAlignment

Determines the vertical alignment of the rendered text.

This property determines the vertical alignment of text rendered within the TextBox element's space.
  It can be used in conjunction with
  [TextXAlignment](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextXAlignment)
  to fully determine text alignment on both axes.

This property does not affect the read-only properties
  [TextBounds](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextBounds) and
  [TextFits](https://create.roblox.com/docs/reference/engine/classes/TextBox#TextFits).

Methods

CaptureFocus

Forces the client to focus on the TextBox.

TextBox:CaptureFocus():()

Returns
()

Forces the client to focus on the TextBox.

Code Samples

Capture TextBox Focus

This code sample causes the client to focus on the parent
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) when the player presses
  the Q key.

```luau
local UserInputService = game:GetService("UserInputService")

local textBox = script.Parent

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Q then
		textBox:CaptureFocus()
	end
end)
```

IsFocused

Whether the TextBox currently has focus.

Returns

Returns true if the TextBox is focused or false if it is not.

Returns true if the TextBox is focused or false if it is not.

ReleaseFocus

Forces the client to unfocus the TextBox.

TextBox:ReleaseFocus(submitted:[boolean](https://create.roblox.com/docs/luau/booleans)):()

Parameters

| submitted:[boolean](https://create.roblox.com/docs/luau/booleans) Default Value: false Whether the [TextBox.FocusLost](https://create.roblox.com/docs/reference/engine/classes/TextBox#FocusLost) event's enterPressed parameter reports true, as if the player pressed Enter to submit text. Defaults to false. |
|---|

Returns
()

Forces the client to unfocus the TextBox. The submitted parameter lets you override the enterPressed
  parameter in the
  [TextBox.FocusLost](https://create.roblox.com/docs/reference/engine/classes/TextBox#FocusLost)
  event.

Code Samples

Release TextBox Focus

This code sample causes the client to release focus on the parent
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) (if focused) when the
  player presses the Escape key.

```luau
local UserInputService = game:GetService("UserInputService")

local textBox = script.Parent

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Escape and textBox.IsFocused then
		textBox:ReleaseFocus()
	end
end)
```

Events

Focused

Fires when the TextBox gains focus.

This event fires when the TextBox gains focus, typically when a player clicks/taps on the TextBox to
  begin text entry. Also fires if TextBox focus is forced through
  [CaptureFocus()](https://create.roblox.com/docs/reference/engine/classes/TextBox#CaptureFocus).

This event can be used alongside
  [FocusLost](https://create.roblox.com/docs/reference/engine/classes/TextBox#FocusLost) to track
  when a TextBox both gains and loses focus.

Code Samples

TextBox Focus

```luau
local textBox = script.Parent

textBox.Focused:Connect(function()
	print("Focused!")
end)

textBox.FocusLost:Connect(function()
	print("Focus lost!")
end)
```

FocusLost

Fires when the TextBox loses its focus.

Parameters

| enterPressed:[boolean](https://create.roblox.com/docs/luau/booleans) A boolean indicating whether the client pressed Enter to lose focus (true) or not (false). |
|---|
| inputThatCausedFocusLoss:[InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) An [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) instance indicating the type of input that caused the TextBox to lose focus. |

This event fires when the TextBox loses its focus, typically when a player clicks/taps outside of it
  or presses Enter. Also fires if TextBox focus release is forced through
  [ReleaseFocus()](https://create.roblox.com/docs/reference/engine/classes/TextBox#ReleaseFocus).

This event can be used alongside
  [FocusLost](https://create.roblox.com/docs/reference/engine/classes/TextBox#FocusLost) to track
  when a TextBox both gains and loses focus.

Code Samples

TextBox Focus

```luau
local textBox = script.Parent

textBox.Focused:Connect(function()
	print("Focused!")
end)

textBox.FocusLost:Connect(function()
	print("Focus lost!")
end)
```

FocusLost

This example works when placed in a
  [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) that is the
  child of a TextBox. When the TextBox loses focus, the example prints either:

1. "Player pressed Enter" - if the TextBox lost focus because the player pressed the Enter key. *or*
2. "Player pressed InputObject.*KeyCode*" - where "*KeyCode*" is the
  [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) KeyCode
  property of the input that caused the TextBox to lose focus. For example, pressing the Escape
  (esc) key to exit TextBox focus returns an InputObject instance with the KeyCode
  'InputObject.Escape'.

```luau
local textBox = script.Parent

local function onFocusLost(enterPressed, inputThatCausedFocusLost)
	if enterPressed then
		print("Player pressed Enter")
	else
		print("Player pressed", inputThatCausedFocusLost.KeyCode)
	end
end

textBox.FocusLost:Connect(onFocusLost)
```

TextBox.FocusLost1

The example shown below will print "Focus was lost because enter was pressed!" whenever the TextBox
  loses focus as a result of the enter key being pressed.

```luau
local gui = script.Parent
local textBox = gui.TextBox

local function focusLost(enterPressed)
	if enterPressed then
		print("Focus was lost because enter was pressed!")
	else
		print("Focus was lost without enter being pressed")
	end
end

textBox.FocusLost:Connect(focusLost)
```

ReturnPressedFromOnScreenKeyboard

Fires when the TextBox is focused and the player presses the on-screen keyboard's return/enter
  button.

On mobile and console, this event fires when the TextBox is focused and the player presses the on-
  screen keyboard's return/enter button.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/UIListLayout
---
![UIListLayout](https://assets.create.roblox.com/docs/ce2ac23457e1703885799d21055e1b44c0231eef/asset
  s/engine-reference-icons/UIListLayout-Dark.webp)UIListLayout

Positions sibling UI elements in rows or columns within the parent UI container.

A [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) positions
  sibling UI elements in rows or columns within the parent UI container, based on the [FillDirection
  ](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection). The
  [Position](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Position) and
  [Rotation](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Rotation) properties
  of each sibling [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) are
  either ignored or overridden by the list layout, while each sibling retains its defined
  [Size](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Size) unless the layout
  is configured to utilize a flex layout. See [List and Flex
  Layouts](https://create.roblox.com/docs/ui/list-flex-layouts) for further information.

![UIListLayouts illustrating FillDirection of either horizontal
or vertical.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/FillDirection.png)

To control the layout order of siblings, set
  [SortOrder](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#SortOrder) to
  either [Enum.SortOrder.Name](https://create.roblox.com/docs/reference/engine/enums/SortOrder#Name)
  or [Enum.SortOrder.LayoutOrder](https://create.roblox.com/docs/reference/engine/enums/SortOrder#La
  youtOrder), then rename siblings in alphanumerical order or set their
  [LayoutOrder](https://create.roblox.com/docs/reference/engine/classes/GuiObject#LayoutOrder)
  value, respectively.
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) will
  automatically re‑layout elements when elements are added/removed, or if a sibling's
  [Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name) or
  [LayoutOrder](https://create.roblox.com/docs/reference/engine/classes/GuiObject#LayoutOrder)
  changes.

![List layout examples illustrating numerical LayoutOrder
sorting or alphanumerical Name sorting.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/SortOrder.png)

Padding between siblings is controlled through the
  [Padding](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#Padding) property,
  and wrapping within the parent container's bounds through the
  [Wraps](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#Wraps) boolean.
  Alignment of siblings within the parent container is controlled through [HorizontalAlignment](http
  s://create.roblox.com/docs/reference/engine/classes/UIListLayout#HorizontalAlignment) and [Vertica
  lAlignment](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#VerticalAlignment
  ) unless the layout is configured to utilize a [flex
  layout](https://create.roblox.com/docs/ui/list-flex-layouts#flex-layouts).

Note that there are performance implications of using a
  [flex‑enabled](https://create.roblox.com/docs/ui/list-flex-layouts#flex-layouts) list layout,
  since extra calculations are needed to calculate flex basis sizes, flexed sizes, and line
  wrapping. Flex is enabled on a
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) when the
  following properties are set, or if any
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) sibling has a
  [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parented to it:

API Reference

Properties

HorizontalFlex

Controls how to distribute extra horizontal space.

When the list layout's
  [FillDirection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection
  ) is set to [Enum.FillDirection.Horizontal](https://create.roblox.com/docs/reference/engine/enums/
  FillDirection#Horizontal), the [HorizontalFlex](https://create.roblox.com/docs/reference/engine/cl
  asses/UIListLayout#HorizontalFlex) property specifies how to distribute extra horizontal space in
  the parent container.

| Setting | Sibling Behavior |
|---|---|
| [None](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#None) | No flex behavior; siblings maintain their defined width. |
| [Fill](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#Fill) | Siblings resize horizontally to fill the entire parent container, overriding their defined width. The number of siblings in a row remain unchanged; for example, if three siblings fit horizontally within the container's width under the [None](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#None) setting, those three siblings will resize to fill the entire width. |
| [SpaceAround](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceAround) | Siblings maintain their defined width. Equal spacing is added on both sides of each sibling. |
| [SpaceBetween](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceBetween) | Siblings maintain their defined width. Equal spacing is added **between** siblings, but no additional space is added **around** siblings. |
| [SpaceEvenly](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceEvenly) | Siblings maintain their defined width. Equal spacing is added both **between** and **around** siblings. |

![UIListLayout examples showing how each HorizontalFlex option affects the size and spacing of
  sibling UI objects.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/HorizontalFlex-Options.png)

##### Cross-Direction Behavior

In vertical list layouts
  ([FillDirection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirectio
  n) set to [Enum.FillDirection.Vertical](https://create.roblox.com/docs/reference/engine/enums/Fill
  Direction#Vertical)), the [HorizontalFlex](https://create.roblox.com/docs/reference/engine/classes
  /UIListLayout#HorizontalFlex) property specifies how to distribute the siblings across the
  horizontal cross‑direction. In such layouts, a setting of [Enum.UIFlexAlignment.Fill](https://crea
  te.roblox.com/docs/reference/engine/enums/UIFlexAlignment#Fill) makes the siblings fill the entire
  horizontal space while vertical spacing adheres to
  [VerticalFlex](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#VerticalFlex).

![Diagram showing how HorizontalFlex affects the horizontal size of sibling UI objects when the
  UIListLayout fill direction is set to
  vertical.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/HorizontalFlex-Cross-Direction.png)

##### AutomaticSize Interaction

If [GuiObject.AutomaticSize](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Autom
  aticSize) is enabled for a child of the
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) in the [FillD
  irection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection), it
  is interpreted as "automatic flex basis" and it defines the size of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) from which it can
  grow or shrink.

If [GuiObject.AutomaticSize](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Autom
  aticSize) is enabled for a child of the
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) in the
  cross‑direction, it is interpreted as "automatic cross size" and it defines the minimum size
  needed to contain all the child's content in the cross‑direction.

ItemLineAlignment

In a flex layout, defines the cross-directional alignment of siblings within a line.

In a [flex layout](https://create.roblox.com/docs/ui/list-flex-layouts#flex-layouts), defines the
  cross-directional alignment of siblings within a line. See
  [Enum.ItemLineAlignment](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment)
  for visual examples.

| Setting | Sibling Behavior |
|---|---|
| [Automatic](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment#Automatic) | Aligns the layout's siblings or the specific [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parent to the layout's [HorizontalAlignment](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#HorizontalAlignment) or [VerticalAlignment](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#VerticalAlignment), depending on its [FillDirection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection). |
| [Start](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment#Start) | Aligns the layout's siblings or the specific [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parent to the line's **top** in a horizontal fill or the line's **left** in a vertical fill. |
| [Center](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment#Center) | Aligns the layout's siblings or the specific [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parent to the line's **center** in either a horizontal or vertical fill. |
| [End](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment#End) | Aligns the layout's siblings or the specific [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parent to the line's **bottom** in a horizontal fill or the line's **right** in a vertical fill. |
| [Stretch](https://create.roblox.com/docs/reference/engine/enums/ItemLineAlignment#Stretch) | Stretches the layout's siblings or the specific [UIFlexItem](https://create.roblox.com/docs/reference/engine/classes/UIFlexItem) parent to fill the entire cross‑direction of the line in either a horizontal or vertical fill. |

![Examples of options for ItemLineAlignment in a horizontal fill
  direction.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/ItemLineAlignment.png)

Padding

Amount of free space between each element.

UIListLayout.Padding:[UDim](https://create.roblox.com/docs/reference/engine/datatypes/UDim)

Determines the amount of free space between each element, set to either a scale (percentage of the
  parent's size in the current direction) or an offset (static spacing value similar to pixel size).

VerticalFlex

Controls how to distribute extra vertical space.

When the list layout's
  [FillDirection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection
  ) is set to [Enum.FillDirection.Vertical](https://create.roblox.com/docs/reference/engine/enums/Fi
  llDirection#Vertical), the
  [VerticalFlex](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#VerticalFlex)
  property specifies how to distribute extra vertical space in the parent container.

| Setting | Sibling Behavior |
|---|---|
| [None](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#None) | No flex behavior; siblings maintain their defined height. |
| [Fill](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#Fill) | Siblings resize vertically to fill the entire parent container, overriding their defined height. The number of siblings in a column remain unchanged; for example, if three siblings fit vertically within the container's height under the [None](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#None) setting, those three siblings will resize to fill the entire height. |
| [SpaceAround](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceAround) | Siblings maintain their defined height. Equal spacing is added on both sides of each sibling. |
| [SpaceBetween](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceBetween) | Siblings maintain their defined height. Equal spacing is added **between** siblings, but no additional space is added **around** siblings. |
| [SpaceEvenly](https://create.roblox.com/docs/reference/engine/enums/UIFlexAlignment#SpaceEvenly) | Siblings maintain their defined height. Equal spacing is added both **between** and **around** siblings. |

![UIListLayout examples showing how each VerticalFlex option affects the size and spacing of sibling
  UI objects.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/VerticalFlex-Options.png)

##### Cross-Direction Behavior

In horizontal list layouts
  ([FillDirection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirectio
  n) set to [Enum.FillDirection.Horizontal](https://create.roblox.com/docs/reference/engine/enums/Fi
  llDirection#Horizontal)), the
  [VerticalFlex](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#VerticalFlex)
  property specifies how to distribute the siblings across the vertical cross direction. In such
  layouts, a setting of [Enum.UIFlexAlignment.Fill](https://create.roblox.com/docs/reference/engine/
  enums/UIFlexAlignment#Fill) makes the siblings fill the entire vertical space while horizontal
  spacing adheres to [HorizontalFlex](https://create.roblox.com/docs/reference/engine/classes/UIList
  Layout#HorizontalFlex).

![Diagram showing how VerticalFlex affects the vertical size of sibling UI objects when the
  UIListLayout fill direction is set to
  horizontal.](https://prod.docsiteassets.roblox.com/assets/engine-
  api/classes/UIListLayout/VerticalFlex-Cross-Direction.png)

##### AutomaticSize Interaction

If [GuiObject.AutomaticSize](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Autom
  aticSize) is enabled for a child of the
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) in the [FillD
  irection](https://create.roblox.com/docs/reference/engine/classes/UIListLayout#FillDirection), it
  is interpreted as "automatic flex basis" and it defines the size of the
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) from which it can
  grow or shrink.

If [GuiObject.AutomaticSize](https://create.roblox.com/docs/reference/engine/classes/GuiObject#Autom
  aticSize) is enabled for a child of the
  [UIListLayout](https://create.roblox.com/docs/reference/engine/classes/UIListLayout) in the
  cross‑direction, it is interpreted as "automatic cross size" and it defines the minimum size
  needed to contain all the child's content in the cross‑direction.

Wraps

Controls whether siblings within the parent container wrap.

Controls whether siblings within the parent container wrap to another line when their default size
  exceeds the width/height of the container's bounds.

![Diagram showing how Wraps affects how siblings are distributed within the parent container's
  bounds.](https://prod.docsiteassets.roblox.com/assets/engine-api/classes/UIListLayout/Wraps.png)


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt
---
![ProximityPrompt](https://assets.create.roblox.com/docs/ce2ac23457e1703885799d21055e1b44c0231eef/as
  sets/engine-reference-icons/ProximityPrompt-Dark.webp)ProximityPrompt

An object that lets you prompt players to interact with an object in the 3D world.

The ProximityPrompt instance lets you prompt players to interact with an object in the 3D world,
  such as opening a door or picking up an item. A
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) object
  works when parented to a
  [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart),
  [Attachment](https://create.roblox.com/docs/reference/engine/classes/Attachment), or
  [Model](https://create.roblox.com/docs/reference/engine/classes/Model) (with
  [PrimaryPart](https://create.roblox.com/docs/reference/engine/classes/Model#PrimaryPart) set) in
  the workspace. When the player's character approaches, a UI appears to prompt them for input.

Prompts consist of three primary elements, each of which can be controlled by the noted properties.
  The default UI can be swapped out for your own custom appearance as outlined in
  [Style](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#Style).

![](https://prod.docsiteassets.roblox.com/assets/ui/proximity-prompt/Prompt-Diagram.png)

| Property | Description | Default |
|---|---|---|
| [ObjectText](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#ObjectText) | An optional name for the object being interacted with. | |
| [ActionText](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#ActionText) | An optional action name shown to the player. | Interact |
| [KeyboardKeyCode](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#KeyboardKeyCode) | The keyboard key which will trigger the prompt. | E |
| [GamepadKeyCode](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#GamepadKeyCode) | The gamepad button which will trigger the prompt. | ButtonX |

You can connect to proximity prompt events either on the
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) object
  itself or globally through [ProximityPromptService](https://create.roblox.com/docs/reference/engin
  e/classes/ProximityPromptService). The [ProximityPromptService](https://create.roblox.com/docs/ref
  erence/engine/classes/ProximityPromptService) allows you to manage all proximity prompt behavior
  from one location, preventing any need for duplicate code in your experience.

For more information regarding proximity prompts, see the [Proximity
  Prompts](https://create.roblox.com/docs/ui/proximity-prompts) guide.

Code Samples

Using a Proximity Prompt with a Seat

In the example below, a user must interact with a chair to sit in it. Paste this into a Script that
  is a child of a ProximityPrompt, which is itself a sibling of a Seat object named *Seat*.

```luau
local proximityPrompt = script.Parent
local seat = proximityPrompt.Parent.Seat

seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	if seat.Occupant then
		proximityPrompt.Enabled = false
	else
		proximityPrompt.Enabled = true
	end
end)

proximityPrompt.Triggered:Connect(function(player)
	seat:Sit(player.Character.Humanoid)
end)
```

Generating a Custom Proximity Prompt

The example below generates a custom ProximityPrompt UI similar to the default style, which you may
  use as a starting point. It should be used in a LocalScript.

```luau
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer
while LocalPlayer == nil do
	Players.ChildAdded:wait()
	LocalPlayer = Players.LocalPlayer
end

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local KeyboardButtonImage = {
	[Enum.KeyCode.Backspace] = "rbxasset://textures/ui/Controls/backspace.png",
	[Enum.KeyCode.Return] = "rbxasset://textures/ui/Controls/return.png",
	[Enum.KeyCode.LeftShift] = "rbxasset://textures/ui/Controls/shift.png",
	[Enum.KeyCode.RightShift] = "rbxasset://textures/ui/Controls/shift.png",
	[Enum.KeyCode.Tab] = "rbxasset://textures/ui/Controls/tab.png",
}

local KeyboardButtonIconMapping = {
	["'"] = "rbxasset://textures/ui/Controls/apostrophe.png",
	[","] = "rbxasset://textures/ui/Controls/comma.png",
	["`"] = "rbxasset://textures/ui/Controls/graveaccent.png",
	["."] = "rbxasset://textures/ui/Controls/period.png",
	[" "] = "rbxasset://textures/ui/Controls/spacebar.png",
}

local KeyCodeToTextMapping = {
	[Enum.KeyCode.LeftControl] = "Ctrl",
	[Enum.KeyCode.RightControl] = "Ctrl",
	[Enum.KeyCode.LeftAlt] = "Alt",
	[Enum.KeyCode.RightAlt] = "Alt",
	[Enum.KeyCode.F1] = "F1",
	[Enum.KeyCode.F2] = "F2",
	[Enum.KeyCode.F3] = "F3",
	[Enum.KeyCode.F4] = "F4",
	[Enum.KeyCode.F5] = "F5",
	[Enum.KeyCode.F6] = "F6",
	[Enum.KeyCode.F7] = "F7",
	[Enum.KeyCode.F8] = "F8",
	[Enum.KeyCode.F9] = "F9",
	[Enum.KeyCode.F10] = "F10",
	[Enum.KeyCode.F11] = "F11",
	[Enum.KeyCode.F12] = "F12",
}

KeyCodeToTextMapping[Enum.KeyCode.PageUp] = "PgUp"
KeyCodeToTextMapping[Enum.KeyCode.PageDown] = "PgDn"
KeyCodeToTextMapping[Enum.KeyCode.Home] = "Home"
KeyCodeToTextMapping[Enum.KeyCode.End] = "End"
KeyCodeToTextMapping[Enum.KeyCode.Insert] = "Ins"
KeyCodeToTextMapping[Enum.KeyCode.Delete] = "Del"

local KeyCodeToFontSize = {
	[Enum.KeyCode.LeftControl] = 12,
	[Enum.KeyCode.RightControl] = 12,
	[Enum.KeyCode.LeftAlt] = 12,
	[Enum.KeyCode.RightAlt] = 12,
	[Enum.KeyCode.F10] = 12,
	[Enum.KeyCode.F11] = 12,
	[Enum.KeyCode.F12] = 12,
	[Enum.KeyCode.PageUp] = 8,
	[Enum.KeyCode.PageDown] = 8,
	[Enum.KeyCode.Home] = 8,
	[Enum.KeyCode.End] = 10,
	[Enum.KeyCode.Insert] = 10,
	[Enum.KeyCode.Delete] = 10,
}

-- Colors
local BackgroundColor = Color3.new(0.07, 0.07, 0.07)
local ContentColor = Color3.new(1, 1, 1)
local SecondaryContentColor = Color3.new(0.7, 0.7, 0.7)

-- TweenInfo presets
local tweenInfoQuick = TweenInfo.new(0.06, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
local tweenInfoOutHalfSecond = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tweenInfoFast = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function getScreenGui()
	local screenGui = PlayerGui:FindFirstChild("ProximityPrompts")
	if screenGui == nil then
		screenGui = Instance.new("ScreenGui")
		screenGui.Name = "ProximityPrompts"
		screenGui.ResetOnSpawn = false
		screenGui.Parent = PlayerGui
		screenGui.IgnoreGuiInset = true
	end
	return screenGui
end

local progressGradientFuzz = 0.01
local function createProgressBarGradient(parent, leftSide, tweensForFadeOut, tweensForFadeIn)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(0.5, 1)
	frame.Position = UDim2.fromScale(leftSide and 0 or 0.5, 0)
	frame.BackgroundTransparency = 1
	frame.ClipsDescendants = true
	frame.Visible = false
	frame.Parent = parent

	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(2, 1)
	image.Position = UDim2.fromScale(leftSide and 0 or -1, 0)
	image.Image = "rbxasset://textures/ui/Controls/RadialFill.png"
	image.Parent = frame

	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new {
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.5 + progressGradientFuzz, 1),
		NumberSequenceKeypoint.new(1, 1)
	}
	gradient.Rotation = leftSide and 180 or 0
	gradient.Parent = image

	table.insert(tweensForFadeOut, TweenService:Create(image, tweenInfoQuick, { ImageTransparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(image, tweenInfoQuick, { ImageTransparency = 0 }))

	return gradient, frame
end

local function createCircularProgressBar(tweensForFadeOut, tweensForFadeIn)
	local bar = Instance.new("Frame")
	bar.Name = "CircularProgressBar"
	bar.Size = UDim2.fromOffset(58, 58)
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.fromScale(0.5, 0.5)
	bar.BackgroundTransparency = 1

	local leftGradient, leftFrame = createProgressBarGradient(bar, true, tweensForFadeOut, tweensForFadeIn)
	local rightGradient, rightFrame = createProgressBarGradient(bar, false, tweensForFadeOut, tweensForFadeIn)

	local progress = Instance.new("NumberValue")
	progress.Name = "Progress"
	progress.Parent = bar
	progress.Changed:Connect(function(value)
		local angle = math.clamp(value * 360, 0, 360)
		leftFrame.Visible = progress.Value > 0.5
		leftGradient.Rotation = math.clamp(angle, 180, 360)
		rightFrame.Visible = progress.Value > progressGradientFuzz
		rightGradient.Rotation = math.clamp(angle, 0, 180)
	end)

	return bar
end

local function createPrompt(prompt, inputType, gui)
	local tweensForButtonHoldBegin = {}
	local tweensForButtonHoldEnd = {}
	local tweensForFadeOut = {}
	local tweensForFadeIn = {}
	local tweenInfoInFullDuration = TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)

	local promptUI = Instance.new("BillboardGui")
	promptUI.Name = "Prompt"
	promptUI.AlwaysOnTop = true

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(0.5, 1)
	frame.BackgroundTransparency = 1
	frame.BackgroundColor3 = BackgroundColor
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0)
	frame.Size = UDim2.fromScale(0, 1)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.Parent = promptUI

	-- Add right padding
	local padding = Instance.new("UIPadding")
	padding.Parent = frame

	local roundedCorner = Instance.new("UICorner")
	roundedCorner.Parent = frame

	local inputFrame = Instance.new("Frame")
	inputFrame.Name = "InputFrame"
	inputFrame.Size = UDim2.fromScale(1, 1)
	inputFrame.BackgroundTransparency = 1
	inputFrame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	inputFrame.Parent = frame

	local resizeableInputFrame = Instance.new("Frame")
	resizeableInputFrame.Size = UDim2.fromScale(1, 1)
	resizeableInputFrame.Position = UDim2.fromScale(0.5, 0.5)
	resizeableInputFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	resizeableInputFrame.BackgroundTransparency = 1
	resizeableInputFrame.Parent = inputFrame

	local inputFrameScaler = Instance.new("UIScale")
	inputFrameScaler.Parent = resizeableInputFrame

	local inputFrameScaleFactor = inputType == Enum.ProximityPromptInputType.Touch and 1.6 or 1.33
	table.insert(tweensForButtonHoldBegin, TweenService:Create(inputFrameScaler, tweenInfoFast, { Scale = inputFrameScaleFactor }))
	table.insert(tweensForButtonHoldEnd, TweenService:Create(inputFrameScaler, tweenInfoFast, { Scale = 1 }))

	local actionText = Instance.new("TextLabel")
	actionText.Name = "ActionText"
	actionText.Font = Enum.Font.GothamMedium
	actionText.TextSize = 19
	actionText.BackgroundTransparency = 1
	actionText.TextTransparency = 1
	actionText.TextColor3 = ContentColor
	actionText.TextXAlignment = Enum.TextXAlignment.Left
	table.insert(tweensForButtonHoldBegin, TweenService:Create(actionText, tweenInfoFast, { TextTransparency = 1 }))
	table.insert(tweensForButtonHoldEnd, TweenService:Create(actionText, tweenInfoFast, { TextTransparency = 0 }))
	table.insert(tweensForFadeOut, TweenService:Create(actionText, tweenInfoFast, { TextTransparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(actionText, tweenInfoFast, { TextTransparency = 0 }))

	local objectText = Instance.new("TextLabel")
	objectText.Name = "ObjectText"
	objectText.Font = Enum.Font.GothamMedium
	objectText.TextSize = 14
	objectText.BackgroundTransparency = 1
	objectText.TextTransparency = 1
	objectText.TextColor3 = SecondaryContentColor
	objectText.TextXAlignment = Enum.TextXAlignment.Left

	-- Add list layout, as well a tween out to mimic old shrinking
	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.Padding = UDim.new(-0.25, 0)
	listLayout.Parent = frame
	table.insert(tweensForButtonHoldBegin, TweenService:Create(listLayout, tweenInfoFast, { Padding = UDim.new(-0.25, 0) }))
	table.insert(tweensForButtonHoldEnd, TweenService:Create(listLayout, tweenInfoFast, { Padding = UDim.new(0, 0) }))
	table.insert(tweensForFadeOut, TweenService:Create(listLayout, tweenInfoFast, { Padding = UDim.new(-0.25, 0) }))
	table.insert(tweensForFadeIn, TweenService:Create(listLayout, tweenInfoFast, { Padding = UDim.new(0, 0) }))

	-- Add container for text labels
	local textFrame = Instance.new("Frame")
	textFrame.Name = "TextFrame"
	textFrame.Size = UDim2.fromScale(0, 1)
	textFrame.AutomaticSize = Enum.AutomaticSize.X
	textFrame.BackgroundTransparency = 1
	textFrame.Parent = frame

	-- ActionText and ObjectText automatic sizing, parent to textFrame
	actionText.Size = UDim2.fromScale(0, 1)
	actionText.AutomaticSize = Enum.AutomaticSize.X
	actionText.Parent = textFrame

	objectText.Size = UDim2.fromScale(0, 1)
	objectText.AutomaticSize = Enum.AutomaticSize.X
	objectText.Parent = textFrame

	table.insert(tweensForButtonHoldBegin, TweenService:Create(objectText, tweenInfoFast, { TextTransparency = 1 }))
	table.insert(tweensForButtonHoldEnd, TweenService:Create(objectText, tweenInfoFast, { TextTransparency = 0 }))
	table.insert(tweensForFadeOut, TweenService:Create(objectText, tweenInfoFast, { TextTransparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(objectText, tweenInfoFast, { TextTransparency = 0 }))

	table.insert(tweensForButtonHoldBegin, TweenService:Create(frame, tweenInfoFast, { BackgroundTransparency = 1 }))
	table.insert(tweensForButtonHoldEnd, TweenService:Create(frame, tweenInfoFast, { BackgroundTransparency = 0.2 }))
	table.insert(tweensForFadeOut, TweenService:Create(frame, tweenInfoFast, { BackgroundTransparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(frame, tweenInfoFast, { BackgroundTransparency = 0.2 }))

	local roundFrame = Instance.new("Frame")
	roundFrame.Name = "RoundFrame"
	roundFrame.Size = UDim2.fromOffset(48, 48)

	roundFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	roundFrame.Position = UDim2.fromScale(0.5, 0.5)
	roundFrame.BackgroundTransparency = 1
	roundFrame.Parent = resizeableInputFrame

	local roundedFrameCorner = Instance.new("UICorner")
	roundedFrameCorner.CornerRadius = UDim.new(0.5, 0)
	roundedFrameCorner.Parent = roundFrame

	table.insert(tweensForFadeOut, TweenService:Create(roundFrame, tweenInfoQuick, { BackgroundTransparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(roundFrame, tweenInfoQuick, { BackgroundTransparency = 0.5 }))

	if inputType == Enum.ProximityPromptInputType.Gamepad then

		local mappedIconImage = UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)

		if mappedIconImage then
			local icon = Instance.new("ImageLabel")
			icon.Name = "ButtonImage"
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Size = UDim2.fromOffset(24, 24)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.BackgroundTransparency = 1
			icon.ImageTransparency = 1
			icon.Image = mappedIconImage
			icon.Parent = resizeableInputFrame
			table.insert(tweensForFadeOut, TweenService:Create(icon, tweenInfoQuick, { ImageTransparency = 1 }))
			table.insert(tweensForFadeIn, TweenService:Create(icon, tweenInfoQuick, { ImageTransparency = 0 }))
		end
	elseif inputType == Enum.ProximityPromptInputType.Touch then
		local buttonImage = Instance.new("ImageLabel")
		buttonImage.Name = "ButtonImage"
		buttonImage.BackgroundTransparency = 1
		buttonImage.ImageTransparency = 1
		buttonImage.Size = UDim2.fromOffset(25, 31)
		buttonImage.AnchorPoint = Vector2.new(0.5, 0.5)
		buttonImage.Position = UDim2.fromScale(0.5, 0.5)
		buttonImage.Image = "rbxasset://textures/ui/Controls/TouchTapIcon.png"
		buttonImage.Parent = resizeableInputFrame

		table.insert(tweensForFadeOut, TweenService:Create(buttonImage, tweenInfoQuick, { ImageTransparency = 1 }))
		table.insert(tweensForFadeIn, TweenService:Create(buttonImage, tweenInfoQuick, { ImageTransparency = 0 }))
	else
		local buttonImage = Instance.new("ImageLabel")
		buttonImage.Name = "ButtonImage"
		buttonImage.BackgroundTransparency = 1
		buttonImage.ImageTransparency = 1
		buttonImage.Size = UDim2.fromOffset(28, 30)
		buttonImage.AnchorPoint = Vector2.new(0.5, 0.5)
		buttonImage.Position = UDim2.fromScale(0.5, 0.5)
		buttonImage.Image = "rbxasset://textures/ui/Controls/key_single.png"
		buttonImage.Parent = resizeableInputFrame
		table.insert(tweensForFadeOut, TweenService:Create(buttonImage, tweenInfoQuick, { ImageTransparency = 1 }))
		table.insert(tweensForFadeIn, TweenService:Create(buttonImage, tweenInfoQuick, { ImageTransparency = 0 }))

		local buttonTextString = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)

		local buttonTextImage = KeyboardButtonImage[prompt.KeyboardKeyCode]
		if buttonTextImage == nil then
			buttonTextImage = KeyboardButtonIconMapping[buttonTextString]
		end

		if buttonTextImage == nil then
			local keyCodeMappedText = KeyCodeToTextMapping[prompt.KeyboardKeyCode]
			if keyCodeMappedText then
				buttonTextString = keyCodeMappedText
			end
		end

		if buttonTextImage then
			local icon = Instance.new("ImageLabel")
			icon.Name = "ButtonImage"
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Size = UDim2.fromOffset(36, 36)
			icon.Position = UDim2.fromScale(0.5, 0.5)
			icon.BackgroundTransparency = 1
			icon.ImageTransparency = 1
			icon.Image = buttonTextImage
			icon.Parent = resizeableInputFrame
			table.insert(tweensForFadeOut, TweenService:Create(icon, tweenInfoQuick, { ImageTransparency = 1 }))
			table.insert(tweensForFadeIn, TweenService:Create(icon, tweenInfoQuick, { ImageTransparency = 0 }))
		elseif buttonTextString ~= nil and buttonTextString ~= '' then
			local buttonText = Instance.new("TextLabel")
			buttonText.Name = "ButtonText"
			buttonText.AutoLocalize = false
			buttonText.Position = UDim2.fromOffset(0, -1)
			buttonText.Size = UDim2.fromScale(1, 1)
			buttonText.Font = Enum.Font.GothamMedium

			local buttonTextSize = KeyCodeToFontSize[prompt.KeyboardKeyCode]
			if buttonTextSize == nil then
				buttonTextSize = 14
			end
			buttonText.TextSize = buttonTextSize

			buttonText.BackgroundTransparency = 1
			buttonText.TextTransparency = 1
			buttonText.TextColor3 = ContentColor
			buttonText.TextXAlignment = Enum.TextXAlignment.Center
			buttonText.Text = buttonTextString
			buttonText.Parent = resizeableInputFrame
			table.insert(tweensForFadeOut, TweenService:Create(buttonText, tweenInfoQuick, { TextTransparency = 1 }))
			table.insert(tweensForFadeIn, TweenService:Create(buttonText, tweenInfoQuick, { TextTransparency = 0 }))
		else
			error("ProximityPrompt '" .. prompt.Name .. "' has an unsupported keycode for rendering UI: " .. tostring(prompt.KeyboardKeyCode))
		end
	end

	if inputType == Enum.ProximityPromptInputType.Touch or prompt.ClickablePrompt then
		local button = Instance.new("TextButton")
		button.BackgroundTransparency = 1
		button.TextTransparency = 1
		button.Size = UDim2.fromScale(1, 1)
		button.Parent = promptUI
		button.Selectable = false

		local buttonDown = false

		button.InputBegan:Connect(function(input)
			if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and
				input.UserInputState ~= Enum.UserInputState.Change then
				prompt:InputHoldBegin()
				buttonDown = true
			end
		end)
		button.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				if buttonDown then
					buttonDown = false
					prompt:InputHoldEnd()
				end
			end
		end)

		promptUI.Active = true
	end

	if prompt.HoldDuration > 0 then
		local circleBar = createCircularProgressBar(tweensForFadeOut, tweensForFadeIn)
		circleBar.Parent = resizeableInputFrame
		table.insert(tweensForButtonHoldBegin, TweenService:Create(circleBar.Progress, tweenInfoInFullDuration, { Value = 1 }))
		table.insert(tweensForButtonHoldEnd, TweenService:Create(circleBar.Progress, tweenInfoOutHalfSecond, { Value = 0 }))
	end

	local holdBeganConnection
	local holdEndedConnection
	local triggeredConnection
	local triggerEndedConnection

	if prompt.HoldDuration > 0 then
		holdBeganConnection = prompt.PromptButtonHoldBegan:Connect(function()
			for _, tween in ipairs(tweensForButtonHoldBegin) do
				tween:Play()
			end
		end)

		holdEndedConnection = prompt.PromptButtonHoldEnded:Connect(function()
			for _, tween in ipairs(tweensForButtonHoldEnd) do
				tween:Play()
			end
		end)
	end

	triggeredConnection = prompt.Triggered:Connect(function()
		for _, tween in ipairs(tweensForFadeOut) do
			tween:Play()
		end
	end)

	triggerEndedConnection = prompt.TriggerEnded:Connect(function()
		for _, tween in ipairs(tweensForFadeIn) do
			tween:Play()
		end
	end)

	local function updateUIFromPrompt()
		local promptHeight = 72
		local promptWidth = 72
		local textPaddingRight = 24

		local actionTextYOffset = 0
		if prompt.ObjectText ~= nil and prompt.ObjectText ~= '' then
			actionTextYOffset = 9
		end

		actionText.Text = prompt.ActionText
		objectText.Text = prompt.ObjectText
		actionText.AutoLocalize = prompt.AutoLocalize
		actionText.RootLocalizationTable = prompt.RootLocalizationTable
		objectText.AutoLocalize = prompt.AutoLocalize
		objectText.RootLocalizationTable = prompt.RootLocalizationTable

		textPaddingRight = textPaddingRight - actionTextYOffset

		if
			(prompt.ActionText ~= nil and prompt.ActionText ~= '')
			or (prompt.ObjectText ~= nil and prompt.ObjectText ~= '')
		then
			padding.PaddingRight = UDim.new(0, textPaddingRight)
		else
			padding.PaddingRight = UDim.new(0, 0)
		end

		actionText.Position = UDim2.fromOffset(0, actionTextYOffset)
		objectText.Position = UDim2.fromOffset(0, -10)

		promptUI.Size = UDim2.fromOffset(promptWidth, promptHeight)
		promptUI.SizeOffset = Vector2.new(prompt.UIOffset.X / promptUI.Size.Width.Offset, prompt.UIOffset.Y / promptUI.Size.Height.Offset)

		-- BillboardGuis can't be automatically sized, so we need to calculate
		-- the size based on the automatically sized prompt frame.
		task.defer(function ()
			-- Automatic sizing takes approximately 2 render cycles to be calculated
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()

			promptWidth = frame.AbsoluteSize.X
			promptUI.Size = UDim2.fromOffset(promptWidth, promptHeight)
			promptUI.SizeOffset = Vector2.new(prompt.UIOffset.X / promptUI.Size.Width.Offset, prompt.UIOffset.Y / promptUI.Size.Height.Offset)
		end)
	end

	local changedConnection = prompt.Changed:Connect(updateUIFromPrompt)
	updateUIFromPrompt()

	promptUI.Adornee = prompt.Parent
	promptUI.Parent = gui

	local function updateUIAncestry()
		promptUI.Adornee = prompt.Parent
	end
	local ancestryConnection = prompt.AncestryChanged:Connect(updateUIAncestry)

	for _, tween in ipairs(tweensForFadeIn) do
		tween:Play()
	end

	local function cleanup()
		if holdBeganConnection then
			holdBeganConnection:Disconnect()
		end

		if holdEndedConnection then
			holdEndedConnection:Disconnect()
		end

		triggeredConnection:Disconnect()
		triggerEndedConnection:Disconnect()
		changedConnection:Disconnect()
		ancestryConnection:Disconnect()

		for _, tween in ipairs(tweensForFadeOut) do
			tween:Play()
		end

		task.wait(0.2)

		promptUI.Parent = nil
	end

	return cleanup
end

local function createIndicator(prompt, gui)
	local tweensForFadeOut = {}
	local tweensForFadeIn = {}

	local indicatorUI = Instance.new("BillboardGui")
	indicatorUI.Name = "Indicator"
	indicatorUI.Size = UDim2.fromOffset(15, 15)
	indicatorUI.AlwaysOnTop = true

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.BackgroundColor3 = BackgroundColor
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0)
	frame.Parent = indicatorUI

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame

    local stroke = Instance.new("UIStroke")
	stroke.Color = ContentColor
	stroke.Thickness = 1.5
	stroke.Transparency = 1
	stroke.Parent = frame

	table.insert(tweensForFadeOut, TweenService:Create(frame, tweenInfoQuick, { BackgroundTransparency = 1 }))
	table.insert(tweensForFadeOut, TweenService:Create(stroke, tweenInfoQuick, { Transparency = 1 }))
	table.insert(tweensForFadeIn, TweenService:Create(frame, tweenInfoQuick, { BackgroundTransparency = 0.2 }))
	table.insert(tweensForFadeIn, TweenService:Create(stroke, tweenInfoQuick, { Transparency = 0.2 }))

	indicatorUI.Adornee = prompt.Parent
	indicatorUI.Parent = gui

	local function updateUIAncestry()
		indicatorUI.Adornee = prompt.Parent
	end
	local ancestryConnection = prompt.AncestryChanged:Connect(updateUIAncestry)

	for _, tween in ipairs(tweensForFadeIn) do
		tween:Play()
	end

	local function cleanup()
		ancestryConnection:Disconnect()

		for _, tween in ipairs(tweensForFadeOut) do
			tween:Play()
		end

		task.wait(0.2)

		indicatorUI.Parent = nil
	end

	return cleanup
end

local function onLoad()
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end

		local gui = getScreenGui()

		local cleanupFunction = createPrompt(prompt, inputType, gui)

		-- Wait for either the prompt being hidden or destroyed
		local yield = Instance.new("BindableEvent")
		local con = prompt.PromptHidden:Connect(function()
			yield:Fire()
		end)
		local con2 = prompt.Destroying:Connect(function()
			yield:Fire()
		end)
		yield.Event:Wait()
		con:Disconnect()
		con2:Disconnect()

		cleanupFunction()
    end)

	ProximityPromptService.IndicatorShown:Connect(function(prompt)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end

		local gui = getScreenGui()

		local cleanupFunction = createIndicator(prompt, gui)

		-- Wait for either the indicator being hidden or the prompt is destroyed
		local yield = Instance.new("BindableEvent")
		local con = prompt.IndicatorHidden:Connect(function()
			yield:Fire()
		end)
		local con2 = prompt.Destroying:Connect(function()
			yield:Fire()
		end)
		yield.Event:Wait()
		con:Disconnect()
		con2:Disconnect()

		cleanupFunction()
	end)
end

onLoad()
```

Healing Proximity Prompt

The example below illustrates a prompt that requires the user to hold the button down in order to
  heal their character. This should be used in a Script that is a child of a ProximityPrompt.

```luau
local RunService = game:GetService("RunService")

local prompt = script.Parent

local playersHealing = {}

RunService.Stepped:Connect(function(_currentTime, deltaTime)
	for player, _value in pairs(playersHealing) do
		local humanoid = player.Character:FindFirstChildWhichIsA("Humanoid")
		if humanoid then
			humanoid.Health = humanoid.Health + 30 * deltaTime
		end
	end
end)

prompt.Triggered:Connect(function(player)
	playersHealing[player] = true
end)

prompt.TriggerEnded:Connect(function(player)
	playersHealing[player] = nil
end)
```

API Reference

Properties

ActionText

The action text shown to the user.

ProximityPrompt.ActionText:[string](https://create.roblox.com/docs/luau/strings)

This property determines the action text shown to the user.

ClickablePrompt

Whether the prompt can be activated by clicking/tapping on the prompt UI.

ProximityPrompt.ClickablePrompt:[boolean](https://create.roblox.com/docs/luau/booleans)

This property determines whether the prompt can be activated by clicking/tapping on the prompt's UI.
  When set to false, the prompt cannot be activated by click/tap except on mobile.

Enabled

Whether or not this prompt should be shown.

Exclusivity

Used to customize which prompts can be shown at the same time.

This property is used to customize which prompts can be shown at the same time.

GamepadKeyCode

The gamepad button the player should press to trigger the prompt.

This property determines the gamepad button the player should press to trigger the
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt).
  Default is ButtonX.

HoldDuration

The duration, in seconds, that the player must hold the button/key down to trigger the prompt.

ProximityPrompt.HoldDuration:[number](https://create.roblox.com/docs/luau/numbers)

This property indicates the duration, in seconds, that the player must hold the button/key down to
  trigger the prompt.

KeyboardKeyCode

The key the player should press to trigger the prompt.

This property determines the key the player should press to trigger the
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt).
  Default is E.

MaxActivationDistance

MaxIndicatorDistance

The maximum distance at which a lightweight indicator for the prompt is shown, hinting at a nearby
  interaction before the player is close enough to trigger it.

ProximityPrompt.MaxIndicatorDistance:[number](https://create.roblox.com/docs/luau/numbers)

The maximum distance a player's
  [character](https://create.roblox.com/docs/reference/engine/classes/Player#Character) can be from
  the [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) for
  a lightweight indicator to appear. An indicator is shown while the player is farther than [Proximi
  tyPrompt.MaxActivationDistance](https://create.roblox.com/docs/reference/engine/classes/ProximityP
  rompt#MaxActivationDistance) but no farther than MaxIndicatorDistance, hinting that an interaction
  is nearby before the prompt itself becomes active.

The default is 0, which disables the indicator; an indicator only appears when this property is set
  to a value greater than 0. The number of indicators shown at once is capped by [ProximityPromptSer
  vice.MaxIndicatorsVisible](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt
  Service#MaxIndicatorsVisible).

ObjectText

An optional property that determines the object name text shown to the user.

ProximityPrompt.ObjectText:[string](https://create.roblox.com/docs/luau/strings)

This optional property determines the optional object name text shown to the user.

RequiresLineOfSight

Whether the prompt is hidden if the path between the player's
  [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera) and object parented to
  the [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) is
  obstructed.

ProximityPrompt.RequiresLineOfSight:[boolean](https://create.roblox.com/docs/luau/booleans)

This property indicates whether the prompt is hidden if the path between the player's
  [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera) and object parented to
  the [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) is
  obstructed. If true, this prompt will only be shown if there is a clear path from the camera to
  the object.

The parent [Part](https://create.roblox.com/docs/reference/engine/classes/Part) or
  [Model](https://create.roblox.com/docs/reference/engine/classes/Model) of the prompt will be
  excluded from this check.

UIOffset

The pixel offset applied to the prompt's UI.

This property indicates the pixel offset applied to the prompt's UI.

Methods

InputHoldBegin

Fires a signal indicating that the user began pressing the prompt GUI button.

ProximityPrompt:InputHoldBegin():()

Returns
()

This function triggers a signal indicating that the user began pressing the
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) prompt
  button. It should be used by developers who wish to customize the prompt and trigger it from a
  prompt GUI button press.

InputHoldEnd

Fires a signal indicating that the user ended pressing the prompt GUI button.

ProximityPrompt:InputHoldEnd():()

Returns
()

Events

Parameters

| playerWhoTriggered:[Player](https://create.roblox.com/docs/reference/engine/classes/Player) The [Player](https://create.roblox.com/docs/reference/engine/classes/Player) who begins holding down the prompt button. |
|---|

This event triggers when a player begins holding down the [key](https://create.roblox.com/docs/refer
  ence/engine/classes/ProximityPrompt#KeyboardKeyCode)/button on a prompt with a non-zero [Proximity
  Prompt.HoldDuration](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#HoldD
  uration). One possible usage includes to animate a hold progress bar.

Parameters

| playerWhoTriggered:[Player](https://create.roblox.com/docs/reference/engine/classes/Player) The player who ended the input hold. |
|---|

This event triggers when the player ends holding down the button on a prompt with a non-zero [Proxim
  ityPrompt.HoldDuration](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#Ho
  ldDuration). One possible usage includes to animate a hold progress bar.

Triggers when the [prompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt)
  becomes hidden.

This event triggers when the
  [prompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt) becomes hidden.
  This event is triggered client-side for LocalScripts.

TriggerEnded

Triggers when [key](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#Keyboard
  KeyCode)/button is released, for longer events where the user is required to hold down the button.

Parameters

| playerWhoTriggered:[Player](https://create.roblox.com/docs/reference/engine/classes/Player) The [Player](https://create.roblox.com/docs/reference/engine/classes/Player) who released the key/button, ending the trigger event. |
|---|

This event is triggered when the [key](https://create.roblox.com/docs/reference/engine/classes/Proxi
  mityPrompt#KeyboardKeyCode)/button is released, for longer events where the user is required to
  hold down the button (e.g. heal another player over time.)


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/UserInputService
---
UserInputService

UserInputService is primarily used to detect the input types available on a user's device, as well
  as detect input events.

## Summary

Events

Inherited Members

UserInputService is primarily used to detect the input types available on a user's device, as well
  as detect input events. It allows you to perform different actions depending on the device and, in
  turn, provide the best experience for the end user.

As this service is intended for client-side usage only, its properties, methods, and events can only
  be used in a [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript), a
  [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) required by a
  [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript), or a
  [Script](https://create.roblox.com/docs/reference/engine/classes/Script) with
  [RunContext](https://create.roblox.com/docs/reference/engine/classes/BaseScript#RunContext) set to
  [Enum.RunContext.Client](https://create.roblox.com/docs/reference/engine/enums/RunContext#Client).

API Reference

Properties

AccelerometerEnabled

Describes whether the user's device has an accelerometer.

UserInputService.AccelerometerEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has an accelerometer, a component found in most
  mobile devices that measures acceleration (change in speed).

If the device has an enabled accelerometer, you can get its current acceleration by using the [GetDe
  viceAcceleration()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#GetDe
  viceAcceleration) method or track when the device's acceleration changes through the [DeviceAccele
  rationChanged](https://create.roblox.com/docs/reference/engine/classes/UserInputService#DeviceAcce
  lerationChanged) event.

Code Samples

Move a Ball using the Accelerometer

This code adds a force on a part so that it falls in the direction of actual gravity relative to the
  user's device. In order for this example to work as expected, it must be placed in a
  [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) and the user's
  device must have an accelerometer.

```luau
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local ball = script.Parent:WaitForChild("Ball")
local mass = ball:GetMass()
local gravityForce = ball:WaitForChild("GravityForce")

local function moveBall(gravity)
	gravityForce.Force = gravity.Position * Workspace.Gravity * mass
end

if UserInputService.AccelerometerEnabled then
	UserInputService.DeviceGravityChanged:Connect(moveBall)
end
```

GamepadEnabled

Describes whether the user's device has an available gamepad.

UserInputService.GamepadEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has an available gamepad. If true, you can use
  gamepad‑related methods such as [GetConnectedGamepads()](https://create.roblox.com/docs/reference/
  engine/classes/UserInputService#GetConnectedGamepads).

For seamless cross-platform compatibility on mixed-input devices, see [PreferredInput](https://creat
  e.roblox.com/docs/reference/engine/classes/UserInputService#PreferredInput) which more accurately
  reflects which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the
  primary input.

GyroscopeEnabled

Describes whether the user's device has a gyroscope.

UserInputService.GyroscopeEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has a gyroscope, a component found in most mobile
  devices that detects orientation and rotational speed.

If the device has a gyroscope, you can incorporate it into your experience using the [GetDeviceRotat
  ion()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#GetDeviceRotation)
  method or track when the device's rotation changes through the [DeviceRotationChanged](https://cre
  ate.roblox.com/docs/reference/engine/classes/UserInputService#DeviceRotationChanged) event.

KeyboardEnabled

Describes whether the user's device has a keyboard available.

UserInputService.KeyboardEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has a keyboard available. If true, you can use
  key‑related methods such as
  [IsKeyDown()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#IsKeyDown)
  or [GetKeysPressed()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#Get
  KeysPressed).

For seamless cross-platform compatibility on mixed-input devices, see [PreferredInput](https://creat
  e.roblox.com/docs/reference/engine/classes/UserInputService#PreferredInput) which more accurately
  reflects which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the
  primary input.

MouseBehavior

Determines whether the user's mouse can be moved freely or is locked.

This property sets how the user's mouse behaves based on the
  [Enum.MouseBehavior](https://create.roblox.com/docs/reference/engine/enums/MouseBehavior) enum. It
  can be set to three values:

- [Enum.MouseBehavior.Default](https://create.roblox.com/docs/reference/engine/enums/MouseBehavior#D
  efault) — The mouse moves freely around the user's screen.
- [Enum.MouseBehavior.LockCenter](https://create.roblox.com/docs/reference/engine/enums/MouseBehavio
  r#LockCenter) — The mouse is locked and cannot move from the center of the user's screen.
- [Enum.MouseBehavior.LockCurrentPosition](https://create.roblox.com/docs/reference/engine/enums/Mou
  seBehavior#LockCurrentPosition) — The mouse is locked and cannot move from its current position on
  the user's screen at the time of locking.

The value of this property does not affect the sensitivity of events tracking mouse movement. For
  example, [GetMouseDelta](https://create.roblox.com/docs/reference/engine/classes/UserInputService#
  GetMouseDelta) returns the same
  [Vector2](https://create.roblox.com/docs/reference/engine/datatypes/Vector2) screen position in
  pixels regardless of whether the mouse is locked or able to move freely around the user's screen.
  As a result, default scripts like those controlling the camera are not impacted by this property.

This property is overridden if a
  [GuiButton](https://create.roblox.com/docs/reference/engine/classes/GuiButton) with
  [Modal](https://create.roblox.com/docs/reference/engine/classes/GuiButton#Modal) enabled is
  [Visible](https://create.roblox.com/docs/reference/engine/classes/GuiButton#Visible) unless the
  player's right mouse button is down.

Note that if the mouse is locked, [InputChanged](https://create.roblox.com/docs/reference/engine/cla
  sses/UserInputService#InputChanged) will still fire when the player moves the mouse and will pass
  in the delta that the mouse attempted to move by. Additionally, if the player is kicked from the
  experience, the mouse will be forcefully unlocked.

MouseDeltaSensitivity

Scales the delta (change) output of the user's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse).

UserInputService.MouseDeltaSensitivity:[number](https://create.roblox.com/docs/luau/numbers)

This property determines the sensitivity of the user's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse). It can be used to adjust
  the sensitivity of events tracking mouse movement, such as [GetMouseDelta()](https://create.roblox
  .com/docs/reference/engine/classes/UserInputService#GetMouseDelta).

This property does not affect the movement of the mouse icon, nor the camera sensitivity that the
  user has selected for their client.

This property has a maximum value of 10 and a minimum value of 0. When sensitivity is 0, events that
  track the mouse's movement will still fire but all parameters and properties indicating the change
  in mouse position will return 0.

MouseEnabled

Describes whether the user's device has a mouse available.

UserInputService.MouseEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has a mouse available. If true, you can use
  mouse‑related methods such as [GetMouseLocation()](https://create.roblox.com/docs/reference/engine
  /classes/UserInputService#GetMouseLocation).

For seamless cross-platform compatibility on mixed-input devices, see [PreferredInput](https://creat
  e.roblox.com/docs/reference/engine/classes/UserInputService#PreferredInput) which more accurately
  reflects which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the
  primary input.

MouseIcon

The content ID of the image for the user's mouse icon.

UserInputService.MouseIcon:ContentId

This property determines the content ID of the image for the user's mouse icon. If blank, a default
  arrow pointer is used. While the cursor hovers over certain UI objects such as an
  [ImageButton](https://create.roblox.com/docs/reference/engine/classes/ImageButton),
  [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton),
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox), or
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt), this
  image will be overridden and temporarily ignored.

To hide the cursor entirely, do not use a transparent image; instead, set [MouseIconEnabled](https:/
  /create.roblox.com/docs/reference/engine/classes/UserInputService#MouseIconEnabled) to false.

Code Samples

Custom Mouse Icon

This example changes the user mouse icon to look like a dragon image.

```luau
local UserInputService = game:GetService("UserInputService")

-- In order to restore the cursor to what it was set to previously, it will need to be saved to a variable
local savedCursor = nil
local function setTemporaryCursor(cursor: string)
	-- Only update the saved cursor if it's not currently saved
	if not savedCursor then
		savedCursor = UserInputService.MouseIcon
	end
	UserInputService.MouseIcon = cursor
end

local function clearTemporaryCursor()
	-- Only restore the mouse cursor if there's a saved cursor to restore
	if savedCursor then
		UserInputService.MouseIcon = savedCursor
		-- Don't restore the same cursor twice (might overwrite another script)
		savedCursor = nil
	end
end

setTemporaryCursor("http://www.roblox.com/asset?id=163023520")
print(UserInputService.MouseIcon)

clearTemporaryCursor()
```

MouseIconContent

The content ID of the image for the user's mouse icon. Only supports asset URIs.

UserInputService.MouseIconContent:[Content](https://create.roblox.com/docs/reference/engine/datatype
  s/Content)

This property determines the content ID of the image for the user's mouse icon. If blank, a default
  arrow pointer is used. While the cursor hovers over certain UI objects such as an
  [ImageButton](https://create.roblox.com/docs/reference/engine/classes/ImageButton),
  [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton),
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox), or
  [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt), this
  image will be overridden and temporarily ignored. Only asset URIs are supported for this property.

To hide the cursor entirely, do not use a transparent image; instead, set [MouseIconEnabled](https:/
  /create.roblox.com/docs/reference/engine/classes/UserInputService#MouseIconEnabled) to false.

Code Samples

Custom Mouse Icon

This example changes the user mouse icon to look like a dragon image.

```luau
local UserInputService = game:GetService("UserInputService")

-- In order to restore the cursor to what it was set to previously, it will need to be saved to a variable
local savedCursor = nil
local function setTemporaryCursor(cursor: string)
	-- Only update the saved cursor if it's not currently saved
	if not savedCursor then
		savedCursor = UserInputService.MouseIcon
	end
	UserInputService.MouseIcon = cursor
end

local function clearTemporaryCursor()
	-- Only restore the mouse cursor if there's a saved cursor to restore
	if savedCursor then
		UserInputService.MouseIcon = savedCursor
		-- Don't restore the same cursor twice (might overwrite another script)
		savedCursor = nil
	end
end

setTemporaryCursor("http://www.roblox.com/asset?id=163023520")
print(UserInputService.MouseIcon)

clearTemporaryCursor()
```

MouseIconEnabled

Determines whether the mouse icon is visible.

UserInputService.MouseIconEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property determines whether the mouse icon is visible. To detect when this property changes,
  you must listen to when the [MouseEnabled](https://create.roblox.com/docs/reference/engine/classes
  /UserInputService#MouseEnabled) property changes.

OnScreenKeyboardVisible

Describes whether an on-screen keyboard is currently visible on the user's screen.

UserInputService.OnScreenKeyboardVisible:[boolean](https://create.roblox.com/docs/luau/booleans)

PreferredInput

Queries the primary input type a player is using, based on anticipated user behavior.

This read-only property lets you query the primary input type a player is likely using, based on
  anticipated user behavior, to ensure UI elements like on‑screen buttons and menus work elegantly
  across devices. For example, a touch‑enabled device assumes touch is the default input and that
  touch buttons may appear for actions, but if a player connects an additional bluetooth
  keyboard/mouse or gamepad, you can assume they want to switch to that as the primary input type
  and possibly use touch as a backup input for on‑screen UI.

The value of PreferredInput changes based on built‑in device inputs and the player's most recent
  interaction with a connected gamepad or keyboard/mouse. Examples include:

| Real-World Scenario | PreferredInput |
|---|---|
| Player is using a phone with no other connected input devices; no possibility of an input type change. | [Touch](https://create.roblox.com/docs/reference/engine/enums/PreferredInput) |
| Player is using a mobile device with a bluetooth keyboard & mouse connected, but no gamepad is connected. | [KeyboardAndMouse](https://create.roblox.com/docs/reference/engine/enums/PreferredInput) |
| Player is using a tablet with a bluetooth gamepad connected, but no keyboard or mouse is connected. | [Gamepad](https://create.roblox.com/docs/reference/engine/enums/PreferredInput) |
| Player is using an Xbox or PlayStation with a bluetooth keyboard & mouse connected and has most recently interacted with the keyboard or mouse. | [KeyboardAndMouse](https://create.roblox.com/docs/reference/engine/enums/PreferredInput) |
| Player is on a Windows or Mac PC with a gamepad connected and has most recently interacted with the gamepad. | [Gamepad](https://create.roblox.com/docs/reference/engine/enums/PreferredInput) |

Code Samples

Preferred Input Detection

The following [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) is
  a template for initially detecting the preferred input and responding to changes during gameplay.

```luau
local UserInputService = game:GetService("UserInputService")

local function preferredInputChanged()
	local preferredInput = UserInputService.PreferredInput

	if preferredInput == Enum.PreferredInput.Touch then
		-- Player is on touch-enabled device with no other input types available/connected
		print("Touch")
	elseif preferredInput == Enum.PreferredInput.Gamepad then
		-- Player has connected or most recently interacted with a gamepad
		print("Gamepad")
	elseif preferredInput == Enum.PreferredInput.KeyboardAndMouse then
		-- Player has connected or most recently interacted with a keyboard or mouse
		print("KeyboardAndMouse")
	end
end

preferredInputChanged()

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	preferredInputChanged()
end)
```

TouchEnabled

Describes whether the user's device has a touch screen available.

UserInputService.TouchEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

This property describes whether the user's device has a touch screen available. If true, you can use
  touch‑related events such as [TouchStarted](https://create.roblox.com/docs/reference/engine/classe
  s/UserInputService#TouchStarted) and
  [TouchMoved](https://create.roblox.com/docs/reference/engine/classes/UserInputService#TouchMoved).

For seamless cross-platform compatibility on mixed-input devices, see [PreferredInput](https://creat
  e.roblox.com/docs/reference/engine/classes/UserInputService#PreferredInput) which more accurately
  reflects which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the
  primary input.

TouchScreenEnabled

Describes whether the user's device has a touch screen, reflecting the device's true hardware
  capability.

UserInputService.TouchScreenEnabled:[boolean](https://create.roblox.com/docs/luau/booleans)

Read-only. Whether the user's device has a touch screen. Defaults to false; the engine sets it to
  true on devices with a physical touch screen.

Unlike [TouchEnabled](https://create.roblox.com/docs/reference/engine/classes/UserInputService#Touch
  Enabled), which reports false on some touch-capable desktop hardware (such as a Windows laptop
  with a touch screen) to avoid switching those devices to mobile-style controls, TouchScreenEnabled
  reflects the device's true touch capability.

Methods

CreateVirtualInput

Creates a [VirtualInput](https://create.roblox.com/docs/reference/engine/classes/VirtualInput)
  object for simulating mouse, keyboard, pointer, and touch input.

Parameters

| target:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance)? Default Value: nil Optional. The window to send input to instead of the main viewport, such as a [DockWidgetPluginGui](https://create.roblox.com/docs/reference/engine/classes/DockWidgetPluginGui). Must be a [LayerCollector](https://create.roblox.com/docs/reference/engine/classes/LayerCollector) in the same [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel). Non-main windows must be parented and accessible to the calling script's security context. If nil, input goes to the main viewport. |
|---|

This method creates a
  [VirtualInput](https://create.roblox.com/docs/reference/engine/classes/VirtualInput) object for
  simulating mouse, keyboard, pointer, and touch input as if it were performed by a real user. It is
  intended for testing and automation workflows that need to simulate user interaction inside a
  running experience. Simulated input is restricted to the experience's own UI elements and cannot
  interact with arbitrary or system-level GUI.

This method throws a runtime error if
  [VirtualInput](https://create.roblox.com/docs/reference/engine/classes/VirtualInput) is not
  supported in the current context, if the
  [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) is unavailable, or
  if target is invalid, unparented, or inaccessible to the calling script.

GetConnectedGamepads

UserInputService:GetConnectedGamepads():[{any}](https://create.roblox.com/docs/luau/tables#arrays)

Returns

An array of [UserInputTypes](https://create.roblox.com/docs/reference/engine/enums/UserInputType)
  corresponding with the gamepads connected to the user's device.

This method returns an array of
  [Enum.UserInputType](https://create.roblox.com/docs/reference/engine/enums/UserInputType) gamepads
  currently connected. If no gamepads are connected, the array will be empty.

Alternatively to detecting all gamepads, the [PreferredInput](https://create.roblox.com/docs/referen
  ce/engine/classes/UserInputService#PreferredInput) property can be used to more accurately reflect
  which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the primary
  input.

GetDeviceAcceleration

Returns an [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) that
  describes the device's current acceleration.

Returns

An [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) describing the
  device's current acceleration, with
  [Position](https://create.roblox.com/docs/reference/engine/classes/InputObject#Position)
  representing the acceleration force on each local device axis.

This method returns an
  [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) that describes
  the device's current acceleration. For this to function, the user's device must have an enabled
  accelerometer as queried through the [AccelerometerEnabled](https://create.roblox.com/docs/referen
  ce/engine/classes/UserInputService#AccelerometerEnabled) property.

To track when the device's acceleration changes, use the [DeviceAccelerationChanged](https://create.
  roblox.com/docs/reference/engine/classes/UserInputService#DeviceAccelerationChanged) event.

Code Samples

Output Device Acceleration

This example checks if a user's device has an enabled accelerometer and, if true, it outputs the
  current acceleration.

```luau
local UserInputService = game:GetService("UserInputService")

if UserInputService.AccelerometerEnabled then
	local acceleration = UserInputService:GetDeviceAcceleration().Position
	print(acceleration)
else
	warn("Cannot get device acceleration because device does not have an enabled accelerometer!")
end
```

GetDeviceGravity

Returns an [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject)
  describing the device's current gravity vector.

Returns

An [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) describing the
  device's current gravity vector, with
  [Position](https://create.roblox.com/docs/reference/engine/classes/InputObject#Position)
  representing the force of gravity on each local device axis.

Code Samples

Moving Objects with the Gyroscope

This example implements a level where the bubble will move along the X and Z axes depending on the
  device's current gryoscope position.

```luau
local UserInputService = game:GetService("UserInputService")

local bubble = script.Parent:WaitForChild("Bubble")
local camera = workspace.CurrentCamera

camera.CameraType = Enum.CameraType.Scriptable
camera.CFrame = CFrame.new(0, 20, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

if UserInputService.GyroscopeEnabled then
	-- Bind event to when gyroscope detects change
	UserInputService.DeviceGravityChanged:Connect(function(accel)
		-- Move the bubble in the world based on the gyroscope data
		bubble.Position = Vector3.new(-8 * accel.Position.X, 1.8, -8 * accel.Position.Z)
	end)
end
```

GetDeviceRotation

UserInputService:GetDeviceRotation():[Tuple](https://create.roblox.com/docs/luau/tuples)

Returns

A tuple containing two properties: The delta describing the amount of rotation that last happened,
  and the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) of the device's
  current rotation relative to its default reference frame.

This method returns an
  [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) and a
  [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) describing the device's
  current rotation vector.

Device rotation is only tracked for devices with an enabled gyroscope as queried through [GyroscopeE
  nabled](https://create.roblox.com/docs/reference/engine/classes/UserInputService#GyroscopeEnabled)
  .

Code Samples

Output Device Rotation

This example checks if a user's device has an enabled gyroscope and, if true, it outputs the
  device's current [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

```luau
local UserInputService = game:GetService("UserInputService")

if UserInputService.GyroscopeEnabled then
	local _, cf = UserInputService:GetDeviceRotation()
	print(cf)
else
	warn("Cannot get device rotation because device does not have an enabled gyroscope!")
end
```

GetFocusedTextBox

Returns the [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) the client is
  currently focused on.

UserInputService:GetFocusedTextBox():[TextBox](https://create.roblox.com/docs/reference/engine/class
  es/TextBox)

This method returns the [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox)
  the client is currently focused on. A
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) can be manually
  selected by the user, or selection can be forced using the [TextBox:CaptureFocus()](https://create
  .roblox.com/docs/reference/engine/classes/TextBox#CaptureFocus) method. If no
  [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox) is selected, this
  method will return nil.

GetImageForKeyCode

UserInputService:GetImageForKeyCode(keyCode:[Enum.KeyCode](https://create.roblox.com/docs/reference/
  engine/enums/KeyCode)):ContentId

Returns
ContentId

The returned image asset ID.

This method takes the requested
  [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode) and returns the
  associated image for the currently connected gamepad device (limited to Xbox, PlayStation, and
  Windows). This means that if the connected controller is an Xbox One controller, the user sees
  Xbox assets. Similarly, if the connected device is a PlayStation controller, the user sees
  PlayStation assets. If you want to use custom assets, see [GetStringForKeyCode()](https://create.r
  oblox.com/docs/reference/engine/classes/UserInputService#GetStringForKeyCode).

For most use cases, consider using
  [InputActionLabel](https://create.roblox.com/docs/reference/engine/classes/InputActionLabel)
  instead. It is a [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject)
  that automatically displays the correct key icon for an
  [InputAction](https://create.roblox.com/docs/reference/engine/classes/InputAction) and updates
  when the player switches input devices or rebinds the action, without any scripting.
  GetImageForKeyCode() remains useful for advanced or fully custom interfaces where you need direct
  access to the underlying image asset.

Code Samples

UserInputService - Get Image For KeyCode

This API returns the requested image for the given
  [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode).

```luau
local UserInputService = game:GetService("UserInputService")

local imageLabel = script.Parent
local key = Enum.KeyCode.ButtonA

local mappedIconImage = UserInputService:GetImageForKeyCode(key)
imageLabel.Image = mappedIconImage
```

GetKeysPressed

Returns an array of
  [InputObjects](https://create.roblox.com/docs/reference/engine/classes/InputObject) associated
  with the [keys](https://create.roblox.com/docs/reference/engine/enums/KeyCode) currently being
  pressed down.

This method returns an array of
  [InputObjects](https://create.roblox.com/docs/reference/engine/classes/InputObject) associated
  with the keys currently being pressed down. The array can be iterated through to determine which
  keys are currently being pressed, using the
  [InputObject.KeyCode](https://create.roblox.com/docs/reference/engine/classes/InputObject#KeyCode)
  names or values.

To check if a specific key is being pressed, use
  [IsKeyDown()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#IsKeyDown).

GetLastInputType

This method returns the
  [Enum.UserInputType](https://create.roblox.com/docs/reference/engine/enums/UserInputType)
  associated with the user's most recent input. For example, if the user's previous input had been
  pressing the A key, the returned
  [Enum.UserInputType](https://create.roblox.com/docs/reference/engine/enums/UserInputType) value
  would be [Keyboard](https://create.roblox.com/docs/reference/engine/enums/UserInputType).

For seamless cross-platform compatibility on mixed-input devices, see [PreferredInput](https://creat
  e.roblox.com/docs/reference/engine/classes/UserInputService#PreferredInput) which more accurately
  reflects which input (mouse/keyboard, touch, gamepad, etc.) the player is likely using as the
  primary input. GetLastInputType() remains for advanced workflows or control schemes that rely on
  detecting and responding to the player's specific most recent
  [Enum.UserInputType](https://create.roblox.com/docs/reference/engine/enums/UserInputType).

Code Samples

Detect Last Input Type

```luau
local UserInputService = game:GetService("UserInputService")

if UserInputService:GetLastInputType() == Enum.UserInputType.Keyboard then
	print("Most recent input was keyboard!")
end
```

Returns an array of
  [InputObjects](https://create.roblox.com/docs/reference/engine/classes/InputObject) associated
  with the mouse buttons currently being held down.

UserInputService:GetMouseButtonsPressed():{[InputObject](https://create.roblox.com/docs/reference/en
  gine/classes/InputObject)}

Returns

An array of [InputObjects](https://create.roblox.com/docs/reference/engine/classes/InputObject)
  corresponding to the mouse buttons currently being currently held down.

This method returns an array of
  [InputObjects](https://create.roblox.com/docs/reference/engine/classes/InputObject) associated
  with the mouse buttons currently being held down. The array can be iterated through to determine
  which buttons are currently being held, using the
  [InputObject.KeyCode](https://create.roblox.com/docs/reference/engine/classes/InputObject#KeyCode)
  names or values.

Mouse buttons that are tracked by this method include MouseButton1 (left), MouseButton2 (right), and
  MouseButton3 (middle).

If the user is not pressing any mouse button down when the method is called, it will return an empty
  array.

Code Samples

Check Pressed Mouse Buttons

This example checks if the user pressed MouseButton1 (left), MouseButton2 (right), or both mouse
  buttons. This can be extended to behave differently depending on which mouse buttons are pressed,
  including MouseButton3 (middle).

```luau
local UserInputService = game:GetService("UserInputService")

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	-- Return an array of the pressed mouse buttons
	local buttonsPressed = UserInputService:GetMouseButtonsPressed()

	local m1, m2 = false, false
	for _, button in buttonsPressed do
		if button.UserInputType == Enum.UserInputType.MouseButton1 then
			print("MouseButton1 pressed!")
			m1 = true
		end

		if button.UserInputType == Enum.UserInputType.MouseButton2 then
			print("MouseButton2 pressed!")
			m2 = true
		end

		if m1 and m2 then
			print("Both mouse buttons pressed!")
		end
	end
end)
```

GetMouseDelta

Returns the change, in pixels, of the position of the player's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse) in the last rendered frame.
  Only works if the mouse is locked.

UserInputService:GetMouseDelta():[Vector2](https://create.roblox.com/docs/reference/engine/datatypes
  /Vector2)

Returns

Change in movement of the mouse.

This method returns the change, in pixels, of the position of the player's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse) in the last rendered frame,
  only if the mouse has been locked using the [MouseBehavior](https://create.roblox.com/docs/referen
  ce/engine/classes/UserInputService#MouseBehavior) property; otherwise the returned
  [Vector2](https://create.roblox.com/docs/reference/engine/datatypes/Vector2) values will be 0.

The sensitivity of the mouse, determined in the client's settings and [MouseDeltaSensitivity](https:
  //create.roblox.com/docs/reference/engine/classes/UserInputService#MouseDeltaSensitivity), will
  influence the result.

Code Samples

Getting Mouse Delta

The following example measures any mouse movement in pixels from the last render step to the current
  render step. If the user has set their camera sensitivity to be higher or lower than 1 in the
  experience's menu, it will affect the returned value.

```luau
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter

local function onRenderStep()
	local delta = UserInputService:GetMouseDelta()
	if delta ~= Vector2.new(0, 0) then
		print("The mouse has moved", delta, "since the last step")
	end
end

RunService:BindToRenderStep("MeasureMouseMovement", Enum.RenderPriority.Input.Value, onRenderStep)
```

GetMouseLocation

Returns the current screen location of the player's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse) relative to the top-left
  corner of the screen.

UserInputService:GetMouseLocation():[Vector2](https://create.roblox.com/docs/reference/engine/dataty
  pes/Vector2)

Returns

A [Vector2](https://create.roblox.com/docs/reference/engine/datatypes/Vector2) representing the
  current screen location of the mouse, in pixels.

This method returns a [Vector2](https://create.roblox.com/docs/reference/engine/datatypes/Vector2)
  representing the current screen location of the player's
  [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse) in pixels relative to the
  top‑left corner. This does not account for the
  [Enum.ScreenInsets](https://create.roblox.com/docs/reference/engine/enums/ScreenInsets); to get
  the top‑left and bottom‑right insets, call [GuiService:GetGuiInset()](https://create.roblox.com/do
  cs/reference/engine/classes/GuiService#GetGuiInset).

If the location of the mouse pointer is offscreen or the player's device does not have a mouse, the
  returned value will be undetermined.

Returns an array of gamepads connected and enabled for
  [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject) navigation in
  descending order of priority.

UserInputService:GetNavigationGamepads():[{any}](https://create.roblox.com/docs/luau/tables#arrays)

Returns

An array of [UserInputTypes](https://create.roblox.com/docs/reference/engine/enums/UserInputType)
  that can be used for navigation, in descending order of priority.

GetStringForKeyCode

Returns a string representing a key the user should press in order to input a given
  [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode), optionally in an
  abbreviated format.

Returns

A string representing the key the user should press for the given key code, formatted according to
  the specified [Enum.KeyCodeStringFormat](https://create.roblox.com/docs/reference/engine/enums/Key
  CodeStringFormat).

This method returns a string representing a key the user should press in order to input a given
  [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode), keeping in mind
  their keyboard layout. For key codes that require some modifier to be held, this method returns
  the key to be pressed in addition to the modifier. See the examples below for further explanation.

For most use cases, consider using
  [InputActionLabel](https://create.roblox.com/docs/reference/engine/classes/InputActionLabel)
  instead. It is a [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject)
  that automatically displays the correct key text or icon for an
  [InputAction](https://create.roblox.com/docs/reference/engine/classes/InputAction) and updates
  when the player switches input devices or rebinds the action, without any scripting.
  GetStringForKeyCode() remains useful for advanced or fully custom interfaces where you need the
  raw display string.

When using Roblox with a non‑QWERTY keyboard layout, key codes are mapped to equivalent QWERTY
  positions. For example, pressing A on an AZERTY keyboard results in
  [Enum.KeyCode.Q](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Q), potentially
  leading to mismatched information on experience UI elements. This method solves the issue by
  providing the actual key to be pressed while using non‑QWERTY keyboard layouts.

| KeyCode | QWERTY Return | AZERTY Return |
|---|---|---|
| [Enum.KeyCode.Q](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Q) | Q | A |
| [Enum.KeyCode.W](https://create.roblox.com/docs/reference/engine/enums/KeyCode#W) | W | Z |
| [Enum.KeyCode.Equals](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Equals) | = | = |
| [Enum.KeyCode.At](https://create.roblox.com/docs/reference/engine/enums/KeyCode#At) | 2 because @ is typed with Shift2 | É |

#### Abbreviated Format

When format is set to [Enum.KeyCodeStringFormat.Abbreviated](https://create.roblox.com/docs/referenc
  e/engine/enums/KeyCodeStringFormat#Abbreviated), the method returns shortened key names suitable
  for compact UI elements, for example "LCtrl" instead of "LeftControl", "Bksp" instead of
  "Backspace", or "Esc" instead of "Escape". If no abbreviation exists for the given key code, the
  default string is returned.

#### Gamepad Usage

GetStringForKeyCode() returns the string mapping for the
  [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode) for the most
  recently connected gamepad. If the connected controller is not supported, the method returns the
  default string conversion for the requested key code.

The following example shows how you can map custom assets for
  [ButtonA](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonA):

```luau
local UserInputService = game:GetService("UserInputService")

local imageLabel = script.Parent
local key = Enum.KeyCode.ButtonA

local mappings = {
	ButtonA = "rbxasset://BUTTON_A_ASSET", -- Replace with the desired ButtonA asset
	ButtonCross = "rbxasset://BUTTON_CROSS_ASSET"  -- Replace with the desired ButtonCross asset
}

local mappedKey = UserInputService:GetStringForKeyCode(key)
local image = mappings[mappedKey]

imageLabel.Image = image
```

#### Gamepad Mappings

The directional pad key codes do not have any differences based on device. [Enum.KeyCode.ButtonSelec
  t](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonSelect) has slightly
  different behavior in some cases. Use both PlayStation mappings to ensure users see the correct
  buttons.

| KeyCode | PlayStation Return Value | Xbox Return Value |
|---|---|---|
| [Enum.KeyCode.ButtonA](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonA) | ButtonCross | ButtonA |
| [Enum.KeyCode.ButtonB](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonB) | ButtonCircle | ButtonB |
| [Enum.KeyCode.ButtonX](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonX) | ButtonSquare | ButtonX |
| [Enum.KeyCode.ButtonY](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonY) | ButtonTriangle | ButtonY |
| [Enum.KeyCode.ButtonL1](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL1) | ButtonL1 | ButtonLB |
| [Enum.KeyCode.ButtonL2](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL2) | ButtonL2 | ButtonLT |
| [Enum.KeyCode.ButtonL3](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL3) | ButtonL3 | ButtonLS |
| [Enum.KeyCode.ButtonR1](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR1) | ButtonR1 | ButtonRB |
| [Enum.KeyCode.ButtonR2](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR2) | ButtonR2 | ButtonRT |
| [Enum.KeyCode.ButtonR3](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR3) | ButtonR3 | ButtonRS |
| [Enum.KeyCode.ButtonStart](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonStart) | ButtonOptions | ButtonStart |
| [Enum.KeyCode.ButtonSelect](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonSelect) | ButtonTouchpad and ButtonShare | ButtonSelect |

#### Legacy System Images

When using a [Enum.KeyCode](https://create.roblox.com/docs/reference/engine/enums/KeyCode) that may
  be better represented as an image, such as for an
  [ImageLabel](https://create.roblox.com/docs/reference/engine/classes/ImageLabel) in a user
  interface, you can use the following legacy icons. However, it's recommended that you use [GetImag
  eForKeyCode()](https://create.roblox.com/docs/reference/engine/classes/UserInputService#GetImageFo
  rKeyCode) as a more modern, cross‑platform method to retrieve Xbox and PlayStation controller
  icons.

| KeyCode | Asset ID |
|---|---|
| [Enum.KeyCode.ButtonX](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonX) | rbxasset://textures/ui/Controls/xboxX.png |
| [Enum.KeyCode.ButtonY](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonY) | rbxasset://textures/ui/Controls/xboxY.png |
| [Enum.KeyCode.ButtonA](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonA) | rbxasset://textures/ui/Controls/xboxA.png |
| [Enum.KeyCode.ButtonB](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonB) | rbxasset://textures/ui/Controls/xboxB.png |
| [Enum.KeyCode.DPadLeft](https://create.roblox.com/docs/reference/engine/enums/KeyCode#DPadLeft) | rbxasset://textures/ui/Controls/dpadLeft.png |
| [Enum.KeyCode.DPadRight](https://create.roblox.com/docs/reference/engine/enums/KeyCode#DPadRight) | rbxasset://textures/ui/Controls/dpadRight.png |
| [Enum.KeyCode.DPadUp](https://create.roblox.com/docs/reference/engine/enums/KeyCode#DPadUp) | rbxasset://textures/ui/Controls/dpadUp.png |
| [Enum.KeyCode.DPadDown](https://create.roblox.com/docs/reference/engine/enums/KeyCode#DPadDown) | rbxasset://textures/ui/Controls/dpadDown.png |
| [Enum.KeyCode.ButtonSelect](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonSelect) | rbxasset://textures/ui/Controls/xboxView.png |
| [Enum.KeyCode.ButtonStart](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonStart) | rbxasset://textures/ui/Controls/xboxmenu.png |
| [Enum.KeyCode.ButtonL1](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL1) | rbxasset://textures/ui/Controls/xboxLB.png |
| [Enum.KeyCode.ButtonR1](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR1) | rbxasset://textures/ui/Controls/xboxRB.png |
| [Enum.KeyCode.ButtonL2](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL2) | rbxasset://textures/ui/Controls/xboxLT.png |
| [Enum.KeyCode.ButtonR2](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR2) | rbxasset://textures/ui/Controls/xboxRT.png |
| [Enum.KeyCode.ButtonL3](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonL3) | rbxasset://textures/ui/Controls/xboxLS.png |
| [Enum.KeyCode.ButtonR3](https://create.roblox.com/docs/reference/engine/enums/KeyCode#ButtonR3) | rbxasset://textures/ui/Controls/xboxRS.png |
| [Enum.KeyCode.Thumbstick1](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Thumbstick1) | rbxasset://textures/ui/Controls/xboxLSDirectional.png |
| [Enum.KeyCode.Thumbstick2](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Thumbstick2) | rbxasset://textures/ui/Controls/xboxRSDirectional.png |
| [Enum.KeyCode.Backspace](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Backspace) | rbxasset://textures/ui/Controls/backspace.png |
| [Enum.KeyCode.Return](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Return) | rbxasset://textures/ui/Controls/return.png |
| [Enum.KeyCode.LeftShift](https://create.roblox.com/docs/reference/engine/enums/KeyCode#LeftShift) | rbxasset://textures/ui/Controls/shift.png |
| [Enum.KeyCode.RightShift](https://create.roblox.com/docs/reference/engine/enums/KeyCode#RightShift) | rbxasset://textures/ui/Controls/shift.png |
| [Enum.KeyCode.Tab](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Tab) | rbxasset://textures/ui/Controls/tab.png |
| [Enum.KeyCode.Quote](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Quote) | rbxasset://textures/ui/Controls/apostrophe.png |
| [Enum.KeyCode.Comma](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Comma) | rbxasset://textures/ui/Controls/comma.png |
| [Enum.KeyCode.Backquote](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Backquote) | rbxasset://textures/ui/Controls/graveaccent.png |
| [Enum.KeyCode.Period](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Period) | rbxasset://textures/ui/Controls/period.png |
| [Enum.KeyCode.Space](https://create.roblox.com/docs/reference/engine/enums/KeyCode#Space) | rbxasset://textures/ui/Controls/spacebar.png |

IsKeyDown

Returns whether the given [key](https://create.roblox.com/docs/reference/engine/enums/KeyCode) is
  currently held down.

Returns

Whether the specified key is being held down.

This method returns true if a particular key is pressed on a keyboard, otherwise returns false.

See also [InputBinding](https://create.roblox.com/docs/reference/engine/classes/InputBinding) as a
  way to hook key and other input interactions to
  [InputActions](https://create.roblox.com/docs/reference/engine/classes/InputAction).

Returns whether the given mouse button is currently held down.

Returns

Whether the given mouse button is currently held down.

This method returns true if a particular mouse button is pressed, otherwise returns false.

See also [InputBinding](https://create.roblox.com/docs/reference/engine/classes/InputBinding) as a
  way to hook mouse button and other input interactions to
  [InputActions](https://create.roblox.com/docs/reference/engine/classes/InputAction).

RecenterUserHeadCFrame

Recenters the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) of the VR
  headset to the current orientation of the headset worn by the user.

UserInputService:RecenterUserHeadCFrame():()

Returns
()

This method recenters the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)
  of the VR headset to the current orientation of the headset worn by the user. This means that the
  headset's current orientation is set to
  [CFrame.new()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#new).

This method behaves identically to the
  [VRService](https://create.roblox.com/docs/reference/engine/classes/VRService) method [RecenterUse
  rHeadCFrame()](https://create.roblox.com/docs/reference/engine/classes/VRService#RecenterUserHeadC
  Frame).

Events

DeviceAccelerationChanged

Fires when a user moves a device that has an accelerometer.

This event fires when a user moves a device that has an accelerometer, a component found in most
  mobile devices that measures acceleration (change in speed). To determine whether a user's device
  has an accelerometer enabled, use [AccelerometerEnabled](https://create.roblox.com/docs/reference/
  engine/classes/UserInputService#AccelerometerEnabled).

This event can be used along with [GetDeviceAcceleration()](https://create.roblox.com/docs/reference
  /engine/classes/UserInputService#GetDeviceAcceleration) to determine the current movement of a
  user's device.

Code Samples

Control Players Using the Accelerometer

This example uses the accelerometer to move the player character when a mobile device is
  accelerated. The character will move along the axis that the device was moved.

```luau
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local SENSITIVITY = 0.2

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")

local ready = true

local function changeAcceleration(acceleration)
	if ready then
		ready = false
		local accel = acceleration.Position

		if accel.Y >= SENSITIVITY then
			humanoid.Jump = true
		end

		if accel.Z <= -SENSITIVITY then
			humanoid:Move(Vector3.new(-1, 0, 0))
		end
		if accel.Z >= SENSITIVITY then
			humanoid:Move(Vector3.new(1, 0, 0))
		end
		if accel.X <= -SENSITIVITY then
			humanoid:Move(Vector3.new(0, 0, 1))
		end
		if accel.X >= SENSITIVITY then
			humanoid:Move(Vector3.new(0, 0, -1))
		end
		task.wait(1)
		ready = true
	end
end

if UserInputService.AccelerometerEnabled then
	UserInputService.DeviceAccelerationChanged:Connect(changeAcceleration)
end
```

DeviceGravityChanged

Fires when the force of gravity changes on a device that has an enabled accelerometer.

Parameters

| gravity:[InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) An [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject) with a [Position](https://create.roblox.com/docs/reference/engine/classes/InputObject#Position) property that shows the force of gravity on each local device axis. This position can be used as a direction to determine the direction of gravity relative to the device. |
|---|

This event fires when the device's gravity
  [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) changes on a device
  that has an accelerometer. To determine whether a user's device has an accelerometer enabled, use 
  [AccelerometerEnabled](https://create.roblox.com/docs/reference/engine/classes/UserInputService#Ac
  celerometerEnabled).

A device's gravity vector represent the force of gravity on each of the device's X, Y, and Z axes.
  While gravity never changes, the force it exerts on each axis changes when the device rotates and
  changes orientation. The force value exerted on each axis is a unit vector ranging from -1 to 1.

If the device has an enabled accelerometer, you can use the [GetDeviceGravity()](https://create.robl
  ox.com/docs/reference/engine/classes/UserInputService#GetDeviceGravity) method to get the current
  force of gravity on the user's device.

Code Samples

Move a Ball using the Accelerometer

This code adds a force on a part so that it falls in the direction of actual gravity relative to the
  user's device. In order for this example to work as expected, it must be placed in a
  [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) and the user's
  device must have an accelerometer.

```luau
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local ball = script.Parent:WaitForChild("Ball")
local mass = ball:GetMass()
local gravityForce = ball:WaitForChild("Gravi...


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/CollectionService
---
CollectionService

A service which manages instance collections using assigned tags.

CollectionService manages groups (collections) of instances with tags. Tags are sets of strings applied to instances that replicate from the server to the client. They are also serialized when places are saved.

The primary use of CollectionService is to register instances with specific tags that you can use to extend their behavior. If you find yourself adding the same script to many different instances, a script that uses CollectionService may be better.

Tags can be added or removed through this class' methods such as [AddTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#AddTag) or [RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#RemoveTag). They can also be managed directly in Studio through the [Tags](https://create.roblox.com/docs/studio/properties#instance-tags) section of an instance's properties.

##### Replication

When tags replicate, all tags on an instance replicate at the same time. Therefore, if you set a tag on an instance from the client then add/remove a different tag on the same instance from the server, the client's local tags on the instance are overwritten. In [StreamingEnabled](https://create.roblox.com/docs/reference/engine/classes/Workspace#StreamingEnabled) places, instances can be unloaded as they leave the client's streamed area. If such an instance re-enters the streamed area, properties and tags will be re-synchronized from the server. This can cause changes made by [LocalScripts](https://create.roblox.com/docs/reference/engine/classes/LocalScript) to be overwritten/removed.

API Reference

Methods

AddTag

Parameters

| instance:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) The [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) to apply the tag to. |
|---|
| tag:[string](https://create.roblox.com/docs/luau/strings) The tag string to apply to the instance. |

Returns
()

This method applies a tag to an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), doing nothing if the tag is already applied to that instance. Successfully adding a tag will fire a signal created by [GetInstanceAddedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceAddedSignal) with the given tag.

##### Warnings

- An instance's tags that were added client-side will be dropped if the server later adds or removes a tag on that instance because the server replicates all tags together and overwrites previous tags.
- When tagging an instance, it is common that some resources are used to give the tag its functionality, for example event connections or tables. To prevent memory leaks, it's a good idea to clean these up (disconnect, set to nil, etc.) when no longer needed for a tag. Do this when calling [RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#RemoveTag), calling [Instance:Destroy()](https://create.roblox.com/docs/reference/engine/classes/Instance#Destroy) or in a function connected to a signal returned by [GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal).

CreateCollection

Creates a [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) that tracks every instance matching a query.

Parameters

| query:[string](https://create.roblox.com/docs/luau/strings) The selector that defines which instances belong to the collection. See [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) for the syntax. |
|---|
| root:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) Default Value: nil The collection only tracks descendants of this instance. Defaults to [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace). |

Creates a [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection), a live group of instances defined by a query. Unlike [GetTagged()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetTagged), which returns a fixed array, a collection keeps tracking which instances match and runs your callbacks as instances join and leave.

See [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) for query syntax, callbacks, and lifetime.

```luau
local CollectionService = game:GetService("CollectionService")

-- Every Part tagged KillBrick under Workspace
local killBricks = CollectionService:CreateCollection("Part.KillBrick")

function killBricks.OnTouched(brick: Part, otherPart: BasePart)
	local character = otherPart.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end
```

Returns an array of all tags in the experience.

CollectionService:GetAllTags():[{any}](https://create.roblox.com/docs/luau/tables#arrays)

Returns

An array of all tags that currently have at least one tagged instance in the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel).

Returns an array of all tags that currently have at least one tagged instance inside the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel). The returned array does not guarantee any particular ordering.

A tag appears in the result as soon as any instance bearing it enters the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) (for example by being parented to [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace)), and it is removed from the result once the last instance with that tag leaves the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) or has the tag removed. This means calling GetAllTags() immediately after removing the last instance with a given tag will no longer include that tag.

GetCollections

Gets an array of every [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) the given instance is currently a member of.

Returns

An array of the [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) values the instance is currently a member of. Empty if the instance matches no active query.

This method is the [Collection](https://create.roblox.com/docs/reference/engine/datatypes/Collection) equivalent of [CollectionService.GetTags()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetTags). It performs a reverse lookup on the instance and returns the collections it's a member of. Collections are not cached on [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) like tags, so this call scans all active collections looking for membership.

GetInstanceAddedSignal

Returns a signal that fires when a given tag is added to an instance.

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to watch for. |
|---|

Returns

An event that fires when you add the tag to an instance.

Given a tag (string), this method returns a signal which fires under two conditions:

- The tag is assigned to an instance within the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) using [CollectionService:AddTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#AddTag) or [Instance:AddTag()](https://create.roblox.com/docs/reference/engine/classes/Instance#AddTag).
- An instance with the given tag is added as a descendant of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel), for example by setting [Instance.Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) or similar.

Subsequent calls to this method with the same tag return the same signal object. Consider also calling [GetTagged()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetTagged) to get a list of instances that already have a tag (and thus won't fire the event if they already are in the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel)).

See also [GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal) which returns an event that fires under similar conditions.

Code Samples

Deadly Bricks using CollectionService

This code sample causes any [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart) with the tag Deadly to kill any [Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid) that touches it. It does this using a common pattern with [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService) to listen for all parts with the tag and make a connection, then disconnect the connection when the tag is removed.

```luau
local CollectionService = game:GetService("CollectionService")

local tag = "Deadly"

local function onDeadlyPartTouched(otherPart)
	if not otherPart.Parent then
		return
	end
	local humanoid = otherPart.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

-- Save the connections so they can be disconnected when the tag is removed
local connections = {}

local function onInstanceAdded(object)
	-- Confirm that the object with this tag is a BasePart
	if object:IsA("BasePart") then
		connections[object] = object.Touched:Connect(onDeadlyPartTouched)
	end
end

local function onInstanceRemoved(object)
	-- If there is a stored connection on this object, disconnect/remove it
	if connections[object] then
		connections[object]:Disconnect()
		connections[object] = nil
	end
end

-- Listen for this tag being applied to objects
CollectionService:GetInstanceAddedSignal(tag):Connect(onInstanceAdded)
CollectionService:GetInstanceRemovedSignal(tag):Connect(onInstanceRemoved)

-- Also detect any objects that already have the tag
for _, object in pairs(CollectionService:GetTagged(tag)) do
	onInstanceAdded(object)
end
```

GetInstanceRemovedSignal

Returns a signal that fires when a given tag is removed from an instance.

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to watch for. |
|---|

Returns

An event that fires when you remove the tag from an instance.

Given a tag (string), this method returns a signal which fires under two conditions:

- The tag is removed from an instance within the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) using [CollectionService:RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#RemoveTag) or [Instance:RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/Instance#RemoveTag).
- An instance with the given tag is removed as a descendant of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel), for example by un‑setting [Instance.Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) or similar.

Subsequent calls to this method with the same tag return the same signal object. The signal is useful for cleaning up resources used by instances that once had tags, such as disconnecting connections.

See also [GetInstanceAddedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceAddedSignal) which returns an event that fires under similar conditions.

Code Samples

Deadly Bricks using CollectionService

This code sample causes any [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart) with the tag Deadly to kill any [Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid) that touches it. It does this using a common pattern with [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService) to listen for all parts with the tag and make a connection, then disconnect the connection when the tag is removed.

```luau
local CollectionService = game:GetService("CollectionService")

local tag = "Deadly"

local function onDeadlyPartTouched(otherPart)
	if not otherPart.Parent then
		return
	end
	local humanoid = otherPart.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

-- Save the connections so they can be disconnected when the tag is removed
local connections = {}

local function onInstanceAdded(object)
	-- Confirm that the object with this tag is a BasePart
	if object:IsA("BasePart") then
		connections[object] = object.Touched:Connect(onDeadlyPartTouched)
	end
end

local function onInstanceRemoved(object)
	-- If there is a stored connection on this object, disconnect/remove it
	if connections[object] then
		connections[object]:Disconnect()
		connections[object] = nil
	end
end

-- Listen for this tag being applied to objects
CollectionService:GetInstanceAddedSignal(tag):Connect(onInstanceAdded)
CollectionService:GetInstanceRemovedSignal(tag):Connect(onInstanceRemoved)

-- Also detect any objects that already have the tag
for _, object in pairs(CollectionService:GetTagged(tag)) do
	onInstanceAdded(object)
end
```

GetTagged

Returns an array of instances in the game with a given tag.

CollectionService:GetTagged(tag:[string](https://create.roblox.com/docs/luau/strings)):Instances

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to search for. |
|---|

Returns
Instances

An array of all instances with the tag.

This method returns an array of instances with a given tag which are descendants of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel). Removing a tag using [CollectionService:RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#RemoveTag) or [Instance:RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/Instance#RemoveTag) ensures this method does not return them.

If you want to detect all instances with a tag, both present and future, use this method to iterate over instances while also making a connection to a signal returned by [GetInstanceAddedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceAddedSignal).

This method does not guarantee any ordering of the returned instances. Additionally, it's possible that instances can have the given tag assigned to them but not be a descendant of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel), for example its parent is nil; this method will not return such instances.

Code Samples

Deadly Bricks using CollectionService

This code sample causes any [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart) with the tag Deadly to kill any [Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid) that touches it. It does this using a common pattern with [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService) to listen for all parts with the tag and make a connection, then disconnect the connection when the tag is removed.

```luau
local CollectionService = game:GetService("CollectionService")

local tag = "Deadly"

local function onDeadlyPartTouched(otherPart)
	if not otherPart.Parent then
		return
	end
	local humanoid = otherPart.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

-- Save the connections so they can be disconnected when the tag is removed
local connections = {}

local function onInstanceAdded(object)
	-- Confirm that the object with this tag is a BasePart
	if object:IsA("BasePart") then
		connections[object] = object.Touched:Connect(onDeadlyPartTouched)
	end
end

local function onInstanceRemoved(object)
	-- If there is a stored connection on this object, disconnect/remove it
	if connections[object] then
		connections[object]:Disconnect()
		connections[object] = nil
	end
end

-- Listen for this tag being applied to objects
CollectionService:GetInstanceAddedSignal(tag):Connect(onInstanceAdded)
CollectionService:GetInstanceRemovedSignal(tag):Connect(onInstanceRemoved)

-- Also detect any objects that already have the tag
for _, object in pairs(CollectionService:GetTagged(tag)) do
	onInstanceAdded(object)
end
```

Gets an array of all tags applied to a given instance.

Parameters

| instance:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) The instance whose tags should be returned. |
|---|

Returns

An array of strings which are the tags applied to the given instance.

Given an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), this method returns an array of strings which are the tags applied to the instance.

This method is useful when you want to do something with multiple instance tags at once, but it's inefficient to check for the existence of a single tag. For this, use [HasTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#HasTag) to check for a single tag.

Code Samples

Using Tags and CollectionService

This code sample demonstrates adding, removing and querying a tag from an object using [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService).

```luau
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local object = Workspace.Part

-- Add a tag
CollectionService:AddTag(object, "Deadly")

-- Query for a tag
if CollectionService:HasTag(object, "Deadly") then
	print(object:GetFullName() .. " is deadly")
end

-- List tags on an object
local tags = CollectionService:GetTags(object)
print("The object " .. object:GetFullName() .. " has tags: " .. table.concat(tags, ", "))

-- Remove a tag
CollectionService:RemoveTag(object, "Deadly")
```

HasTag

Check whether an instance has a given tag.

Parameters

| instance:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) The instance to check for the presence of a tag. |
|---|
| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to check for. |

Returns

Whether the instance has the tag.

This method returns whether a given [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) has a tag.

By extension, any tags returned by a call to [GetTags()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetTags) on an instance will return true when used with this method.

Code Samples

Using Tags and CollectionService

This code sample demonstrates adding, removing and querying a tag from an object using [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService).

```luau
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local object = Workspace.Part

-- Add a tag
CollectionService:AddTag(object, "Deadly")

-- Query for a tag
if CollectionService:HasTag(object, "Deadly") then
	print(object:GetFullName() .. " is deadly")
end

-- List tags on an object
local tags = CollectionService:GetTags(object)
print("The object " .. object:GetFullName() .. " has tags: " .. table.concat(tags, ", "))

-- Remove a tag
CollectionService:RemoveTag(object, "Deadly")
```

RemoveTag

Removes a tag from an instance.

Parameters

| instance:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) The instance to remove the tag from. |
|---|
| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to remove from the instance. |

Returns
()

This method removes a tag from an instance. Successfully removing a tag will fire a signal created by [GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal) with the given tag.

When removing a tag, it's common that some resources are used to give the tag its functionality, for example event connections or tables. To prevent memory leaks, it's a good idea to clean these up (disconnect, set to nil, etc.) when no longer needed for a tag.

Code Samples

Using Tags and CollectionService

This code sample demonstrates adding, removing and querying a tag from an object using [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService).

```luau
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local object = Workspace.Part

-- Add a tag
CollectionService:AddTag(object, "Deadly")

-- Query for a tag
if CollectionService:HasTag(object, "Deadly") then
	print(object:GetFullName() .. " is deadly")
end

-- List tags on an object
local tags = CollectionService:GetTags(object)
print("The object " .. object:GetFullName() .. " has tags: " .. table.concat(tags, ", "))

-- Remove a tag
CollectionService:RemoveTag(object, "Deadly")
```

Events

TagAdded

Fires when a tag is added to an instance and the added tag is the only occurrence of that tag in the place.

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The name of the tag that entered use. |
|---|

This event fires when a tag transitions from being unused to being in use — specifically, when a tag is applied to an instance inside the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) and no other instance in the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) previously had that tag. The event passes the tag name as its parameter.

TagAdded fires once per tag lifetime, not once per instance. To detect every individual instance that receives a particular tag, use [GetInstanceAddedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceAddedSignal) instead.

The event fires asynchronously (deferred to the next resumption point), not synchronously inside the [AddTag()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#AddTag) call that triggered it.

TagRemoved

Fires when a tag is removed from an instance and the removed tag is no longer used anywhere in the place.

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The name of the tag that is no longer in use. |
|---|

This event fires when the last instance bearing a given tag leaves the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) or has the tag removed, meaning no instance in the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) still carries that tag. The event passes the tag name as its parameter.

TagRemoved fires once per tag lifetime, not once per instance. To detect every individual instance that loses a particular tag, use [GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal) instead.

The event fires asynchronously (deferred to the next resumption point), not synchronously inside the removal operation that triggered it.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/DataStoreService
---
DataStoreService

A game service that gives access to persistent data storage across places in a game.

DataStoreService exposes methods for getting [GlobalDataStore](https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore) and [OrderedDataStore](https://create.roblox.com/docs/reference/engine/classes/OrderedDataStore) objects. Data stores can only be accessed by game servers, so you can only use [DataStoreService](https://create.roblox.com/docs/reference/engine/classes/DataStoreService) within a [Script](https://create.roblox.com/docs/reference/engine/classes/Script) or a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) that is used by a [Script](https://create.roblox.com/docs/reference/engine/classes/Script).

See [Data stores](https://create.roblox.com/docs/cloud-services/data-stores) for an in-depth guide on data structure, management, error handling, limits, and more.

Code Samples

DataStore Budget

This code sample prints the request budget for all data store request types.

```luau
local DataStoreService = game:GetService("DataStoreService")

for _, enumItem in pairs(Enum.DataStoreRequestType:GetEnumItems()) do
	print(enumItem.Name, DataStoreService:GetRequestBudgetForRequestType(enumItem))
end
```

API Reference

Methods

GetDataStore

Creates a [DataStore](https://create.roblox.com/docs/reference/engine/classes/DataStore) instance with the provided name and scope.

Parameters

| name:[string](https://create.roblox.com/docs/luau/strings) Name of the data store. |
|---|
| scope:[string](https://create.roblox.com/docs/luau/strings) Default Value: "global" (Optional) A string specifying the scope. |
| options:[Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance) Default Value: nil (Optional) A [DataStoreOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreOptions) instance to enable experimental features and v2 API features. |

This function creates a [DataStore](https://create.roblox.com/docs/reference/engine/classes/DataStore) instance with the provided name and scope. Subsequent calls to this method with the same name/scope will return the same object.

Using the scope parameter will restrict operations to that scope by automatically prepending the scope to keys in all operations done on the data store. This function also accepts an optional [DataStoreOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreOptions) instance which includes options for enabling [AllScopes](https://create.roblox.com/docs/reference/engine/classes/DataStoreOptions#AllScopes). See [Versioning, listing, and caching](https://create.roblox.com/docs/cloud-services/data-stores/versioning-listing-and-caching#scopes) for details on scope.

GetGlobalDataStore

Returns the default data store.

DataStoreService:GetGlobalDataStore():[DataStore](https://create.roblox.com/docs/reference/engine/classes/DataStore)

This function returns the default [GlobalDataStore](https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore). If you want to access a specific named data store instead, you should use the [GetDataStore()](https://create.roblox.com/docs/reference/engine/classes/DataStoreService#GetDataStore) function.

Note that the [DataStore](https://create.roblox.com/docs/reference/engine/classes/DataStore) returned by this function always uses the scope u. See [Data stores](https://create.roblox.com/docs/cloud-services/data-stores) for details on scope.

Code Samples

Get GlobalDataStore Instance

```luau
local DataStoreService = game:GetService("DataStoreService")

local GlobalDataStore = DataStoreService:GetGlobalDataStore()

print(GlobalDataStore.Name)
```

GetOrderedDataStore

Parameters

| name:[string](https://create.roblox.com/docs/luau/strings) Name of the ordered data store. |
|---|
| scope:[string](https://create.roblox.com/docs/luau/strings) Default Value: "global" (Optional) A string specifying the scope. Default is "global". |

Code Samples

OrderedDataStore Basics

This code sample demonstrates usage of an OrderedDataStore and pages.

```luau
local DataStoreService = game:GetService("DataStoreService")
local pointsStore = DataStoreService:GetOrderedDataStore("Points")

local function printTopTenPlayers()
	local isAscending = false
	local pageSize = 10
	local pages = pointsStore:GetSortedAsync(isAscending, pageSize)
	local topTen = pages:GetCurrentPage()

	-- The data in 'topTen' is stored with the index being the index on the page
	-- For each item, 'data.key' is the key in the OrderedDataStore and 'data.value' is the value
	for rank, data in ipairs(topTen) do
		local name = data.key
		local points = data.value
		print(name .. " is ranked #" .. rank .. " with " .. points .. "points")
	end

	-- Potentially load the next page...
	--pages:AdvanceToNextPageAsync()
end

-- Create some data
pointsStore:SetAsync("Alex", 55)
pointsStore:SetAsync("Charley", 32)
pointsStore:SetAsync("Sydney", 68)

-- Display the top ten players
printTopTenPlayers()
```

GetRequestBudgetForRequestType

Returns the number of requests that can be made by the given request type.

Returns

The number of data store requests that can currently be made for the specified request type.

This function returns the number of data store requests that the current place can make based on the given [Enum.DataStoreRequestType](https://create.roblox.com/docs/reference/engine/enums/DataStoreRequestType). Any requests made that exceed this budget are subject to throttling. Monitoring and adjusting the frequency of data store requests using this function is recommended.

Code Samples

Print Request Budget

```luau
local DataStoreService = game:GetService("DataStoreService")

local globalStore = DataStoreService:GetGlobalDataStore()

local function printBudget()
         local budget =
   DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementAsync)
	print("Current set/increment budget:", budget)
end

for i = 1, 5 do
	local key = "key" .. i
	local success, err = pcall(function()
		globalStore:SetAsync(key, true)
	end)
	if success then
		printBudget()
	else
		print(err)
	end
end
```

ListDataStoresAsync

Parameters

| prefix:[string](https://create.roblox.com/docs/luau/strings) (Optional) Prefix to enumerate data stores that start with the given prefix. |
|---|
| pageSize:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0 (Optional) Number of items to be returned in each page. If no value is given, the engine sends a default value of 0 to the data store web service, which in turn defaults to 32 items per page. |
| cursor:[string](https://create.roblox.com/docs/luau/strings) (Optional) Cursor to continue iteration. |

Returns a [DataStoreListingPages](https://create.roblox.com/docs/reference/engine/classes/DataStoreListingPages) object for enumerating through all of the experience's data stores. It accepts an optional prefix parameter to only locate data stores whose names start with the provided prefix.

Only data stores containing at least one object will be listed via this function.

SetRateLimitForRequestType

Sets the rate limit for a given request type per minute.

Returns
()

Sets the per-server rate limit (requests per minute) for a given Data Store request type. The configured limit overrides the default rate limit for that request type on the current server. The rate limit is calculated as rateLimit = baseLimit + (perPlayerLimit * numPlayers), where numPlayers is the current number of active players on the server. [DataStoreRequestType.OnUpdate](https://create.roblox.com/docs/reference/engine/enums/DataStoreRequestType#OnUpdate) and [DataStoreRequestType.UpdateAsync](https://create.roblox.com/docs/reference/engine/enums/DataStoreRequestType#UpdateAsync) cannot be configured with this function. Calling this API with those request types will result in an error.

You should call this API once per request type during server initialization. We don't recommend calling this API during active experience logic. If called multiple times, the new limit definitions will immediately overwrite the previous ones.

The baseLimit and perPlayerLimit have different constraints depending on the request type. See the table below for more information.

##### Constraints by Request Type

| Request Type | baseLimit constraints | perPlayerLimit constraints |
|---|---|---|
| GetAsync | [0, 60] | [0, 40] |
| SetIncrementAsync | [0, 60] | [0, 40] |
| UpdateAsync | N/A | N/A |
| GetSortedAsync | [0, 5] | [0, 2] |
| SetIncrementSortedAsync | [0, 30] | [0, 5] |
| OnUpdate | N/A | N/A |
| ListAsync | [0, 5] | [0, 2] |
| GetVersionAsync | [0, 5] | [0, 2] |
| RemoveVersionAsync | [0, 5] | [0, 2] |
| StandardRead | [0, 10000] | [0, 200] |
| StandardWrite | [0, 10000] | [0, 200] |
| StandardList | [0, 10000] | [0, 200] |
| StandardRemove | [0, 10000] | [0, 200] |
| OrderedRead | [0, 10000] | [0, 200] |
| OrderedWrite | [0, 10000] | [0, 200] |
| OrderedList | [0, 10000] | [0, 200] |
| OrderedRemove | [0, 10000] | [0, 200] |

Code Samples

Set Rate Limits

The following example shows the initialization of a script that is used to loop through and migrate all of the data from one standard data store to two others, according to a hypothetical MigrateScript module script. It ultimately deletes the data from the source data store.

```luau
local MigrateScript = require(script.Parent.MigrateScript)
local DataStoreService = game:GetService("DataStoreService")

DataStoreService:SetRateLimitForRequestType(Enum.DataStoreRequestType.StandardRead, 1000, 0)
DataStoreService:SetRateLimitForRequestType(Enum.DataStoreRequestType.StandardWrite, 2000, 0) -- two
  writes, so needs double the limit as get
DataStoreService:SetRateLimitForRequestType(Enum.DataStoreRequestType.StandardList, 100, 0)
DataStoreService:SetRateLimitForRequestType(Enum.DataStoreRequestType.StandardRemove, 1000, 0)

local sourceStore = DataStoreService:GetDataStore("ds_to_migrate")
local destinationStore1 = DataStoreService:GetDataStore("ds_destination_1")
local destinationStore2 = DataStoreService:GetDataStore("ds_destination_2")

-- Helper to wait for budget
local function waitForBudget(requestType)
	while (DataStoreService:GetRequestBudgetForRequestType(requestType) <= 0) do
		task.wait(1)
	end
end

waitForBudget(Enum.DataStoreRequestType.StandardList)

local success, pages = pcall(function()
	return sourceStore:ListKeysAsync()
end)

if success then
	while true do
		local items = pages:GetCurrentPage()

		for _, item in ipairs(items) do

			-- 1. Fetch data from Source
			waitForBudget(Enum.DataStoreRequestType.StandardRead)
			local getSuccess, value = pcall(function()
				return sourceStore:GetAsync(item.KeyName)
			end)

			if getSuccess and value ~= nil then
				-- 2. Migrate data to Destinations
				waitForBudget(Enum.DataStoreRequestType.StandardWrite)
				local setSuccess1, setErr1 = pcall(function()
					destinationStore1:SetAsync(item.KeyName, MigrateScript.Migrate1(value))
				end)

				if setSuccess1 then
					print("Successfully migrated key to destination 1: " .. item.KeyName)
				else
					warn("Failed to migrate key to destination 1: " .. item.KeyName .. " - " .. tostring(setErr1))
				end

				waitForBudget(Enum.DataStoreRequestType.StandardWrite)
				local setSuccess2, setErr2 = pcall(function()
					destinationStore2:SetAsync(item.KeyName, MigrateScript.Migrate2(value))
				end)

				if setSuccess2 then
					print("Successfully migrated key to destination 2: " .. item.KeyName)
				else
					warn("Failed to migrate key to destination 2: " .. item.KeyName .. " - " .. tostring(setErr2))
				end

				-- 3. Delete data from source
				waitForBudget(Enum.DataStoreRequestType.StandardRemove)
				local deleteSuccess, deleteErr = pcall(function()
					sourceStore:RemoveAsync(item.KeyName)
				end)

				if deleteSuccess then
					print("Successfully deleted key from source: " .. item.KeyName)
				else
					warn("Failed to delete key from source: " .. item.KeyName .. " - " .. tostring(deleteErr))
				end
			else
				warn("Failed to fetch key from source: " .. item.KeyName)
			end
		end

		if pages.IsFinished then break end

		-- 3. Advance Page
		waitForBudget(Enum.DataStoreRequestType.StandardList)
		local nextSuccess = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)

		if not nextSuccess then
			warn("Failed to advance to next page.")
			break
		end
	end
	print("Migration process complete.")
else
	warn("Failed to list keys.")
end
```


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/TweenService
---
TweenService

Used to create [Tweens](https://create.roblox.com/docs/reference/engine/classes/Tween) which interpolate, or tween, the properties of instances.

[TweenService](https://create.roblox.com/docs/reference/engine/classes/TweenService) is used to create [Tweens](https://create.roblox.com/docs/reference/engine/classes/Tween) which interpolate, or tween, the properties of instances. [Tweens](https://create.roblox.com/docs/reference/engine/classes/Tween) can be used on any object with compatible property types, including:

[TweenService:Create()](https://create.roblox.com/docs/reference/engine/classes/TweenService#Create), the primary constructor function, takes [TweenInfo](https://create.roblox.com/docs/reference/engine/datatypes/TweenInfo) specifications about the tween and generates the [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) object which can then be used to play the tween.

Note that [Tweens](https://create.roblox.com/docs/reference/engine/classes/Tween) can interpolate multiple properties at the same time, but they must not be interpolating the same property. If two tweens attempt to modify the same property, the initial tween will be cancelled and overwritten by the most recent tween.

Code Samples

Tween Creation

In this example a Tween is created to animate the position and color of a Part. Because the position and color are part of the same tween, they will change at the exact same rate and will reach their goal at the same time.

```luau
local TweenService = game:GetService("TweenService")

local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Color = Color3.new(1, 0, 0)
part.Anchored = true
part.Parent = game.Workspace

local goal = {}
goal.Position = Vector3.new(10, 10, 0)
goal.Color = Color3.new(0, 1, 0)

local tweenInfo = TweenInfo.new(5)

local tween = TweenService:Create(part, tweenInfo, goal)

tween:Play()
```

Looping a Tween

This code sample includes an example of how a looped tween can be created. A part is instanced in the [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace) and a [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) is created using [TweenService:Create()](https://create.roblox.com/docs/reference/engine/classes/TweenService#Create) that is set to animate its position along the Y axis.

The looped effect is achieved by modifying the [TweenInfo](https://create.roblox.com/docs/reference/engine/datatypes/TweenInfo) used in [TweenService:Create()](https://create.roblox.com/docs/reference/engine/classes/TweenService#Create). Specifically, when RepeatCount is set to less than 0, the tween will play indefinitely. Also, setting Reverses to true will cause the tween to play in reverse once it has reached its destination. In combination this creates a looped effect.

The correct way to make a tween play indefinitely is to set RepeatCount to -1. You should avoid using large numbers or [math.huge](https://create.roblox.com/docs/reference/engine/libraries/math#huge) as a substitute as this is unstable and may stop working at any point.

```luau
local TweenService = game:GetService("TweenService")

local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Anchored = true
part.Parent = workspace

local tweenInfo = TweenInfo.new(
	2, -- Time
	Enum.EasingStyle.Linear, -- EasingStyle
	Enum.EasingDirection.Out, -- EasingDirection
	-1, -- RepeatCount (when less than zero the tween will loop indefinitely)
	true, -- Reverses (tween will reverse once reaching its goal)
	0 -- DelayTime
)

local tween = TweenService:Create(part, tweenInfo, { Position = Vector3.new(0, 30, 0) })

tween:Play()
task.wait(10)
tween:Cancel() -- cancel the animation after 10 seconds
```

Pausing a Tween

This sample demonstrates how the playback of a tween can be paused and resumed.

A part is instanced in the Workspace and a tween is setup that will move it 50 studs along the X axis. However during playback the tween is briefly paused, then resumed. To further illustrate this the BrickColor of the part changes from red to green while it is paused.

```luau
local TweenService = game:GetService("TweenService")

local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Anchored = true
part.BrickColor = BrickColor.new("Bright green")
part.Parent = workspace

local goal = {}
goal.Position = Vector3.new(50, 10, 0)

local tweenInfo = TweenInfo.new(10, Enum.EasingStyle.Linear)

local tween = TweenService:Create(part, tweenInfo, goal)

tween:Play()

task.wait(3)
part.BrickColor = BrickColor.new("Bright red")
tween:Pause()

task.wait(2)
part.BrickColor = BrickColor.new("Bright green")
tween:Play()
```

API Reference

Methods

Create

Creates a new [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) given the object whose properties are to be tweened, a [TweenInfo](https://create.roblox.com/docs/reference/engine/datatypes/TweenInfo), and a dictionary of goal property values.

Returns

The newly created [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) configured to interpolate the given properties toward their target values. Call [TweenBase:Play()](https://create.roblox.com/docs/reference/engine/classes/TweenBase#Play) on the returned object to start the tween.

This constructor creates a new [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) from three arguments: the object to tween, the [TweenInfo](https://create.roblox.com/docs/reference/engine/datatypes/TweenInfo) specifications, and a table containing the properties to tween and values to tween to.

The propertyTable parameter needs to be a dictionary where the keys are the string names of the property (for example Position, Transparency, or Color), and the values are the property targets at the end of the tween.

The [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) created using this function is unique to the object given as the instance parameter. To apply the same tween to another object, call this function again with the new object.

Code Samples

Tween Creation

In this example a Tween is created to animate the position and color of a Part. Because the position and color are part of the same tween, they will change at the exact same rate and will reach their goal at the same time.

```luau
local TweenService = game:GetService("TweenService")

local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Color = Color3.new(1, 0, 0)
part.Anchored = true
part.Parent = game.Workspace

local goal = {}
goal.Position = Vector3.new(10, 10, 0)
goal.Color = Color3.new(0, 1, 0)

local tweenInfo = TweenInfo.new(5)

local tween = TweenService:Create(part, tweenInfo, goal)

tween:Play()
```

Looping a Tween

This code sample includes an example of how a looped tween can be created. A part is instanced in the [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace) and a [Tween](https://create.roblox.com/docs/reference/engine/classes/Tween) is created using [TweenService:Create()](https://create.roblox.com/docs/reference/engine/classes/TweenService#Create) that is set to animate its position along the Y axis.

The looped effect is achieved by modifying the [TweenInfo](https://create.roblox.com/docs/reference/engine/datatypes/TweenInfo) used in [TweenService:Create()](https://create.roblox.com/docs/reference/engine/classes/TweenService#Create). Specifically, when RepeatCount is set to less than 0, the tween will play indefinitely. Also, setting Reverses to true will cause the tween to play in reverse once it has reached its destination. In combination this creates a looped effect.

The correct way to make a tween play indefinitely is to set RepeatCount to -1. You should avoid using large numbers or [math.huge](https://create.roblox.com/docs/reference/engine/libraries/math#huge) as a substitute as this is unstable and may stop working at any point.

```luau
local TweenService = game:GetService("TweenService")

local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Anchored = true
part.Parent = workspace

local tweenInfo = TweenInfo.new(
	2, -- Time
	Enum.EasingStyle.Linear, -- EasingStyle
	Enum.EasingDirection.Out, -- EasingDirection
	-1, -- RepeatCount (when less than zero the tween will loop indefinitely)
	true, -- Reverses (tween will reverse once reaching its goal)
	0 -- DelayTime
)

local tween = TweenService:Create(part, tweenInfo, { Position = Vector3.new(0, 30, 0) })

tween:Play()
task.wait(10)
tween:Cancel() -- cancel the animation after 10 seconds
```

SmoothDamp

Smoothly interpolates a value towards a target, simulating a critically damped spring.

TweenService:SmoothDamp(

current:Variant, target:Variant, velocity:Variant, smoothTime:[number](https://create.roblox.com/docs/luau/numbers), maxSpeed:[number](https://create.roblox.com/docs/luau/numbers)?, dt:[number](https://create.roblox.com/docs/luau/numbers)?

):[Tuple](https://create.roblox.com/docs/luau/tuples)

Parameters

| current:Variant The current value to smooth. |
|---|
| target:Variant The target value to reach. |
| velocity:Variant The current velocity with which the current value should approach the target value. You shouldn't modify this value between calls yourself, it's used to store the stateful velocity. In most cases, initialize this with 0, Vector2.zero, Vector3.zero, or CFrame.identity depending on the type, or if needed, with your initial velocity. |
| smoothTime:[number](https://create.roblox.com/docs/luau/numbers) The duration over which the total smoothing operation should take place. Note that since this is a damped spring, there's no guarantee current will be exactly target after this time, but it will be close. Smaller values result in quicker smoothing. |
| maxSpeed:[number](https://create.roblox.com/docs/luau/numbers)? The maximum speed at which the current value should approach the target value. Leaving this nil defaults to math.huge, meaning the velocity isn't clamped. |
| dt:[number](https://create.roblox.com/docs/luau/numbers)? The rate at which the smoothing operation should be applied. If left nil, the current engine delta time will be used. |

Returns

The new value and new velocity calculated from the smoothing operation.

Smoothly interpolates a value towards a target, simulating a critically damped spring. Returns a tuple with (newValue, newVelocity). newVelocity needs to be fed to the next call of SmoothDamp to ensure smooth results. Supports Datatype.number, [Vector2](https://create.roblox.com/docs/reference/engine/datatypes/Vector2), [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3), and [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/RunService
---
RunService

Service responsible for all runtime activity and progression of time.

## Summary

Properties

Methods

| BindToAnimation(function: (number) -> (),frequency: [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency),priority: [number](https://create.roblox.com/docs/luau/numbers)):[RBXScriptConnection](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptConnection) |
|---|
| BindToAnimationParallel(function: (number) -> (),frequency: [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency),priority: [number](https://create.roblox.com/docs/luau/numbers)):[RBXScriptConnection](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptConnection) |
| BindToRenderStep(name: [string](https://create.roblox.com/docs/luau/strings),priority: [number](https://create.roblox.com/docs/luau/numbers),function: [function](https://create.roblox.com/docs/luau/functions)):() |
| BindToSimulation(function: (number) -> (),frequency: [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency),priority: [number](https://create.roblox.com/docs/luau/numbers)):[RBXScriptConnection](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptConnection) |
| BindToSimulationParallel(function: (number) -> (),frequency: [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency),priority: [number](https://create.roblox.com/docs/luau/numbers)):[RBXScriptConnection](https://create.roblox.com/docs/reference/engine/datatypes/RBXScriptConnection) |
| GetPredictionStatus(context: [Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance)):[Enum.PredictionStatus](https://create.roblox.com/docs/reference/engine/enums/PredictionStatus) |
| |
| |
| |
| |
| |
| |
| |
| Pause():() |
| Reset():() |
| Run():() |
| SetPredictionMode(context: [Instance](https://create.roblox.com/docs/reference/engine/datatypes/Instance),mode: [Enum.PredictionMode](https://create.roblox.com/docs/reference/engine/enums/PredictionMode)):() |
| Stop():() |
| UnbindFromRenderStep(name: [string](https://create.roblox.com/docs/luau/strings)):() |

Inherited Members

RunService contains methods and events for time management as well as for managing the context in which an experience or script is running. Methods like [IsClient()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsClient), [IsServer()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsServer), and [IsStudio()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsStudio) can help you determine under what context code is running. These methods are useful for [ModuleScripts](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) that may be required by both client and server scripts. Furthermore, [IsStudio()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsStudio) can be used to add special behaviors for in‑Studio testing.

RunService also houses events that allow your code to adhere to the engine's frame‑by‑frame loop, such as [PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender), [PreAnimation](https://create.roblox.com/docs/reference/engine/classes/RunService#PreAnimation), [PreSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PreSimulation), [PostSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PostSimulation), and [Heartbeat](https://create.roblox.com/docs/reference/engine/classes/RunService#Heartbeat). Selecting the proper event to use for any case is important, so you should read [Task Scheduler](https://create.roblox.com/docs/performance-optimization/microprofiler/task-scheduler) to make an informed decision.

##### Context Test Results

| Environment | [IsStudio](https://create.roblox.com/docs/reference/engine/classes/RunService#IsStudio) | [IsClient](https://create.roblox.com/docs/reference/engine/classes/RunService#IsClient) | [IsServer](https://create.roblox.com/docs/reference/engine/classes/RunService#IsServer) | [IsEdit](https://create.roblox.com/docs/reference/engine/classes/RunService#IsEdit) | [IsRunning](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunning) | [IsRunMode](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunMode) |
|---|---|---|---|---|---|---|
| Live (Client) | false | true | false | | true | false |
| Live (Server) | false | false | true | | true | false |
| Edit | true | true | true | true | false | false |
| Collaborative Edit | true | true | false | true | false | false |
| Run Mode | true | false | true | | true | true |
| Play Mode (Client) | true | true | false | | true | false |
| Play Mode (Server) | true | false | true | | true | false |
| Team Test (Client) | true | true | false | | true | false |
| Team Test (Server) | true | false | true | | true | false |
| Luau Execution | false | false | true | | false | false |

API Reference

Properties

Methods

BindToAnimation

Binds a custom function to be called at a fixed frequency before Animators update when fixed simulation is enabled, or immediately before BindToSimulation callbacks otherwise.

Parameters

| function:(number) -> () The function to call. This function will be passed one parameter called deltaTime, which shows the elapsed time since the callback's previous invocation. |
|---|
| frequency:[Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) Default Value: Hz60 Optional [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) value indicating the frequency at which to call the bound function. Defaults to [Enum.StepFrequency.Hz60](https://create.roblox.com/docs/reference/engine/enums/StepFrequency#Hz60). |
| priority:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 2000 Optional priority of the binding as an integer; it determines the order in which bound functions are called within a simulation step. Lower numbers are called first. If two bindings have the same priority, the order between them is unspecified. Defaults to 2000. |

BindToAnimation() binds a custom function to be called at a fixed frequency which is independent of the frame rate. When [Workspace.UseFixedSimulation](https://create.roblox.com/docs/reference/engine/classes/Workspace#UseFixedSimulation) is enabled, these functions are invoked before Animators update, making this the fixed-frequency counterpart to [PreAnimation](https://create.roblox.com/docs/reference/engine/classes/RunService#PreAnimation). When fixed simulation is disabled, they instead run immediately before [BindToSimulation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToSimulation) callbacks, so no pre-animation ordering should be assumed. In the server authority model, bound functions will also get called when the client needs to resimulate.

Like [BindToSimulation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToSimulation), the bound function is meant for physics controllers and prediction, so an error will trigger if you read or write from unsynchronized properties or call an unsynchronized method. This error is meant to help guide you in writing a pure, synchronized simulation.

To synchronize inaccessible properties, you should store the relevant data in [attributes](https://create.roblox.com/docs/studio/properties#instance-attributes) and update the relevant property in [PostSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PostSimulation) or [RenderStepped](https://create.roblox.com/docs/reference/engine/classes/RunService#RenderStepped) by reading from attributes. This will leverage attribute synchronization to keep the property fully synchronized through the rollback mechanism.

BindToAnimationParallel

Binds an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor)-scoped function to run in parallel at a fixed frequency after serial [BindToAnimation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToAnimation) callbacks.

Parameters

| function:(number) -> () The function to call. This function receives a deltaTime parameter containing the elapsed time since its previous invocation. |
|---|
| frequency:[Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) Default Value: Hz60 Optional [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) value indicating how often to call the bound function. Defaults to [Enum.StepFrequency.Hz60](https://create.roblox.com/docs/reference/engine/enums/StepFrequency#Hz60). |
| priority:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 2000 Optional binding priority. Lower numbers run first within the same [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) VM. Defaults to 2000. |

BindToAnimationParallel() is the parallel counterpart to [BindToAnimation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToAnimation). The calling script must be a descendant of an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor). A [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) may also register the callback when its current instantiation was required by a script associated with an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor). Each fixed animation phase runs its serial bindings first, then runs due parallel bindings concurrently across [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) VMs; priority orders callbacks within one VM but does not define an order between different VMs.

The callback has the same simulation restrictions as [BindToAnimation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToAnimation). Calling [task.synchronize()](https://create.roblox.com/docs/reference/engine/libraries/task#synchronize) resumes the callback in serial execution within the same fixed-step phase. A later [task.synchronize()](https://create.roblox.com/docs/reference/engine/libraries/task#synchronize) returns it to parallel execution. The engine finishes these continuations before advancing beyond the phase.

BindToRenderStep

Given a string name of a function and a priority, this method binds the function to [RunService.PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender).

Parameters

| name:[string](https://create.roblox.com/docs/luau/strings) Label for the binding which can be used with [Unbind](https://create.roblox.com/docs/reference/engine/classes/RunService#Unbind) if the binding is no longer needed. |
|---|
| priority:[number](https://create.roblox.com/docs/luau/numbers) Priority of the binding as an integer; it determines when during the render step to call the custom function. The lower this number, the sooner the custom function will be called. If two bindings have the same priority, the engine will randomly pick one to run first. |
| function:[function](https://create.roblox.com/docs/luau/functions) The custom function being bound. |

Returns
()

The BindToRenderStep() function binds a custom function to be called at a specific time during the render step. There are three main arguments: name, priority, and what function to call.

As it is linked to the client's rendering process, BindToRenderStep() can only be called on the client.

##### Name

The name parameter is a label for the binding and can be used with [RunService:UnbindFromRenderStep()](https://create.roblox.com/docs/reference/engine/classes/RunService#UnbindFromRenderStep) if the binding is no longer needed.

```luau
local RunService = game:GetService("RunService")

local function functionToBind() end

-- Bind the function above to the binding named "tempBinding"
RunService:BindToRenderStep("tempBinding", 1, functionToBind)
-- Unbind the function bound to "tempBinding"
RunService:UnbindFromRenderStep("tempBinding")
```

##### Priority

The priority of the binding is an integer; it determines when during the render step to call the custom function. The lower this number, the sooner the custom function will be called. If two bindings have the same priority, the engine will randomly pick one to run first. The default control scripts run with these specific priorities:

- Player Input: 100
- Camera Controls: 200 For convenience; the [Enum.RenderPriority](https://create.roblox.com/docs/reference/engine/enums/RenderPriority) enum can be used to determine the integer value to set a binding. For example, to make a binding right before the default camera update, simply subtract 1 from the camera priority level.

When using [Enum.RenderPriority](https://create.roblox.com/docs/reference/engine/enums/RenderPriority), remember to use .Value at the end of the desired enum. [RunService:BindToRenderStep()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToRenderStep) will not work if just the enum is used on its own.

```luau
local RunService = game:GetService("RunService")

local function beforeCamera(delta)
	-- Code in here will run before the default camera script
end

RunService:BindToRenderStep("Before camera", Enum.RenderPriority.Camera.Value - 1, beforeCamera)
```

##### Custom Function and Delta Time

The last argument (function) is the custom function to call. This function will be passed one parameter called deltaTime which shows how much time passed between the beginning of the previous render step and the beginning of the current render step.

All rendering updates will wait until the code in the render step finishes. Make sure that any code called by BindToRenderStep() runs quickly and efficiently; if code takes too long, the experience visuals will be choppy.

Code Samples

Frame Moving in Circle

This code sample moves a GuiObject in a circle within its parent object using RunService's BindToRenderStep. It defines a parametric equation in a function to help with positioning the GuiObject.

To try this code out, put a ScreenGui in the StarterGui. Inside the ScreenGui, insert a Frame with a LocalScript. Paste this code into the LocalScript, then play the game. Watch the Frame travel counterclockwise within.

```luau
local RunService = game:GetService("RunService")

-- How fast the frame ought to move
local SPEED = 2

local frame = script.Parent
frame.AnchorPoint = Vector2.new(0.5, 0.5)

-- A simple parametric equation of a circle
-- centered at (0.5, 0.5) with radius (0.5)
local function circle(t)
	return 0.5 + math.cos(t) * 0.5, 0.5 + math.sin(t) * 0.5
end

-- Keep track of the current time
local currentTime = 0
local function onRenderStep(deltaTime)
	-- Update the current time
	currentTime = currentTime + deltaTime * SPEED
	-- ...and the frame's position
	local x, y = circle(currentTime)
	frame.Position = UDim2.fromScale(x, y)
end

-- This is just a visual effect, so use the "Last" priority
RunService:BindToRenderStep("FrameCircle", Enum.RenderPriority.Last.Value, onRenderStep)
--RunService.RenderStepped:Connect(onRenderStep) -- Also works, but not recommended
```

RunService Custom Function

This example shows how to bind a simple function to the render step. All this function does is print how much time passed between the last render step and the current one. Note that this code will need to be in a LocalScript to run.

```luau
local RunService = game:GetService("RunService")

local function checkDelta(deltaTime)
	print("Time since last render step:", deltaTime)
end

RunService:BindToRenderStep("Check delta", Enum.RenderPriority.First.Value, checkDelta)
```

Bind and Unbind a Function

This example uses the RunService to bind and unbind a function named printHello. First, we bind the function to the RenderStep so that fires every *step*. Then, after we wait 5 seconds (wait(5)), we unbind the function.

```luau
local RunService = game:GetService("RunService")

-- Step 1: Declare the function and a name
local NAME = "Print Hello"
local function printHello()
	print("Hello")
end

-- Step 2: Bind the function
RunService:BindToRenderStep(NAME, Enum.RenderPriority.First.Value, printHello)

-- Step 3: Unbind the function
RunService:UnbindFromRenderStep(NAME)
```

BindToSimulation

Binds a custom function to be called at a fixed frequency which is independent of the frame rate.

Parameters

| function:(number) -> () The function to call. This function will be passed one parameter called deltaTime which shows how much time passed between the beginning of the previous simulation step and the beginning of the current simulation step. |
|---|
| frequency:[Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) Default Value: Hz60 Optional [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) value indicating the frequency at which to call the bound function. Defaults to [Enum.StepFrequency.Hz60](https://create.roblox.com/docs/reference/engine/enums/StepFrequency#Hz60). |
| priority:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 2000 Optional priority of the binding as an integer; it determines the order in which bound functions are called within a simulation step. Lower numbers are called first. If two bindings have the same priority, the order between them is unspecified. Defaults to 2000. |

BindToSimulation() binds a custom function to be called at a fixed frequency which is independent of the frame rate. In the server authority model, bound functions will also get called when the client needs to resimulate. This method is only available when [Workspace.UseFixedSimulation](https://create.roblox.com/docs/reference/engine/classes/Workspace#UseFixedSimulation) is enabled.

Note that since the bound function is meant for physics controllers and prediction, an error will trigger if you read or write from unsynchronized properties or call an unsynchronized method. This error is meant to help guide you in writing a pure, synchronized simulation.

To synchronize inaccessible properties, you should store the relevant data in [attributes](https://create.roblox.com/docs/studio/properties#instance-attributes) and update the relevant property in [PostSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PostSimulation) or [RenderStepped](https://create.roblox.com/docs/reference/engine/classes/RunService#RenderStepped) by reading from attributes. This will leverage attribute synchronization to keep the property fully synchronized through the rollback mechanism.

Code Samples

Synchronizing a Part's Color Property

```luau
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local somePart:BasePart = Workspace:WaitForChild("Part")

RunService:BindToSimulation(function(deltaTime: number)
	local syncdColor = Color3.fromHSV(math.fmod(time(), 1.0), 1.0, 1.0)
	somePart:SetAttribute("SyncdColor", syncdColor)
end)

RunService.RenderStepped:Connect(function(deltaTime: number)
	local syncdColor = somePart:GetAttribute("SyncdColor")
	somePart.Color = syncdColor
end)
```

BindToSimulationParallel

Parameters

| function:(number) -> () The function to call. This function receives a deltaTime parameter containing the elapsed time since its previous invocation. |
|---|
| frequency:[Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) Default Value: Hz60 Optional [Enum.StepFrequency](https://create.roblox.com/docs/reference/engine/enums/StepFrequency) value indicating how often to call the bound function. Defaults to [Enum.StepFrequency.Hz60](https://create.roblox.com/docs/reference/engine/enums/StepFrequency#Hz60). |
| priority:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 2000 Optional binding priority. Lower numbers run first within the same [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) VM. Defaults to 2000. |

BindToSimulationParallel() is the parallel counterpart to [BindToSimulation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToSimulation). The calling script must be a descendant of an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor). A [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) may also register the callback when its current instantiation was required by a script associated with an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor). Each fixed simulation phase runs its serial bindings first, then runs due parallel bindings concurrently across [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) VMs; priority orders callbacks within one VM but does not define an order between different VMs.

The callback has the same restrictions on unsynchronized properties and methods as [BindToSimulation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToSimulation). Calling [task.synchronize()](https://create.roblox.com/docs/reference/engine/libraries/task#synchronize) resumes the callback in serial execution within the same fixed-step phase. A later [task.desynchronize()](https://create.roblox.com/docs/reference/engine/libraries/task#desynchronize) returns it to parallel execution. The engine finishes these continuations before advancing beyond the phase.

GetPredictionStatus

Checks the [Enum.PredictionStatus](https://create.roblox.com/docs/reference/engine/enums/PredictionStatus) of a specific context instance, useful for debugging scripts affecting multiple instances where some might be predicted and others might not.

Clients can use this method to check the [Enum.PredictionStatus](https://create.roblox.com/docs/reference/engine/enums/PredictionStatus) of a specific context instance, useful for debugging scripts affecting multiple instances (vehicle controllers, custom physics, etc.) where some might be predicted and others might not. This method is also useful for debugging and observing the effects of [Enum.PredictionMode.Automatic](https://create.roblox.com/docs/reference/engine/enums/PredictionMode#Automatic) prediction mode.

IsEdit

Returns whether the current environment is in Edit mode.

Returns

Whether the current environment is in "edit" mode.

This method returns whether the current environment is in "edit" mode, for example in Studio when the experience is not running.

IsEdit() will return the inverse of [IsRunning()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunning), except when the simulation has been paused, in which case both methods will return false.

IsResimulating

Returns whether the client is currently in a resimulation step after a misprediction in the server authority model.

RunService:IsResimulating():[boolean](https://create.roblox.com/docs/luau/booleans)

Returns

Whether the engine is currently resimulating.

Returns true if the engine is currently replaying simulation steps after detecting a misprediction in the server authority model; returns false otherwise. When the server's authoritative state diverges from the client's predicted state, the client rolls back and rapidly resimulates all affected steps within a single frame. During that resimulation pass, [BindToSimulation()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToSimulation) callbacks and property-changed signals fire again for each replayed step, which can cause unwanted side effects such as duplicate sound playback or redundant network requests.

IsRunMode

Returns whether a Run playtest has been initiated in Studio.

Returns

Whether a Run playtest has been initiated in Studio.

This method returns whether a Run playtest has been initiated in Studio. It will continue to return true if the simulation has been paused using the Pause button; however, once it has been stopped using the Stop button, it will revert to returning false. Note that Studio only enters "run" mode when a Run playtest (without the user's player character) is initiated. Also note that this method will return false if the simulation was started using [RunService:Run()](https://create.roblox.com/docs/reference/engine/classes/RunService#Run).

IsRunning

Returns whether the experience is currently running.

Returns

Whether the experience is currently running.

Returns whether the experience is currently running. IsRunning() will always return the inverse of [IsEdit()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsEdit) except when the simulation has been paused, in which case both methods will return false.

IsServer

Returns whether the current environment is running on the server.

Returns

Whether the current environment is running on the server.

IsStudio

Returns whether the current environment is running in Studio.

Returns

Whether the current environment is running in Studio.

This method returns whether the current environment is running in Studio. It can be used to wrap code that should only execute when testing in Studio.

Pause

Pauses the experience's simulation if it is running, suspending physics and scripts.

RunService:Pause():()

Returns
()

This method pauses the experience's simulation if it is running, suspending physics and scripts. When the simulation is paused, [IsRunning()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunning) will return false.

Run

Runs the game's simulation, running physics and scripts.

RunService:Run():()

Returns
()

This method runs the experience's simulation (physics and scripts). When the simulation is running, [IsRunning()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunning) will return true. However, [IsRunMode()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunMode) will only return true if the simulation was started using the Run button in Studio.

Stop

Stops the experience's simulation if it is running.

RunService:Stop():()

Returns
()

This method stops the experience's simulation if it is running. When the simulation is stopped, [IsRunning()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsRunning) will return false and [IsEdit()](https://create.roblox.com/docs/reference/engine/classes/RunService#IsEdit) will return true.

In contrast to the Stop button in Studio, calling this method will not restore the experience to the state it was in prior to the simulation being run. This means any changes made to the experience by the physics simulation and scripts will persist after the simulation has ended.

UnbindFromRenderStep

RunService:UnbindFromRenderStep(name:[string](https://create.roblox.com/docs/luau/strings)):()

Parameters

| name:[string](https://create.roblox.com/docs/luau/strings) The name of the function being unbound. |
|---|

Returns
()

Given a name of a function sent to [BindToRenderStep()](https://create.roblox.com/docs/reference/engine/classes/RunService#BindToRenderStep), this method will unbind the function from being called during [PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender). This is used to unbind bound functions once they are no longer needed, or when they no longer need to fire every step.

If there is no bound function by the given name, this method takes no action and continues without raising an error.

Events

Heartbeat

Fires once per frame at the end of the frame, with the real time elapsed since the previous frame.

Parameters

| deltaTime:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that has elapsed since the previous frame. |
|---|

The Heartbeat event fires every frame, after the physics simulation has completed. The deltaTime argument indicates the time that has elapsed since the previous frame.

This event is when most scripts run. It occurs at the end of each frame and it's also when any waiting scripts are executed, such as those scheduled with the [task](https://create.roblox.com/docs/reference/engine/libraries/task) library. Heartbeat is commonly used for periodic tasks, such as updating core game systems like health regeneration.

Following this step, the engine sends property updates and events to the server or clients which are later received as part of the [replication](https://create.roblox.com/docs/projects/client-server#replication) receive step.

Misprediction

In the server authority model, fires during prediction when the engine detects that the client has diverged from the server's authoritative state. Intended for plugin-based debugging.

Parameters

| time:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) from the start of simulation at which the client's predicted state first diverged from the server's authoritative state. |
|---|
| instances:[{any}](https://create.roblox.com/docs/luau/tables#arrays) An array of tables, each describing an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) that was mispredicted. See below for the structure of each entry. |
| stats:[Dictionary](https://create.roblox.com/docs/luau/tables#dictionaries) A dictionary of statistics about the misprediction. See below for the structure. |

With server authority enabled, the Misprediction event fires when a received server state differs from the predicted state.

Use this event to build debugging tools that inspect misprediction data programmatically. For example, a plugin could listen for this event and track which instances are frequently mispredicting, what properties are diverging, and by how much.

##### Instances Array

Each entry in the instances array is a table with the following structure:

| Field | Type | Description |
|---|---|---|
| Instance | Instance | The instance that was mispredicted. |
| Properties | dictionary? | Properties that were mispredicted. Each key is a property name mapping to a table with the client's Predicted and owner's/server's Authoritative values as captured on the step when the client first mispredicted the owner's value. Only present if there are property mismatches. |
| Attributes | dictionary? | Attributes that were mispredicted. Each key is a property name mapping to a table with the client's Predicted and owner's/server's Authoritative values as captured on the step when the client first mispredicted the owner's value. Only present if there are attribute mismatches. |

##### Stats Dictionary

The stats dictionary contains the following fields:

| Field | Type | Description |
|---|---|---|
| ResimulationTime | number | The time spent during resimulation (or the amount of time rolled back). |

##### Code Sample

Code Samples

Misprediction

```luau
local RunService = game:GetService("RunService")

RunService.Misprediction:Connect(function(time, instances, stats)
	print(`Misprediction at t={time}, resim={stats.ResimulationTime}s`)

	for _, entry in instances do
		print(`  Instance: {entry.Instance:GetFullName()}`)

		if entry.Properties then
			for name, values in entry.Properties do
                                    print(`    Property '{name}': predicted={values.Predicted},
      authoritative={values.Authoritative}`)
			end
		end

		if entry.Attributes then
			for name, values in entry.Attributes do
                                    print(`    Attribute '{name}': predicted={values.Predicted},
      authoritative={values.Authoritative}`)
			end
		end
	end
end)
```

PostSimulation

Fires after the physics simulation step completes, with the simulated time that step advanced.

Parameters

| deltaTimeSim:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that the current frame has stepped the physics simulation, not accounting for physics throttling. |
|---|

The PostSimulation event fires after the physics simulation step completes. The deltaTimeSim argument indicates the time that the current frame has stepped the physics simulation, not accounting for physics throttling. This may deviate from the actual time between frames in Studio edit mode or when framerate is very low.

This event is useful for making final adjustments to the outcome of the simulation. Following this phase, the engine triggers the [Heartbeat](https://create.roblox.com/docs/reference/engine/classes/RunService#Heartbeat) event.

PreAnimation

Fires every frame, prior to the physics simulation but after rendering.

Parameters

| deltaTimeSim:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that the current frame has stepped animations. |
|---|

The PreAnimation event fires every frame, prior to the physics simulation but after rendering. The deltaTimeSim argument indicates the time that the current frame has stepped animations.

This event is useful for modifying animation objects, such as adjusting their speed or priority. Once the PreAnimation event is complete, the engine proceeds to run these animations, updating the joint transforms which will later be used to update objects during the physics simulation.

After animations are stepped, the engine triggers the [PreSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PreSimulation) event.

PreRender

Fires every frame, prior to the frame being rendered.

Parameters

| deltaTimeRender:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that has elapsed since the previous frame. |
|---|

The PreRender event (replacement for [RenderStepped](https://create.roblox.com/docs/reference/engine/classes/RunService#RenderStepped)) fires every frame, prior to the frame being rendered. The deltaTimeRender argument indicates the time that has elapsed since the previous frame.

This event allows you to run code and update the world before it's drawn on a player's screen. This is useful for last‑minute adjustments such as changing object positions, updating animations, or preparing visual effects, but it should be used sparingly as the engine cannot start to render the frame until code running in this event has finished executing.

As PreRender is client-side, it can only be used in a [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript), in a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) required by a [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript), or in a [Script](https://create.roblox.com/docs/reference/engine/classes/Script) with [RunContext](https://create.roblox.com/docs/reference/engine/classes/BaseScript#RunContext) set to [Enum.RunContext.Client](https://create.roblox.com/docs/reference/engine/enums/RunContext#Client).

PreSimulation

Fires every frame, prior to the physics simulation.

Parameters

| deltaTimeSim:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that the current frame will step the physics simulation, not accounting for physics throttling. |
|---|

The PreSimulation event (replacement for [Stepped](https://create.roblox.com/docs/reference/engine/classes/RunService#Stepped)) fires every frame, prior to the physics simulation. The deltaTimeSim argument indicates the time that the current frame will step the physics simulation, not accounting for physics throttling. This may deviate from the actual time between frames in Studio edit mode or when framerate is very low.

This event is useful for adjusting properties like velocity or forces just before they're applied as part of the simulation. The simulation then runs, potentially multiple times, as the physics solver runs at a higher frequency than other engine systems. Once this is complete, the [PostSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PostSimulation) event is fired.

RenderStepped

Fires every frame, prior to the frame being rendered.

Parameters

| deltaTime:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that has elapsed since the previous frame. |
|---|

Fires every frame, prior to the frame being rendered.

##### Migration Note

This event has been superseded by [PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender) which should be used for new work.

Rollback

In the server authority model, this fires after rolling back the predicted state due to a misprediction, but before resimulation begins.

Parameters

| time:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that we are rolling back to. |
|---|

When server authority is enabled, the Rollback event fires after the engine detects a misprediction and rolls back all eligible state (properties, attributes, and related physics and animation state), but before the engine resimulates the rolled-back steps.

Use this event to update state in your place that wouldn't otherwise be rolled back after a misprediction. For example, if you maintain gameplay state that can't be stored in a property or attribute with simulation access, you can listen for this event, compare the rolled-back-to step against your farthest-reached step, and rewind your custom state accordingly.

Code Samples

Rollback

```luau
local RunService = game:GetService("RunService")

local stateHistory = {} -- your custom state tracked per fixed step

RunService.Rollback:Connect(function(time)
	-- Discard any custom state newer than the rolled-back-to step
	-- and restore the state at that step before resimulation begins
	for step, _ in stateHistory do
		if step > time then
			stateHistory[step] = nil
		end
	end
end)
```

Stepped

Fires every frame, prior to the physics simulation.

Parameters

| time:[number](https://create.roblox.com/docs/luau/numbers) The duration (in seconds) that [RunService](https://create.roblox.com/docs/reference/engine/classes/RunService) has been running for. |
|---|
| deltaTime:[number](https://create.roblox.com/docs/luau/numbers) The time (in seconds) that has elapsed since the previous frame. |

Fires every frame, prior to the physics simulation.

##### Migration Note

This event has been superseded by [PreSimulation](https://create.roblox.com/docs/reference/engine/classes/RunService#PreSimulation) which should be used for new work.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/libraries/task [curl]
---
-
-
-
- task | Documentation - Roblox Creator Hub
-
-
-
-
- .web-blox-css-mui-rfnosa{box-sizing:border-box;-webkit-flex-direction:row;-ms-flex-direction:row;flex-direction:row;}.web-blox-css-mui-1h2q8ec{display:-webkit-inline-box;display:-webkit-inline-flex;display:-ms-inline-flexbox;display:inline-flex;-webkit-align-items:center;-webkit-box-align:center;-ms-flex-align:center;align-items:center;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;position:relative;box-sizing:border-box;-webkit-tap-highlight-color:transparent;background-color:transparent;outline:0;border:0;margin:0;border-radius:0;padding:0;cursor:pointer;-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;vertical-align:middle;-moz-appearance:none;-webkit-appearance:none;-webkit-text-decoration:none;text-decoration:none;color:inherit;text-align:center;-webkit-flex:0 0 auto;-ms-flex:0 0 auto;flex:0 0 auto;font-size:1.5rem;padding:8px;border-radius:50%;overflow:visible;color:#F9F9F9;-webkit-transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;color:#E5E5E6;}.web-blox-css-mui-1h2q8ec::-moz-focus-inner{border-style:none;}.web-blox-css-mui-1h2q8ec.Mui-disabled{pointer-events:none;cursor:default;}@media print{.web-blox-css-mui-1h2q8ec{-webkit-print-color-adjust:exact;color-adjust:exact;}}.web-blox-css-mui-1h2q8ec:hover{background-color:rgba(249, 249, 249, 0.08);}@media (hover: none){.web-blox-css-mui-1h2q8ec:hover{background-color:transparent;}}.web-blox-css-mui-1h2q8ec:hover{background-color:rgba(229, 229, 230, 0.08);}@media (hover: none){.web-blox-css-mui-1h2q8ec:hover{background-color:transparent;}}.web-blox-css-mui-1h2q8ec.Mui-disabled{background-color:transparent;color:#A1A2A5;}.web-blox-css-mui-12kqpzp{-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;width:1em;height:1em;display:inline-block;fill:currentColor;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;-webkit-transition:fill 200ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:fill 200ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;font-size:1.5rem;font-size:20px;}.web-blox-css-mui-1de74pe{margin:0;font:inherit;color:inherit;}.web-blox-css-mui-1d3bbye{box-sizing:border-box;display:-webkit-box;display:-webkit-flex;display:-ms-flexbox;display:flex;-webkit-box-flex-wrap:wrap;-webkit-flex-wrap:wrap;-ms-flex-wrap:wrap;flex-wrap:wrap;width:100%;-webkit-flex-direction:row;-ms-flex-direction:row;flex-direction:row;}.web-blox-css-mui-15czyba{display:-webkit-inline-box;display:-webkit-inline-flex;display:-ms-inline-flexbox;display:inline-flex;-webkit-align-items:center;-webkit-box-align:center;-ms-flex-align:center;align-items:center;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;position:relative;box-sizing:border-box;-webkit-tap-highlight-color:transparent;background-color:transparent;outline:0;border:0;margin:0;border-radius:0;padding:0;cursor:pointer;-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;vertical-align:middle;-moz-appearance:none;-webkit-appearance:none;-webkit-text-decoration:none;text-decoration:none;color:inherit;text-align:center;-webkit-flex:0 0 auto;-ms-flex:0 0 auto;flex:0 0 auto;font-size:1.5rem;padding:8px;border-radius:50%;overflow:visible;color:#F9F9F9;-webkit-transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;color:#1446FF;padding:5px;font-size:1.125rem;}.web-blox-css-mui-15czyba::-moz-focus-inner{border-style:none;}.web-blox-css-mui-15czyba.Mui-disabled{pointer-events:none;cursor:default;}@media print{.web-blox-css-mui-15czyba{-webkit-print-color-adjust:exact;color-adjust:exact;}}.web-blox-css-mui-15czyba:hover{background-color:rgba(249, 249, 249, 0.08);}@media (hover: none){.web-blox-css-mui-15czyba:hover{background-color:transparent;}}.web-blox-css-mui-15czyba:hover{background-color:rgba(20, 70, 255, 0.08);}@media (hover: none){.web-blox-css-mui-15czyba:hover{background-color:transparent;}}.web-blox-css-mui-15czyba.Mui-disabled{background-color:transparent;color:#A1A2A5;}.web-blox-css-mui-t2tbpp{margin:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;border-width:0;border-style:solid;border-color:#313339;border-bottom-width:thin;}.web-blox-css-mui-171y8j2-Typography-body2{display:table;width:100%;border-collapse:collapse;border-spacing:0;}.web-blox-css-mui-171y8j2-Typography-body2 caption{font-family:'Builder Sans',Helvetica,Arial,san-serif;font-weight:400;font-style:normal;font-size:14px;line-height:140%;padding:16px;color:#BBBCBE;text-align:left;caption-side:bottom;}.web-blox-css-mui-1xnox0e{display:table-row-group;}.web-blox-css-mui-1yxg7hz{color:inherit;display:table-row;vertical-align:middle;outline:0;}.web-blox-css-mui-1yxg7hz.MuiTableRow-hover:hover{background-color:rgba(255, 255, 255, 0.08);}.web-blox-css-mui-1yxg7hz.Mui-selected{background-color:rgba(20, 70, 255, 0.16);}.web-blox-css-mui-1yxg7hz.Mui-selected:hover{background-color:rgba(20, 70, 255, 0.24);}.web-blox-css-mui-494ca7-Typography-body2{font-family:'Builder Sans',Helvetica,Arial,san-serif;font-weight:400;font-style:normal;font-size:14px;line-height:140%;display:table-cell;vertical-align:inherit;border-bottom:1px solid rgba(15, 16, 18, 1);text-align:left;padding:16px;color:#FFFFFF;}.web-blox-css-mui-1hl50pr-Typography-body1{margin:0;font-family:'Builder Sans',Helvetica,Arial,san-serif;font-weight:400;font-style:normal;font-size:16px;line-height:140%;color:#1446FF;-webkit-text-decoration:none;text-decoration:none;}.web-blox-css-mui-1hl50pr-Typography-body1:hover{-webkit-text-decoration:underline;text-decoration:underline;}.web-blox-css-mui-czl1cb{margin:0;font:inherit;color:#1446FF;-webkit-text-decoration:none;text-decoration:none;}.web-blox-css-mui-czl1cb:hover{-webkit-text-decoration:underline;text-decoration:underline;}.web-blox-css-mui-c4sutr{height:auto;overflow:visible;-webkit-transition:height 300ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:height 300ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;}.web-blox-css-mui-hboir5{display:-webkit-box;display:-webkit-flex;display:-ms-flexbox;display:flex;width:100%;}.web-blox-css-mui-8atqhb{width:100%;}.web-blox-css-mui-172z67l{display:-webkit-inline-box;display:-webkit-inline-flex;display:-ms-inline-flexbox;display:inline-flex;-webkit-align-items:center;-webkit-box-align:center;-ms-flex-align:center;align-items:center;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;position:relative;box-sizing:border-box;-webkit-tap-highlight-color:transparent;background-color:transparent;outline:0;border:0;margin:0;border-radius:0;padding:0;cursor:pointer;-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;vertical-align:middle;-moz-appearance:none;-webkit-appearance:none;-webkit-text-decoration:none;text-decoration:none;color:inherit;text-align:center;-webkit-flex:0 0 auto;-ms-flex:0 0 auto;flex:0 0 auto;font-size:1.5rem;padding:8px;border-radius:50%;overflow:visible;color:#F9F9F9;-webkit-transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;padding:5px;font-size:1.125rem;}.web-blox-css-mui-172z67l::-moz-focus-inner{border-style:none;}.web-blox-css-mui-172z67l.Mui-disabled{pointer-events:none;cursor:default;}@media print{.web-blox-css-mui-172z67l{-webkit-print-color-adjust:exact;color-adjust:exact;}}.web-blox-css-mui-172z67l:hover{background-color:rgba(249, 249, 249, 0.08);}@media (hover: none){.web-blox-css-mui-172z67l:hover{background-color:transparent;}}.web-blox-css-mui-172z67l.Mui-disabled{background-color:transparent;color:#A1A2A5;}.web-blox-css-mui-3re4kf{box-sizing:border-box;margin:0;-webkit-flex-direction:row;-ms-flex-direction:row;flex-direction:row;-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}@media (min-width:361px){.web-blox-css-mui-3re4kf{-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}}@media (min-width:601px){.web-blox-css-mui-3re4kf{-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}}@media (min-width:1141px){.web-blox-css-mui-3re4kf{-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}}@media (min-width:1521px){.web-blox-css-mui-3re4kf{-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}}@media (min-width:1921px){.web-blox-css-mui-3re4kf{-webkit-flex-basis:auto;-ms-flex-preferred-size:auto;flex-basis:auto;-webkit-box-flex:0;-webkit-flex-grow:0;-ms-flex-positive:0;flex-grow:0;-webkit-flex-shrink:0;-ms-flex-negative:0;flex-shrink:0;max-width:none;width:auto;}}.web-blox-css-mui-ubaz4r-Typography-button{display:-webkit-inline-box;display:-webkit-inline-flex;display:-ms-inline-flexbox;display:inline-flex;-webkit-align-items:center;-webkit-box-align:center;-ms-flex-align:center;align-items:center;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;position:relative;box-sizing:border-box;-webkit-tap-highlight-color:transparent;background-color:transparent;outline:0;border:0;margin:0;border-radius:0;padding:0;cursor:pointer;-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;vertical-align:middle;-moz-appearance:none;-webkit-appearance:none;-webkit-text-decoration:none;text-decoration:none;color:inherit;font-family:'Builder Sans',Helvetica,Arial,san-serif;font-weight:700;font-style:normal;font-size:0.8125rem;line-height:100%;text-transform:uppercase;min-width:64px;padding:4px 5px;border-radius:4px;-webkit-transition:background-color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,box-shadow 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,border-color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:background-color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,box-shadow 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,border-color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms,color 250ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;color:#1446FF;}.web-blox-css-mui-ubaz4r-Typography-button::-moz-focus-inner{border-style:none;}.web-blox-css-mui-ubaz4r-Typography-button.Mui-disabled{pointer-events:none;cursor:default;}@media print{.web-blox-css-mui-ubaz4r-Typography-button{-webkit-print-color-adjust:exact;color-adjust:exact;}}.web-blox-css-mui-ubaz4r-Typography-button:hover{-webkit-text-decoration:none;text-decoration:none;background-color:rgba(20, 70, 255, 0.08);}@media (hover: none){.web-blox-css-mui-ubaz4r-Typography-button:hover{background-color:transparent;}}.web-blox-css-mui-ubaz4r-Typography-button.Mui-disabled{color:#A1A2A5;}.web-blox-css-mui-1cn3yto{box-sizing:border-box;display:-webkit-box;display:-webkit-flex;display:-ms-flexbox;display:flex;-webkit-box-flex-wrap:wrap;-webkit-flex-wrap:wrap;-ms-flex-wrap:wrap;flex-wrap:wrap;width:100%;-webkit-flex-direction:row;-ms-flex-direction:row;flex-direction:row;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;}.web-blox-css-mui-1iptdx1{margin:0;font:inherit;color:inherit;-webkit-text-decoration:none;text-decoration:none;color:inherit;}.web-blox-css-mui-1iptdx1:hover{-webkit-text-decoration:underline;text-decoration:underline;}.web-blox-css-mui-1wvw7k1{display:-webkit-inline-box;display:-webkit-inline-flex;display:-ms-inline-flexbox;display:inline-flex;-webkit-align-items:center;-webkit-box-align:center;-ms-flex-align:center;align-items:center;-webkit-box-pack:center;-ms-flex-pack:center;-webkit-justify-content:center;justify-content:center;position:relative;box-sizing:border-box;-webkit-tap-highlight-color:transparent;background-color:transparent;outline:0;border:0;margin:0;border-radius:0;padding:0;cursor:pointer;-webkit-user-select:none;-moz-user-select:none;-ms-user-select:none;user-select:none;vertical-align:middle;-moz-appearance:none;-webkit-appearance:none;-webkit-text-decoration:none;text-decoration:none;color:inherit;text-align:center;-webkit-flex:0 0 auto;-ms-flex:0 0 auto;flex:0 0 auto;font-size:1.5rem;padding:8px;border-radius:50%;overflow:visible;color:#F9F9F9;-webkit-transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;transition:background-color 150ms cubic-bezier(0.4, 0, 0.2, 1) 0ms;}.web-blox-css-mui-1wvw7k1::-moz-focus-inner{border-style:none;}.web-blox-css-mui-1wvw7k1.Mui-disabled{pointer-events:none;cursor:default;}@media print{.web-blox-css-mui-1wvw7k1{-webkit-print-color-adjust:exact;color-adjust:exact;}}.web-blox-css-mui-1wvw7k1:hover{background-color:r

... [OUTPUT TRUNCATED - 677,273 chars omitted out of 727,198 total] ...

abel.LogoutProgress":"Logout in progress","Label.MenuContent":"Menu content","Label.OpenMenu":"Open menu","Heading.SecondChance":"Learn this rule, go back to playing right away","Description.SecondChance.Second":"You can avoid a suspension this one time because you’ve behaved responsibly in the past.","Heading.SecondChance.Details":"Avoid a suspension this one time?","Heading.RuleImportance":"Why does this matter?","Description.RuleImportance.Swearing":"Roblox is for everyone, including young kids. We use words that are respectful and welcoming for our entire community.","Heading.RuleExplanation.Swearing":"Use kind and respectful words","SubHeading.RuleExplanation.Swearing":"No swearing","Description.RuleExplanation.Swearing":"It’s never OK to use swear words. This includes using misspellings, symbols, or other methods to try to get around detection systems.","Label.RuleExplanation.Acknowledgement":"I understand this rule","Label.PageProgress":"Page progress bar","Description.RuleExplanation.Dating":"When you chat, keep it friendly and not flirty. Romantic behaviors like kissing or dating are not allowed. It’s also important that avatar clothes aren't too revealing.","Heading.RuleExplanation.Dating":"Stay in the friend zone","SubHeading.RuleExplanation.Dating":"No romance or dating","Description.RuleImportance.Dating":"Keeping chats and avatars focused on friendships helps make sure everyone feels comfortable.","Description.RuleImportance.ViolentContentAndGore":"Our community includes young kids and seeing extreme violence can be scary and upsetting for them.","Description.RuleImportance.Spam":"Spamming makes it hard to follow conversations and disrupts the fun.","Description.RuleImportance.DirectingUsersOffPlatform":"Roblox has safety protections to try to keep chats and interactions safe. Links can take you to fake websites that look just like Roblox to steal your account and items. The sites could also have pictures or videos that are inappropriate. If you trade Robux or items outside of Roblox, people can lie and not give you what they promised.","Description.RuleImportance.PII":"If a stranger figures out who you are in real life, they can try to contact you outside of Roblox. This can be dangerous because it’s hard to know online if someone is good or bad. That’s why we also never share passwords. Someone can steal your account and everything you’ve earned.","Description.RuleImportance.BullyingHarassmentDiscrimination":"To keep our community fun for everyone, we don’t use words or actions that make someone feel unsafe or uncomfortable. Roblox is for all races, ethnicities, gender identities, abilities, sexual orientations, and religions.","Description.RuleImportance.SSHAndIllegalRegulatedActivities":"Sharing content about hurting yourself or others isn’t safe. If you're having a tough time, it's important to talk to an adult that you trust. Things like sharing dangerous stunts can inspire others to try them and get seriously hurt. By not sharing this stuff, you're helping to keep yourself and everyone on Roblox safe.","Heading.RuleExplanation.ViolentContentAndGore":"Keep calm and play on","Description.RuleExplanation.ViolentContentAndGore":"It’s against the rules to show realistic violence or anything that makes it look like a person, animal or character is seriously physically or emotionally hurt.","SubHeading.RuleExplanation.ViolentContentAndGore":"No extreme violence","Heading.RuleExplanation.Spam":"Let conversations flow","SubHeading.RuleExplanation.Spam":"Spamming's against the rules","Description.RuleExplanation.Spam":"It’s never okay to keep messaging the same words over and over again.","Heading.RuleExplanation.DirectingUsersOffPlatform":"Keep it on Roblox","SubHeading.RuleExplanation.DirectingUsersOffPlatform":"No sharing links or trading off of Roblox","Description.RuleExplanation.DirectingUsersOffPlatform":"It's against the rules to share links in chat to other websites or tell people how to find your profile on other apps or social media. If someone tells you to go to another website, you shouldn't do it. Keep your conversations and gameplay on Roblox.\nIt's also not okay to buy, sell, or trade Robux or Roblox items outside of Roblox.","Heading.RuleExplanation.PII":"Guard private information","SubHeading.RuleExplanation.PII":"Don't share contact or account info","Description.RuleExplanation.PII":"To keep everyone and their accounts safe, it’s against the rules to ask for or share private information, such as:","Description.RuleExplanation.Bullets.PII":"Names, addresses, phone numbers, emails\nUsernames on other accounts \nPasswords","Heading.RuleExplanation.BullyingHarassmentDiscrimination":"Make everyone feel welcomed","SubHeading.RuleExplanation.BullyingHarassmentDiscrimination":"No bullying or discrimination","Description.RuleExplanation.BullyingHarassmentDiscrimination":"It’s never okay to say mean things to someone or about another person. This includes threatening to harm them, such as by sharing their private information or hurting them in real life. \nIt’s also against the rules to be mean to someone or exclude them because of who they are, what they believe, or where they come from.","Heading.RuleExplanation.SSHAndIllegalRegulatedActivities":"Keep minds and bodies healthy","SubHeading.RuleExplanation.SSHAndIllegalRegulatedActivities":"No dangerous or harmful behaviors","Description.RuleExplanation.SSHAndIllegalRegulatedActivities":"It’s never acceptable to create content, chat or joke about dangerous or harmful things, such as:","Description.RuleExplanation.Bullets.SSHAndIllegalRegAct":"Ways to hurt yourself or others\nDangerous physical challenges including online trends in the real world\nThings that are illegal or dangerous such as alcohol and drugs\nGambling, betting or games of chance for prizes\nInstructions for making weapons in the real world","Description.RuleExplanation.Bullets.MisusingRobloxSystems":"Pretending to be someone you’re not\nReporting users for things that didn’t happen\nLying to trick people into doing something\nTrying to get into other people’s accounts\nCreating a new Roblox account to get around rules that keep Roblox safe","Description.RuleExplanation.MisusingRobloxSystems":"It’s against the rules to cheat or lie or share ways to do that on Roblox. For example:","Description.RuleImportance.MisusingRobloxSystems":"Roblox stays fun for everyone when we all follow rules and play honestly, so that no one has an unfair advantage.","Heading.RuleExplanation.MisusingRobloxSystems":"Play fairly and honestly","SubHeading.RuleExplanation.MisusingRobloxSystems":"No cheating, lying or tricking","Description.Mistake.V3":"If you think that we’ve made a mistake, you can appeal this decision.","Label.RuleAcknowledgment":"Check to confirm you understand.","Description.SecondChance.Details":"You can go back to playing now. You won’t be able to appeal this decision later.","Label.MessageToUser.AltConsequence.V2":"This account is linked to an account banned for a severe violation of our Community Standards. The violation can be appealed using the banned account.","Label.AbuseType.ChildEndangerment.V3":"Harmful Content/Behavior","Label.DecisionMethod.V2":"How we reviewed this","Label.AbuseType.DirectingUsersOffPlatform.V2":"Directing Users Off-Platform","Label.Sublabel.UGCDuplicate":"Duplicate Content","Label.Sublabel.UGCMiscategorization":"Miscategorization","Label.Sublabel.UGCSpam":"Spam","Label.MessageToUser.AltConsequence.V3":"This account is linked to an account (@{account}) banned for a severe violation of our Community Standards. Only the banned account can appeal that violation. \n\nIf the two accounts shouldn't be linked to each other, send an appeal using this account from Violations \u0026 Appeals.","Heading.ReactivationNotice":"Get back to playing","Description.ReactivationNotice":"Select ‘Continue’ to review our rules and you can play right after that.","Label.Sublabel.ExperienceSpam":"Publishing Spam","Label.RuleBreakingAddsUp":"Rule-breaking adds up","Heading.RuleExplanation.RealLifeEvents":"Be considerate of real-life events","SubHeading.RuleExplanation.RealLifeEvents":"No recreating or making fun of upsetting moments","Description.RuleExplanation.RealLifeEvents":"It’s against the rules to be disrespectful about specific moments that happened in the real world. This includes recreating or making fun of events or the people in them, especially when they’re sad or scary for a lot of people.\nThis includes:","Description.RuleExplanation.Bullets.RealLifeEvents":"Violence that hurt many people or caused a lot of damage\nTerrible accidents or natural disasters such as earthquakes, hurricanes, and tornadoes\nShocking crimes in the news\nReal-life events where groups of people are treated cruelly or unfairly","Description.RuleImportance.RealLifeEvents":"For someone who went through these things, seeing them recreated or joked about can be very upsetting.","Label.LoadingImage":"Loading image","Label.Sublabel.EconomicOpportunity":"Economic Opportunity","Label.Sublabel.AdvertisingIllegalKitchenKnives":"Regulated Goods - Kitchen Knives","Label.Sublabel.AdvertisingIllegalCosmetics":"Regulated Goods - Cosmetics","Label.Sublabel.AdvertisingIllegalOtcPharmaceuticals":"Regulated Goods - OTC Pharmaceuticals","Label.Sublabel.AdvertisingIllegalMedicalDevices":"Regulated Goods - Medical Devices","Label.Sublabel.AdvertisingIllegalOther":"Regulated Goods - Other","Label.Sublabel.AdvertisingEconomicOpportunityNetworking":"Economic Opportunity - Networking and Job Search","Label.Sublabel.AdvertisingFinancialServicesTeens":"Financial Services - Teens","Label.Sublabel.AdvertisingFinancialServicesAdults":"Financial Services - Adults","Label.Sublabel.AdvertisingFinancialServicesOther":"Financial Services - Other","Label.Sublabel.AdvertisingEntertainmentFilmTvYoungTeens":"Entertainment Film/TV - Young Teens","Label.Sublabel.AdvertisingEntertainmentFilmTvTeens":"Entertainment Film/TV - Teens","Label.Sublabel.AdvertisingEntertainmentFilmTvAdult":"Entertainment Film/TV - Adult","Label.Sublabel.AdvertisingEntertainmentGamingYoungTeens":"Entertainment Gaming - Young Teens","Label.Sublabel.AdvertisingEntertainmentGamingTeens":"Entertainment Gaming - Teens","Label.Sublabel.AdvertisingEntertainmentGamingAdult":"Entertainment Gaming - Adult","Label.Sublabel.AdvertisingToysHobbyAndLearningTeens":"Toys, Hobby, Learning - Teens","Label.Sublabel.AdvertisingToysHobbyAndLearningAdults":"Toys, Hobby, Learning - Adults","Label.Sublabel.AdvertisingToysHobbyAndLearningOther":"Toys, Hobby, Learning - Other","Label.Sublabel.AdvertisingFoodAndBeverageFoodAndBeverages":"Food and Beverage - Other","Label.Sublabel.AdvertisingFoodAndBeverageHfssFoods":"Food and Beverage - HFSS","Label.Sublabel.AdvertisingClothingUndergarmentsRestricted":"Clothing Undergarments/Swimwear - Restricted","Label.Sublabel.AdvertisingClothingUndergarmentsSports":"Undergarments/Swimwear - Sports","Label.Sublabel.AdvertisingTravelAndEvents":"Travel and Events","Label.Sublabel.AdvertisingOnlineServicesSocialCommerce":"Online Services - Social Commerce","Label.Sublabel.AdvertisingOnlineServicesLiveAi":"Online Services - Live AI","Label.Sublabel.AdvertisingDirectingOffPlatformPermittedUrls":"Directing Users Off Platform - Permitted","Label.Sublabel.AdvertisingDirectingOffPlatformGeneral":"Directing Users Off Platform","Description.LinkedAccounts":"Consequences are based on your behavior across all linked accounts.","Label.Sublabel.TextScrubbed":"inappropriate experience name or description","Label.Sublabel.TextScrubbed.Note":"Your experience name or experience description was found to be inappropriate. Both have been changed to a placeholder. You can create a new name and description in Creator Hub or Studio.","Action.LogOut":"Log out","Description.AppealViaSupport":"To appeal this decision, {link}contact support.{linkEnd}","Label.Sublabel.Emissive":"Emissive","Heading.SuspendedThirtyDays":"Suspended for 30 days","Label.Sublabel.ContentMaturityOffByOneBucket":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Label.Sublabel.ContentMaturityOffByMoreThanOneBucket":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Label.Sublabel.ContentMaturityMissingDescriptor":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Label.Sublabel.ContentMaturityMissingModeratePlusDescriptor":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Label.Sublabel.ContentMaturityMissingSensitiveDescriptor":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Label.Sublabel.ContentMaturityMissingUnplayableDescriptor":"Inaccurate Maturity \u0026 Compliance Questionnaire submission","Description.SuspendedUntil":"You're suspended until {date} at {time}.","Heading.Why":"Why?","Heading.RecentlyChecked":"What we checked recently","Label.AbuseType.SexualContent.Kids":"Adult content","Label.AbuseType.SexualContent.Note.Kids":"We found words or pictures that are not okay for kids. Things like naked photos or romance.","Label.AbuseType.SharingPII.Kids":"Sharing private information","Label.AbuseType.SharingPII.Note.Kids":"We found things like a real name, phone number, or photos of real people.","Label.AbuseType.Bullying.Kids":"Bullying","Label.AbuseType.Bullying.Note.Kids":"We found hurtful words in your activity.","Heading.RuleExplanation.Bullying.Kids":"Treat people with respect","Description.RuleExplanation.Bullets.Bullying.Kids":"Be kind — no picking on people. \nNo threats to hurt anyone. \nProtect people's private information.","Heading.RuleImportance.Kids":"Why this matters","Description.RuleImportance.Bullying.Kids":"Being mean hurts other players. Kindness keeps Roblox fun for everyone.","Heading.WhatNext":"What happens next","Description.Foreshadow.Kids":"If you break more rules, you may be suspended for longer. Or banned.","Heading.RuleExplanation.SharingPII.Kids":"Keep your info private","Description.RuleExplanation.SharingPII.Kids":"Don't share:","Description.RuleExplanation.Bullets.SharingPII.Kids":"Passwords\nReal names, addresses, phone numbers, or emails\nUsernames for other accounts\nPhotos of people","Description.RuleImportance.Bullets.SharingPII.Kids":"It can be hard to know who to trust online.\nStrangers can use your info to find you.\nSharing passwords lets people steal your account or your Robux.","Heading.RuleExplanation.SexualContent.Kids":"Keep it friendly","Description.RuleExplanation.Bullets.SexualContent.Kids":"We stay friends on Roblox.\nWe don't flirt, kiss, or date.\nOur avatars wear clothes that don’t show too much.","Description.RuleImportance.SexualContent.Kids":"Friendly chats and avatars make Roblox fun for everyone.","Description.Mistake.Kids":"Did we make a mistake? You can appeal.","Description.WarningDescription.Kids":"You broke a rule. You may get suspended if this goes on.","Description.BannedDescription.Kids":"You can’t use this account any more.","Action.Pending":"Pending","Action.ViewAppealGuidelines":"View appeal guidelines and disclosures","Description.RuleExpl.Asset.ViolentContent":"We don't allow assets that show extreme or realistic violence, including:","Description.RuleExpl.Blt.Asset.ViolentContent":"Real-world depictions of injuries, blood, or gore\nGraphic violence, gore, or death\nAbuse or torture of people, animals, or fantasy creatures","Description.RuleExpl.Asset.OffPlatform":"We don't allow content that sends people away from Roblox, like:","Description.RuleExpl.Blt.Asset.OffPlatform":"Links to other websites\nQR codes or barcodes\nThings that look like a barcode, like TV static patterns","Description.RuleExpl.Asset.PII":"We don't allow content that shares or asks for personal details, like:","Description.RuleExpl.Blt.Asset.PII":"Real names, addresses, phone numbers, or emails\nUsernames on other apps or platforms\nPasswords\nPhotos of people","Description.RuleExpl.Asset.Dating":"We don't allow assets that are romantic or sexual, including:","Description.RuleExpl.Blt.Asset.Dating":"Nudity or partial nudity\nClothes or accessories that are too revealing\nAvatar bodies that are sexually suggestive","Description.RuleExpl.Asset.SSHAndIllegalRegAct":"We don't allow assets that show or promote harmful or illegal things, like:","Description.RuleExpl.Blt.Asset.SSHAndIllegalRegAct":"Drugs, alcohol, tobacco, or vaping\nDiet pills or steroids\nInstructions for making weapons or explosives\nRealistic modern firearms (other than in-game items)\nUnplayable gambling imagery when prohibited locally","ViewStandard.RuleExpl.Asset":"View our Community Standards","Label.AbuseType.AgeInappropriateMetadata":"Age Inappropriate Metadata","Label.MessageToUser.AltConsequence.Reset":"This account is linked to an account (reset to @{account}) banned for a severe violation of our Community Standards. Only the banned account can appeal that violation. \n\nIf the two accounts shouldn't be linked to each other, send an appeal using this account from Violations \u0026 Appeals.","Description.WalletInformation":"You can access your Wallet from the top-right menu.","Label.MyWallet":"My Wallet","Label.AbuseType.CheatAndExploits.V2":"Cheating"},{"Title.Ban1Day":"Banned for 1 Day","Title.Ban3Day":"Banned for 3 Days","Title.Ban7Day":"Banned for 7 Days","Title.Ban14Day":"Banned for 14 Days","Title.Delete":"Account Deleted","Messages.ReviewedTitle":"Reviewed","Title.Warn":"Warning","Title.Ban6Months":"Banned for 6 Months","Title.Ban1Year":"Banned for 1 Year","Foreshadow.General":"If you violate the Community Standards again, your account may be suspended in the future. ","Foreshadow.1Day":"If you violate the Community Standards again, your account may be suspended for at least 1 day.","Foreshadow.3Day":"If you violate the Community Standards again, your account may be suspended for at least 3 days.","Foreshadow.7Day":"If you violate the Community Standards again, your account may be suspended for at least 7 days.","Foreshadow.Ban":"If you violate the Community Standards again, your account may be permanently banned from Roblox.","Foreshadow.Title":"CAUTION","Title.Ban2Day":"Banned for 2 Days","Title.Ban3Hour":"Banned for 3 Hours","Title.Ban6Hour":"Banned for 6 Hours","Title.Ban12Hour":"Banned for 12 Hours","Title.Ban1Hour":"Banned for 1 Hour","Label.Violation":"Violation","Title.Terminate":"Account Terminated","Title.Ban60Day":"Banned for 60 Days"},{"Description.SupportOther":"Appeal something not shown","Label.ReportAndAppeals":"Violations \u0026 Appeals","Label.TypeRemoved":"{type} removed","Label.TypeRestored":"{type} restored","Label.ItemStatus.SeeDetails":"See details","Label.ItemStatus.InReview":"Review in progress","Label.ItemStatus.ReviewComplete":"Review Complete","Label.ItemStatus.WindowClosed":"Appeal window closed","Label.Details":"Details","Label.AssetName":"Asset Name","Label.UploadTime":"Upload Time","Label.Violation":"Violation","Action.RequestAppeal":"Request Appeal","Label.RequestAppealPlaceholder":"Additional info (optional)","Label.RoboloxCommunityStandards":"Roblox Community Standards","Label.AppealRequested":"Appeal received","Description.AppealRequested":"We have received your appeal request. Thanks for bringing this to our attention. We'll follow up with an update soon.","Label.AppealDenied":"Appeal denied","Description.AppealDenied":"We have reviewed your appeal. This activity is still in violation of Roblox Community Standards.","Label.AppealAccepted":"Appeal accepted","Description.AppealAccepted":"We have reviewed your appeal. This activity is not in violation of Roblox Community Standards. Any consequence related to this activity is reversed.","Label.TimeAgo":"{time} ago","Label.Time.Short.min":"m","Label.Time.Short.hour":"h","Label.Time.Short.day":"d","Label.Type.Image":"Image","Label.Type.Audio":"Audio","Label.TypeLower.Audio":"audio","Label.TypeLower.Image":"image","Label.IDArg":"ID: {id}","Label.AssetId":"Asset ID","Label.AppealByDate":"You can appeal by {date}","Description.AppealsNotFound":"Appeals information not found","Description.ContentRemovalDescription2":"View past violations and manage your appeals. All content and behavior must adhere to the {link}Roblox Community Standards{linkEnd}.","Description.RequestAppealReview2":"Reviews are based on {link}Roblox Community Standards{linkEnd}","Description.SupportLinkFallback2":"If you would like to appeal something not shown here please visit {link}Support{linkEnd}","Description.ItemRemovalDescription3":"This {type} was removed because it goes against {link}Roblox Community Standards{linkEnd}.","Description.AppealDeniedWithAdjustment":"We have reviewed your appeal. This activity is still in violation of Roblox Community Standards. However, we’ve updated the violation category.","Label.Type.Mesh":"Mesh","Label.TypeLower.Mesh":"mesh","Label.Type.Model":"Model","Label.TypeLower.Model":"model","Label.Type.AvatarAccessory":"Avatar Accessory","Label.TypeLower.AvatarAccessory":"avatar accessory","Label.TypeLower.Experience":"experience","Label.Type.Experience":"Experience","Description.LearnMore":"Learn more about appeals {link}here{linkEnd}.","Label.AdditionalInfoSubmitted":"Additional info submitted","Description.MaxAppealsHit":"You've reached the maximum number of appeals. You may no longer appeal this {assetType}.","Label.AppealSubmitted":"Appeal submitted","Label.AdditionalInfoSubmitted2":"Your appeal comment: {style}\"{userMsg}\"{styleEnd}.","Label.Type.Plugin":"Plugin","Label.TypeLower.Plugin":"plugin","Label.Type.Bundle":"Bundle","Label.TypeLower.Bundle":"bundle","Label.BundleId":"Bundle ID","Label.BundleName":"Bundle Name","Label.LookId":"Shared Avatar ID","Label.LookName":"Shared Avatar Name","Label.Type.Look":"Shared Avatar","Label.TypeLower.Look":"shared avatar","Label.Type.Voice":"Voice Chat","Label.TypeLower.Voice":"voice chat","Label.AudioStartTime":"Audio start time","Label.AccessoryName":"Accessory Name","Label.AccessoryId":"Accessory ID","Label.PlaceId":"Place ID","Label.Reason":"Reason","Label.TypePlural.Asset":"assets","Label.TypePlural.Audio":"audios","Label.TypePlural.Avatar":"avatars","Label.TypePlural.AvatarAccessory":"avatar accessories","Label.TypePlural.Bundle":"bundles","Label.TypePlural.Chat":"text chats","Label.TypePlural.CommerceProduct":"commerce products","Label.TypePlural.Experience":"experiences","Label.TypePlural.Image":"images","Label.TypePlural.Look":"shared avatars","Label.TypePlural.Mesh":"meshes","Label.TypePlural.Model":"models","Label.TypePlural.Plugin":"plugins","Label.TypePlural.Voice":"voice chats","Description.LearnMore.V2":"Learn more and review disclosures about your appeal {link}here{linkEnd}.","Label.Type.Video":"Video","Label.TypeLower.Video":"video","Label.TypePlural.Video":"videos","Action.OK":"OK","Label.Type.Screenshot":"Screenshot","Label.TypeLower.Screenshot":"screenshot","Label.TypePlural.Screenshot":"screenshots","Label.TypeLower.Behavior":"behavior","Label.ViolativeUsername":"Violative Username","Label.ViolativeDisplayName":"Violative Display Name","Label.Type.AttributeUsernameAndDisplayNameLower":"username and display name","Label.Type.AttributeUsernameAndDisplayName":"Username and Display Name","Label.ContentMaturity":"Content Maturity Questionnaire Submission","Label.Type.ContentMaturity":"Experience","Label.TypeLower.ContentMaturity":"experience","Label.TypeLower.AltAccount":"alt account","Action.SendAppeal":"Send appeal","Label.TypeLower.UserProfile":"user profile","Label.Type.UserProfile":"User profile","Heading.AppealUnavailable":"Appeal unavailable","Description.IssueClosed":"We closed this issue because you decided to learn one of our rules to avoid a suspension.","Label.ImmersiveBrandedAdPlacementId":"Integrated Ad Placement ID","Label.ImmersiveBrandedAd":"Integrated Ad","Label.TypeLower.ImmersiveBrandedAd":"integrated ad","Label.PlaceName":"Place Name","Label.ViolativeExperienceName":"Violative Experience Name","Label.ViolativeExperienceDescription":"Violative Experience Description","Label.AccessoryDescription":"Accessory Description","Label.Type.AvatarAccessoryText":"Avatar Accessory Name and Description","Label.TypeLower.AvatarAccessoryText":"avatar accessory name and description","Label.TypePlural.AvatarAccessoryText":"avatar accessory names and descriptions","Label.BundleDescription":"Bundle Description","Label.Type.BundleText":"Bundle Name and Description","Label.TypeLower.BundleText":"bundle name and description","Label.TypePlural.BundleText":"bundle names and descriptions","Label.LookDescription":"Shared Avatar Description","Label.Type.LookText":"Shared Avatar Name and Description","Label.TypeLower.LookText":"shared avatar name and description","Label.TypePlural.LookText":"shared avatar names and descriptions","Label.Type.Game":"Game","Label.TypeLower.Game":"game","Label.TypePlural.Game":"Games","Label.ViolationInactive":"Violation resolved","Header.ViolationInactive":"Violation resolved","Description.ViolationInactive":"We closed this issue because no further action is needed.","Description":"More details about this violation aren’t available.","Description.DetailsUnavailable":"More details about this violation aren’t available.","Label.TypeBrokeRules.Generic":"Your behavior broke the rules","Label.Beta":"Beta","Label.AppealMessageCharacterCount":"{current}/{max} characters","Description.AppealRequiresIdv":"You need to verify your identity to appeal this decision. If you've verified your ID already, we may use that.","Description.AppealIneligible":"You're no longer eligible to appeal this decision. Please verify your identity and try again.","Heading.VerifyIdentityToAppeal":"Let's verify your identity so you can send an appeal","Description.VerifyIdentityToAppeal":"This helps us determine whether this account should be linked to the banned account.","Action.AskForReview":"Ask for review","Description.AskForReview":"You're confirming that you've fixed this issue. We'll review this {contentType} again.","Description.FixByDate":"Fix the issue in Studio by {date}, then come back and ask for review.","Label.MomentDescription":"Moment Description","Description.AskForReviewFallback":"You're confirming that you've fixed this issue. We'll review this again."},{"Action.Accept":"Accept","Action.Cancel":"Cancel","Action.OK":"OK","Action.Submit":"Submit","Birthdaypicker.Label.Date":"Date","Label.April":"April","Label.August":"August","Label.December":"December","Label.February":"February","Label.January":"January","Label.July":"July","Label.June":"June","Label.March":"March","Label.May":"May","Label.November":"November","Label.October":"October","Label.September":"September","Label.Previous":"Previous","Label.Next":"Next","Action.Continue":"Continue","Label.Month":"Month","Label.Day":"Day","Label.Year":"Year","Action.Back":"Back","Action.No":"No","Action.Confirm":"Confirm","Action.Agree":"Agree","Action.Yes":"Yes","Label.CurrentPage":"Page {currentPage}","Action.Allow":"Allow","Action.Save":"Save","Action.Select":"Select","Action.Delete":"Delete","Action.Apply":"Apply","Action.Close":"Close","Action.Next":"Next","Action.Open":"Open","Action.Remove":"Remove","Action.Stop":"Stop","Action.Discard":"Discard","Label.UnsavedChanges":"Unsaved Changes","Description.UnsavedChange":"You have unsaved changes. Do you want to proceed?","Action.Disable":"Disable","Action.Enable":"Enable","Action.AcceptAll":"Accept All","Action.IgnoreAll":"Ignore All","Label.Week":"Week","Label.Summary":"Summary","Label.Name":"Name","Action.Collapse":"Collapse","Action.Show":"Show","Action.Decline":"Decline","Action.DeclineAll":"Decline All","Action.Distribute":"Distribute","Label.JanuaryAbbreviated":"Jan","Label.FebruaryAbbreviated":"Feb","Label.MarchAbbreviated":"Mar","Label.AprilAbbreviated":"Apr","Label.AugustAbbreviated":"Aug","Label.SeptemberAbbreviated":"Sept","Label.OctoberAbbreviated":"Oct","Label.NovemberAbbreviated":"Nov","Label.DecemberAbbreviated":"Dec","Action.SeeAll":"See All","Action.SeeMore":"See More","Action.SeeLess":"See Less","Action.Search":"Search","Action.BuyRobux":"Buy Robux","Action.Done":"Done","Action.Refresh":"Refresh","Action.SwitchAccount":"Switch Account","Action.GotIt":"Got It","Action.Approve":"Approve","Action.Deny":"Deny","Label.SelectTheTime":"Select the time"},{"Label.AssetId":"Asset ID","Label.AssetName":"Asset name","Label.ReviewDate":"Review date","Label.Details":"Details","Action.UserAgree":"I agree to {startLink}Terms of Use{endLink}","Label.ReactivationDate":"Reactivation date","Description.Reactivate":"You will be eligible to reactivate your account on {dateStart}date{dateEnd}.","Action.RequestAppeal":"Request appeal","Heading.AccountIssue":"There was an issue with your account","Description.ResolveIssue":"To resolve issues with your account, please visit {startLink}Roblox.com{endLink} and follow the support instructions.","Action.GoToRoblox":"Go to Roblox.com","Title.Delete":"Account terminated","Action.Logout":"Logout","Action.ReactivateAccount":"Reactivate my account","Description.SelectFixNeeded":"{boldStart}Fix needed.{boldEnd} This game has an issue and will be removed from Select on {date}.","Heading.GameHasIssue":"This game has an issue","Description.AvoidSelectRemoval":"{boldStart}Avoid removal from Select.{boldEnd} Fix by {date}.","Label.ContentReviewed":"Content we reviewed"}],"breadcrumbs":[{"label":"Learn","path":"/"},{"label":"Engine API","path":"/en-us/reference/engine"}],"urlBasePath":"/","pageMaxWidth":1280,"localeInfo":{"locale":"en-US","nativeName":"English"}},"__N_SSG":true},"page":"/[[...slugs]]","query":{"slugs":["en-us","reference","engine","libraries","task"]},"buildId":"PIhSyJfI-HYKdn9Q3ZN3X","assetPrefix":"https://assets.create.roblox.com/docs/774be26093884901a2cbd6a558c0f2ad63af0d9e","isFallback":false,"isExperimentalCompile":false,"dynamicIds":[53050],"gsp":true,"scriptLoader":[]}


---
# SOURCE: https://create.roblox.com/docs/reference/engine/globals/LuaGlobals
---
Luau globals

A list of functions and variables that are native to Luau.

## Summary

Functions

| assert(value: Variant,errorMessage: [string](https://create.roblox.com/docs/luau/strings)):Variant |
|---|
| collectgarbage(operation: [string](https://create.roblox.com/docs/luau/strings)):Variant |
| error(message: Variant,level: [number](https://create.roblox.com/docs/luau/numbers)):() |
| |
| getfenv(stack: Variant):[table](https://create.roblox.com/docs/luau/tables) |
| getmetatable(t: Variant):Variant |
| |
| loadstring(contents: [string](https://create.roblox.com/docs/luau/strings),chunkname: [string](https://create.roblox.com/docs/luau/strings)):Variant |
| |
| next(t: [table](https://create.roblox.com/docs/luau/tables),lastKey: Variant):Variant,Variant |
| |
| |
| print(params: [Tuple](https://create.roblox.com/docs/luau/tuples)):() |
| rawequal(v1: Variant,v2: Variant):[boolean](https://create.roblox.com/docs/luau/booleans) |
| rawget(t: [table](https://create.roblox.com/docs/luau/tables),index: Variant):Variant |
| |
| rawset(t: [table](https://create.roblox.com/docs/luau/tables),index: Variant,value: Variant):[table](https://create.roblox.com/docs/luau/tables) |
| require(module: [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) \| [string](https://create.roblox.com/docs/luau/strings) \| [number](https://create.roblox.com/docs/luau/numbers)):Variant |
| select(index: Variant,args: [Tuple](https://create.roblox.com/docs/luau/tuples)):[Tuple](https://create.roblox.com/docs/luau/tuples) |
| setfenv(f: Variant,fenv: [table](https://create.roblox.com/docs/luau/tables)):Variant |
| setmetatable(t: [table](https://create.roblox.com/docs/luau/tables),newMeta: Variant):[table](https://create.roblox.com/docs/luau/tables) |
| tonumber(arg: Variant,base: [number](https://create.roblox.com/docs/luau/numbers)):Variant |
| |
| type(v: Variant):[string](https://create.roblox.com/docs/luau/strings) |
| unpack(list: [table](https://create.roblox.com/docs/luau/tables),i: [number](https://create.roblox.com/docs/luau/numbers),j: [number](https://create.roblox.com/docs/luau/numbers)):Variant |
| |

Properties

The following is a list of functions and variables that are native to Luau. These functions can be used in a standard installation of both [Luau](https://luau.org) and [Lua 5.1.4](https://www.lua.org/manual/5.1/), though there are some differences in how some of these work on Roblox.

API Reference

Functions

assert

Throws an error if the provided value resolves to false or nil.

assert(

value:Variant, errorMessage:[string](https://create.roblox.com/docs/luau/strings)

):Variant

Parameters

| value:Variant The value that will be asserted against. |
|---|
| errorMessage:[string](https://create.roblox.com/docs/luau/strings) Default Value: assertion failed! The text that will be shown in the error if the assertion fails. |

Returns
Variant

All values originally passed to assert if the assertion succeeds.

Throws an error if the provided value is false or nil. If the assertion passes, it returns all values passed to it.

Code Samples

##### Assert

Demonstrates the assert global.

error

Halts thread execution and throws an error.

error(

):()

Parameters

| message:Variant The error message to display. |
|---|
| level:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 1 The level of information that should be printed. Defaults to 1. |

Returns
()

Terminates the last protected function called and outputs message as an error message. If the function containing the error is not called in a protected function such as pcall(), then the script which called the function will terminate. The error function itself never returns and acts like a script error.

The level argument specifies how to get the error position. With level 1 (the default), the error position is where the error function was called. Level 2 points the error to where the function that called error was called; and so on. Passing a level 0 avoids the addition of error position information to the message.

Code Samples

##### Error

Demonstrates the error global.

gcinfo

Returns the total memory heap size in kilobytes.

Returns

The total memory heap size in kilobytes.

Returns the total memory heap size in kilobytes. The number reflects the current heap consumption from the operating system perspective, which fluctuates over time as garbage collector frees objects.

Code Samples

##### Gcinfo

Demonstrates the gcinfo global.

getmetatable

Returns the metatable of the given value.

getmetatable(t:Variant):Variant

Parameters

| t:Variant The value to fetch the metatable of. |
|---|

Returns
Variant

The metatable of t, the value of the __metatable metamethod if set, or nil if no metatable exists.

Returns the metatable of the given value t if it has one, otherwise returns nil. If t does have a metatable, and the __metatable metamethod is set, it returns that value instead.

t can be a value of any type, not only a table, and this function doesn't error when t isn't a table. However, it doesn't always return nil for non-table values. Strings and many Roblox types, such as [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance), have locked metatables, so this function returns the string "The metatable is locked" for them. To check whether a value uses a specific metatable, compare the result directly, such as getmetatable(value) == MyClass.

Code Samples

##### Getmetatable

Demonstrates the getmetatable global.

ipairs

Returns an iterator function and the table for use in a for loop.

Parameters

| t:[{any}](https://create.roblox.com/docs/luau/tables#arrays) A table whose elements are to be iterated over. |
|---|

Returns

An iterator function that returns the next index-value pair on each call.

The table t passed as the invariant state.

The initial control value 0.

Returns three values: an iterator function, the table t and the number 0. Each time the iterator function is called, it returns the next numerical index-value pair in the table. When used in a generic for-loop, the return values can be used to iterate over each numerical index in the table:

Code Samples

##### Ipairs

Demonstrates the ipairs global.

loadstring

Returns the provided code as a function that can be executed.

Parameters

| contents:[string](https://create.roblox.com/docs/luau/strings) The specified string to be loaded as Luau code. |
|---|
| chunkname:[string](https://create.roblox.com/docs/luau/strings) An optional chunk name for error messages and debug information. If unspecified, Luau uses the contents string. |

Returns
Variant

The compiled function on success, or nil followed by an error message string on failure.

Loads Luau code from a string and returns it as a function.

Unlike standard Lua 5.1, Roblox's Luau cannot load the compiled bytecode using loadstring().

loadstring() is disabled by default. For guidance around enabling it, see [ServerScriptService](https://create.roblox.com/docs/reference/engine/classes/ServerScriptService).

WARNING: This method disables certain Luau optimizations on the returned function. Extreme caution should be taken when using [loadstring()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#loadstring); if your intention is to allow users to run code in your experience, make sure to protect the returned function's environment by using [getfenv()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#getfenv) and [setfenv()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#setfenv).

Code Samples

Loadstring

Demonstrates the loadstring global.

```luau
-- LoadStringEnabled must be turned on in ServerScriptService
local compiled, errorMessage = loadstring("return 1 + 2")

if compiled then
	print(compiled()) --> 3
else
	print("Failed to load:", errorMessage)
end

-- Invalid code returns nil followed by an error message
local broken, syntaxError = loadstring("return +")
print(broken, syntaxError) --> nil  <the syntax error>
```

newproxy

Creates a blank userdata, with the option for it to have a metatable.

Parameters

| addMetatable:[boolean](https://create.roblox.com/docs/luau/booleans) Default Value: false Whether to attach an empty metatable to the new userdata. |
|---|

Returns

A new blank userdata, with an empty metatable attached if addMetatable is true.

Creates a blank zero-size userdata with the option for it to have a metatable. If addMetatable is true, an empty metatable is created and assigned to the userdata; you can then retrieve it with [getmetatable()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#getmetatable) and populate it with metamethods. If addMetatable is false or omitted, the userdata has no metatable and only serves as a unique identity token.

Unlike host-created userdata (Roblox instances), a newproxy-created userdata always reports "userdata" from both [type()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#type) and typeof(); setting a __type metamethod on it does not change the typeof() result.

Code Samples

##### Newproxy

Demonstrates the newproxy global.

next

An iterator function for use in for loops.

next(

):Variant,Variant

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) The array to be traversed. |
|---|
| lastKey:Variant Default Value: nil The last key that was previously retrieved from a call to next. |

Returns
Variant, Variant

The next key in the table, or nil if the traversal is complete.

The value associated with the returned key.

Returns the first key/value pair in the array. If a lastKey argument was specified then returns the next element in the array based on the key that provided. The order in which the indices are enumerated is not specified, even for numeric indices. To traverse a table in numeric order, use a numerical for loop or ipairs.

The behavior of next is undefined if, during the traversal, you assign any value to a non-existent field in the table. You may, however, modify existing fields. In particular, you may clear existing fields.

Code Samples

##### Next

Demonstrates the next global.

pairs

Returns an iterator function and the provided table for use in a for loop.

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) An array or dictionary table to iterate over. |
|---|

Returns

The next function as the iterator.

The table t passed as the invariant state.

The initial control value nil.

Returns an iterator function, the passed table t, and nil, so that the construction will iterate over all key/value pairs of that table when used in a generic for loop:

Code Samples

##### Pairs

Demonstrates the pairs global.

pcall

Runs the provided function and catches any error it throws, returning the function's success and its results.

Parameters

| func:[function](https://create.roblox.com/docs/luau/functions) The function to be called in protected mode. |
|---|
| args:[Tuple](https://create.roblox.com/docs/luau/tuples) The arguments to send to func when executing. |

Returns

true if func executed without errors, false otherwise.

All return values of func on success, or the error message on failure.

Calls the function func with the given arguments in protected mode. This means that any error inside func is not propagated; instead, pcall() catches the error and returns a status code. Its first result is the status code (a boolean), which is true if the call succeeds without errors. In such case, pcall() also returns all results from the call, after this first result. In case of any error, pcall() returns false plus the error message.

Code Samples

##### Pcall

Demonstrates the pcall global.

Prints all provided values to the output.

Parameters

| params:[Tuple](https://create.roblox.com/docs/luau/tuples) Any number of arguments to be outputted. |
|---|

Returns
()

Receives any number of arguments, and prints their values to the output. print is not intended for formatted output, but only as a quick way to show a value, typically for debugging. For a formatted output, use [string.format()](https://create.roblox.com/docs/reference/engine/libraries/string#format). On Roblox, print does not call tostring, but the __tostring metamethod still fires if the table has one.

Code Samples

##### Print

Demonstrates the print global.

rawequal

Returns whether v1 is equal to v2, bypassing their metamethods.

rawequal(

v1:Variant, v2:Variant

):[boolean](https://create.roblox.com/docs/luau/booleans)

Parameters

| v1:Variant The first variable to compare. |
|---|
| v2:Variant The second variable to compare. |

Returns

true if v1 and v2 are primitively equal without metamethod invocation, false otherwise.

Checks whether v1 is equal to v2 without invoking the __eq metamethod. The comparison uses primitive equality rules: values of different types are never equal; nil equals only itself; numbers and vectors are compared by value; booleans are compared by value; and all reference types (tables, functions, threads, userdata) are compared by identity (same object in memory).

This is useful when you need to compare two tables or userdata objects that have an __eq metamethod and you want to test whether they are literally the same object rather than semantically equal.

Code Samples

##### Rawequal

Demonstrates the rawequal global.

rawget

Gets the real value of table[index], bypassing any metamethods.

rawget(

):Variant

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) The table to be referenced. |
|---|
| index:Variant The index to get from t. |

Returns
Variant

The value stored at t[index], or nil if the key does not exist in the table itself.

Gets the real value of table[index] without invoking the __index metamethod. The first argument must be a table; the second can be any non-nil value. If the key does not exist in the table itself, rawget() returns nil rather than walking up the metatable chain.

This is useful for inspecting a table's own stored fields when a metatable-based lookup chain would otherwise intercept the access.

Code Samples

##### Rawget

Demonstrates the rawget global.

rawlen

Returns the length of the string or table, bypassing any metamethods.

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) The table to be referenced. |
|---|

Returns

The raw length of the table or string without metamethod invocation.

Returns the length of a table or string without invoking the __len metamethod. The argument must be a table or string; passing any other type raises an argument error. For tables, the result is equivalent to what the # operator would return before any metamethod fires; the length of the array portion as determined by the boundary search. For strings, it returns the byte count.

Code Samples

##### Rawlen

Demonstrates the rawlen global.

rawset

Sets the real value of table[index], bypassing any metamethods.

rawset(

t:[table](https://create.roblox.com/docs/luau/tables), index:Variant, value:Variant

):[table](https://create.roblox.com/docs/luau/tables)

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) The table to be referenced. |
|---|
| index:Variant The index to set in t to a specified value. Must be different from nil. |
| value:Variant The value to be set to a specified index in table t. |

Returns

The table t that was passed in, allowing chained calls.

Sets table[index] to value without invoking the __newindex metamethod. The first argument must be a table, the second is the key (must not be nil), and the third is the value to assign. Returns the table itself, which allows chained calls when building tables that have a __newindex guard.

This is the complement of [rawget()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#rawget) for write operations; use it when you need to bypass a proxy table's write interception.

Code Samples

##### Rawset

Demonstrates the rawset global.

require

Returns the value that was returned by the given ModuleScript, running it if it has not been run yet.

Returns
Variant

What the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) returned (usually a table or a function).

Runs the supplied [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) and returns what the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) returned (usually a table or a function). If the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) has not been run yet, it will be executed.

If a string path is provided instead, it is first resolved to a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) relative to the script that called [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require), mimicking the Unix-like semantics of Luau's require() expression.

Specifically, require-by-string's resolution semantics are as follows:

- Paths with the ./ prefix begin resolution at script.Parent.
- Paths with the ../ prefix begin resolution at script.Parent.Parent.
- Paths with the @self/ prefix begin resolution at script.
- Paths with the @game/ prefix begin resolution at game.
- Each non-prefix component in a given path corresponds to a child instance of the previous component. The exception to this is the .. component, which corresponds to the parent of the previous component.
- If the desired [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) is not present at the time that [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) is called, the call will fail and throw an error. In other words, require-by-string is non-blocking: it does not implicitly wait for a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) to be created.

To illustrate this, each pair of [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) expressions in the example below contains two functionally equivalent calls. Redundant parentheses have been added to clarify exactly how each path component maps onto an instance.

Once the return object is created by an initial [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) call of a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript), future [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) calls for the same [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) (on the same side of the client-server boundary) will not run the code again. Instead, a reference to the same return object created by the initial [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) call will be supplied. This behavior allows for the sharing of values across different scripts, as multiple [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) calls from different scripts will reference the same returned object. If the returned object is a table, any values stored within the table are shared and accessible by any script requiring that [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript).

As noted above, the "object sharing" behavior does not cross the client-server boundary. This means that if a [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) is accessible to both the client and server (such as by being placed in [ReplicatedStorage](https://create.roblox.com/docs/reference/engine/classes/ReplicatedStorage)) and [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) is called from both a [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) as well as a [Script](https://create.roblox.com/docs/reference/engine/classes/Script), the code in the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) will be run twice, and the [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) will receive a distinct return object from the one received by the [Script](https://create.roblox.com/docs/reference/engine/classes/Script).

Also note that if the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) the user wants to run has been uploaded to Roblox (with the instance's name being MainModule), it can be loaded by using the [require()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#require) function on the asset ID of the [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript), though only on the server.

Code Samples

Require Module Resolution

Demonstrates the require global.

```luau
-- "./" prefix is equivalent to script.Parent
require("./MySibling")
require((script.Parent).MySibling)

-- "../" prefix is equivalent to script.Parent.Parent
require("../SiblingOfMyParent")
require((script.Parent.Parent).SiblingOfMyParent)

-- "../" can be chained to go up multiple levels
require("../../SiblingOfMyGrandparent")
require((script.Parent.Parent).Parent.SiblingOfMyGrandparent)

-- "@self" prefix corresponds to the script itself
require("@self/MyChild")
require((script).MyChild)

-- "@game" prefix corresponds to the DataModel root
require("@game/ReplicatedStorage/Shared/MyModule")
require((game).ReplicatedStorage.Shared.MyModule)
```

select

Returns all arguments after the given index.

Parameters

| index:Variant The index of the argument to return all arguments after in args. If it's set to "#", the number of arguments that were passed after it is returned. |
|---|
| args:[Tuple](https://create.roblox.com/docs/luau/tuples) A tuple of arguments. |

Returns

All arguments after position index, or the count of arguments if index is "#".

Returns all arguments after argument number index. If negative, it will return from the end of the argument list.

If the index argument is set to "#", the number of arguments that were passed after it is returned.

Code Samples

##### Select

Demonstrates the select global.

setmetatable

Sets the given table's metatable.

Parameters

| t:[table](https://create.roblox.com/docs/luau/tables) The table to set the metatable of. |
|---|
| newMeta:Variant If nil, the metatable of the given table t is removed. Otherwise, the metatable to set for the given table t. |

Returns

The table t that was passed in, with its metatable now set to newMeta.

Sets the metatable for the given table t to newMeta. If newMeta is nil, the metatable of t is removed. Finally, this function returns the table t which was passed to it. If t already has a metatable whose __metatable metamethod is set, calling this on t raises an error.

Code Samples

##### Setmetatable

Demonstrates the setmetatable global.

tonumber

Returns the provided value converted to a number, or nil if impossible.

tonumber(

):Variant

Parameters

| arg:Variant The object to be converted into a number. |
|---|
| base:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 10 The numerical base to convert arg into. |

Returns
Variant

The numeric value of arg in the given base, or nil if conversion is not possible.

Attempts to convert the arg into a number with a specified base to interpret the value in. If it cannot be converted, this function returns nil.

The base may be any integer between 2 and 36, inclusive. In bases above 10, the letter 'A' (in either upper or lower case) represents 10, 'B' represents 11, and so forth, with 'Z' representing 35. In base 10 (the default), the number may have a decimal part, as well as an optional exponent part. In other bases, only unsigned integers are accepted.

If a string begins with 0x and a base is not provided, the 0x is trimmed and the base is assumed to be 16, or hexadecimal.

Code Samples

##### Tonumber

Demonstrates the tonumber global.

tostring

Returns the provided value converted to a string, or nil if impossible.

Parameters

| e:Variant The object to be converted into a string. |
|---|

Returns

A string representation of e, using the __tostring metamethod if available.

Receives an argument of any type and converts it to a string in a reasonable format. For complete control of how numbers are converted, use string.format. If the metatable of e has a __tostring metamethod, then it will be called with e as the only argument and will return the result.

Code Samples

##### Tostring

Demonstrates the tostring global.

type

Returns the basic type of the provided object.

Parameters

| v:Variant The object to return the type of. |
|---|

Returns

The basic type name of v as a string (e.g. "number", "string", "table").

Returns the type of its only argument, coded as a string. The possible results of this function are "nil" (a string, not the value nil), "number", "string", "boolean", "table", "vector", "function", "thread", "userdata", and "buffer". The buffer and vector primitives are additions from Luau, not from Lua.

Code Samples

##### Type

Demonstrates the type global.

unpack

Returns all elements from the given list as a tuple.

Parameters

| list:[table](https://create.roblox.com/docs/luau/tables) The list of elements to be unpacked. |
|---|
| i:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 1 The index of the first element to unpack. |
| j:[number](https://create.roblox.com/docs/luau/numbers) Default Value: #list The index of the last element to unpack. |

Returns
Variant

The elements list[i] through list[j] as separate return values.

Returns the elements from the given list as separate return values, equivalent to list[i], list[i+1], ..., list[j]. By default, i is 1 and j is the length of list (as defined by the # operator). If the range is empty (i > j), no values are returned. An error is raised if the requested range is too large to fit on the stack.

Code Samples

##### Unpack

Demonstrates the unpack global.

xpcall

Similar to [pcall()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#pcall) except it uses a custom error handler.

Parameters

| f:[function](https://create.roblox.com/docs/luau/functions) The function to be called in protected mode. |
|---|
| err:[function](https://create.roblox.com/docs/luau/functions) The function to be used as an error handle if xpcall catches an error. |
| args:[Tuple](https://create.roblox.com/docs/luau/tuples) Additional arguments passed to f when it is called. |

Returns

true if f executed without errors, false otherwise.

All return values of f on success, or the result of err(errorObject) on failure.

This function is similar to [pcall()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#pcall), except that you can set a new error handler.

xpcall() calls function f in protected mode, using err as the error handler, and passes a list of arguments. Any error inside f is not propagated; instead, xpcall() catches the error, calls the err function with the original error object, and returns a status code. Its first result is the status code (a boolean), which is true if the call succeeds without errors. In this case, xpcall() also returns all results from the call, after this first result. In case of any error, xpcall() returns false plus the result from err.

Unlike [pcall()](https://create.roblox.com/docs/reference/engine/globals/LuaGlobals#pcall), the err function preserves the stack trace of function f, which can be inspected using [debug.info()](https://create.roblox.com/docs/reference/engine/libraries/debug#info) or [debug.traceback()](https://create.roblox.com/docs/reference/engine/libraries/debug#traceback).

Code Samples

##### Xpcall

Demonstrates the xpcall global.

Properties

_G

A table that is shared between all scripts of the same context level.

A table that is shared between all scripts of the same context level. Any value written to _G from one script is visible to every other script at that same context level, which makes it a simple way to share state between scripts.

Note that relying on _G for cross-script communication introduces ordering dependencies and makes code harder to reason about. Prefer [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript) for shared state when possible.

Code Samples

Sharing Values With _G

Demonstrates the _G global.

```luau
-- Script A stores a value in _G
_G.mySharedValue = "hello from Script A"

-- Script B, running at the same context level, can read it
print(_G.mySharedValue) --> hello from Script A

-- Any function can read and update shared state, too
_G.counter = (_G.counter or 0) + 1
print(_G.counter) --> 1
```

_VERSION

A global variable that holds a string containing the current interpreter version.

A global variable (not a function) that holds a string containing the current interpreter version.

Code Samples

##### Reading the Interpreter Version

Demonstrates the _VERSION global.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/datatypes/Vector3
---
Vector3

Represents a 3D value with a direction and magnitude.

The [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) data type represents a vector in 3D space, typically used as a point in 3D space or the dimensions of a rectangular prism. [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) supports basic component-based arithmetic operations (sum, difference, product, and quotient) and these operations can be applied on the left or right hand side to either another [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) or a number. It also features methods for common vector operations, such as [Cross()](https://create.roblox.com/docs/reference/engine/datatypes/Vector3#Cross) and [Dot()](https://create.roblox.com/docs/reference/engine/datatypes/Vector3#Dot).

Alternatively to [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3), consider using the methods and properties of the [vector](https://create.roblox.com/docs/reference/engine/libraries/vector) library.

Some example usages of [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) are the [Position](https://create.roblox.com/docs/reference/engine/classes/BasePart#Position), [Rotation](https://create.roblox.com/docs/reference/engine/classes/BasePart#Rotation), and [Size](https://create.roblox.com/docs/reference/engine/classes/BasePart#Size) of parts.

[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) is also commonly used when constructing more complex 3D data types such as [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame). Many of these data types' methods will use a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) within their parameters, such as [CFrame:PointToObjectSpace()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#PointToObjectSpace).

API Reference

Constructors

new

Returns a new [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) from the given x, y, and z components.

Parameters

| x:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0 The x-axis component of the vector. |
|---|
| y:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0 The y-axis component of the vector. |
| z:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0 The z-axis component of the vector. |

Returns a new [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) using the given x, y, and z components.

Properties

zero

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a magnitude of 0.

This API member is a constant, and must be accessed through the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) global as opposed to an individual [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) object.

one

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on every axis.

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on every axis.

This API member is a constant, and must be accessed through the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) global as opposed to an individual [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) object.

xAxis

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the X axis.

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the X axis.

This API member is a constant, and must be accessed through the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) global as opposed to an individual [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) object.

yAxis

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the Y axis.

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the Y axis.

This API member is a constant, and must be accessed through the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) global as opposed to an individual [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) object.

zAxis

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the Z axis.

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with a value of 1 on the Z axis.

This API member is a constant, and must be accessed through the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) global as opposed to an individual [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) object.

X

The X coordinate of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3). In world space, this axis corresponds to the left-right (east-west) direction.

Y

The Y coordinate of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3). In world space, this axis corresponds to the up-down (vertical) direction.

Z

The Z coordinate of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3). In world space, this axis corresponds to the north-south (forward-back) direction.

Magnitude

The length (magnitude) of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3), computed as math.sqrt(X^2 + Y^2 + Z^2). This is useful for comparing distances or determining how far a point is from the origin.

Unit

A normalized copy of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) - one that has the same direction as the original but a magnitude of 1.

A normalized copy of the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) — one that has the same direction as the original but a magnitude of 1. This is useful when you need only the direction of a vector without its length, for example to get a movement direction regardless of speed.

If the vector has a magnitude of 0 (i.e. all components are zero), the resulting Unit vector will have NaN components. Check [Magnitude](https://create.roblox.com/docs/reference/engine/datatypes/Vector3#Magnitude) before using Unit when the vector may be zero-length.

Methods

Abs

Returns a new vector from the absolute values of the original's components.

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) whose components are the absolute values of the original's components.

Returns a new vector from the absolute values of the original's components. For example, a vector of (-2, 4, -6) returns a vector of (2, 4, 6).

Ceil

Returns a new vector from the ceiling of the original's components.

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) whose components are the ceiling (rounded up) of the original's components.

Returns a new vector from the ceiling of the original's components. For example, a vector of (-2.6, 5.1, 8.8) returns a vector of (-2, 6, 9).

Floor

Returns a new vector from the floor of the original's components.

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) whose components are the floor (rounded down) of the original's components.

Returns a new vector from the floor of the original's components. For example, a vector of (-2.6, 5.1, 8.8) returns a vector of (-3, 5, 8).

Sign

Returns a new vector from the sign (-1, 0, or 1) of the original's components.

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) whose components are the sign (-1, 0, or 1) of the original's components.

Returns a new vector from the sign (-1, 0, or 1) of the original's components. For example, a vector of (-2.6, 5.1, 0) returns a vector of (-1, 1, 0).

Cross

Returns the cross product of the two vectors.

Parameters

| other:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The other [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to compute the cross product with. |
|---|

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) perpendicular to both input vectors with magnitude equal to the area of the parallelogram they span.

Returns the cross product of this vector and other. The resulting vector is perpendicular to both input vectors and has a magnitude equal to the area of the parallelogram they span. The direction follows the right-hand rule: if you curl the fingers of your right hand from self toward other, your thumb points in the direction of the result.

The cross product is commonly used to find normals to surfaces, determine the axis of rotation between two directions, and test whether two vectors are parallel (cross product of parallel vectors is the zero vector).

Angle

Returns the angle in radians between the two vectors. If you provide an axis, it determines the sign of the angle.

Parameters

| other:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to measure the angle to. |
|---|
| axis:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) Default Value: nil An optional [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) used to determine the sign of the angle via the right-hand rule. |

Returns

The angle in radians between the two vectors; unsigned [0, pi] without an axis, or signed [-pi, pi] when an axis is provided.

Returns the angle in radians between this vector and other. The input vectors do not need to be unit vectors. Without an axis argument, the returned angle is always in the range [0, math.pi] (unsigned).

If you provide an axis [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3), the returned angle is signed: positive when the rotation from self to other follows the right-hand rule around axis, and negative otherwise. The signed result is in the range [-math.pi, math.pi]. The axis is used only to determine the sign; the plane of rotation is still defined by self and other.

Dot

Returns a scalar dot product of the two vectors.

Returns

The scalar dot product of the two vectors.

Returns the scalar dot product of this vector and other, computed as self.X * other.X + self.Y * other.Y + self.Z * other.Z.

The dot product is useful for determining the relationship between two directions: it equals the product of their magnitudes multiplied by the cosine of the angle between them. For unit vectors, a result of 1 means they point in the same direction, 0 means they are perpendicular, and -1 means they point in opposite directions.

FuzzyEq

Returns true if the difference between the squared magnitude of the two vectors is within epsilon. epsilon is scaled relative to the magnitude, rather than an absolute epsilon.

Parameters

| other:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to compare against. |
|---|
| epsilon:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0.00001 aka 1e-5 The tolerance threshold for the comparison, scaled relative to the component magnitudes. |

Returns

true if the two vectors are approximately equal within the given tolerance, false otherwise.

Returns true if the two vectors are approximately equal within the tolerance defined by epsilon. The comparison is performed per-component using a hybrid epsilon that scales relative to the magnitude of each component, making it suitable for both small and large values. The default epsilon of 0.00001 (1e-5) works well for most cases.

Lerp

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) linearly interpolated between this [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and the given goal by the given alpha.

Parameters

| goal:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The target [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to interpolate toward. |
|---|
| alpha:[number](https://create.roblox.com/docs/luau/numbers) The interpolation fraction, typically between 0 (returns self) and 1 (returns goal), but not clamped. |

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) at the interpolated position between self and goal.

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) linearly interpolated between this [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and the given goal [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by the fraction alpha. Note that alpha is not limited to the range [0, 1].

Max

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with each component as the highest among the respective components of both provided [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects.

Parameters

| vector:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to compare component-wise against. |
|---|

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) where each component is the larger of the two input vectors' corresponding components.

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with each component as the highest among the respective components of both provided [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects.

Min

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with each component as the lowest among the respective components of both provided [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects.

Parameters

| vector:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to compare component-wise against. |
|---|

Returns

A [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) where each component is the smaller of the two input vectors' corresponding components.

Returns a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) with each component as the lowest among the respective components of both provided [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects.

Math Operations

`Vector3` + `Vector3`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by adding each component of the first vector to the corresponding component of the second.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by adding each component of the first vector to the corresponding component of the second.

`Vector3` - `Vector3`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by subtracting each component of the second vector from the corresponding component of the first.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by subtracting each component of the second vector from the corresponding component of the first.

`Vector3` * `Vector3`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by multiplying each component of the first vector by the corresponding component of the second.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by multiplying each component of the first vector by the corresponding component of the second.

`Vector3` / `Vector3`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by dividing each component of the first vector by the corresponding component of the second.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by dividing each component of the first vector by the corresponding component of the second.

`Vector3` // `Vector3`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by floor dividing each component of the first vector by the corresponding component of the second.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by floor dividing each component of the first vector by the corresponding component of the second.

`Vector3` * `number`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by multiplying each component of the provided vector by the number.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by multiplying each component of the provided vector by the number.

`Vector3` / `number`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by dividing each component of the provided vector by the number.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by dividing each component of the provided vector by the number.

`Vector3` // `number`

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by floor dividing each component of the provided vector by the number.

Produces a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) by floor dividing each component of the provided vector by the number.


---
# SOURCE: https://create.roblox.com/docs/reference/engine/datatypes/CFrame
---
CFrame

A data type that represents both a 3D position and orientation.

## Summary

Constructors

| new() |
|---|
| |
| |
| |
| |
| |
| |
| |
| fromRotationBetweenVectors(from: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3),to: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)) |
| fromEulerAngles(rx: [number](https://create.roblox.com/docs/luau/numbers),ry: [number](https://create.roblox.com/docs/luau/numbers),rz: [number](https://create.roblox.com/docs/luau/numbers),order: [Enum.RotationOrder](https://create.roblox.com/docs/reference/engine/enums/RotationOrder)) |
| fromEulerAnglesXYZ(rx: [number](https://create.roblox.com/docs/luau/numbers),ry: [number](https://create.roblox.com/docs/luau/numbers),rz: [number](https://create.roblox.com/docs/luau/numbers)) |
| fromEulerAnglesYXZ(rx: [number](https://create.roblox.com/docs/luau/numbers),ry: [number](https://create.roblox.com/docs/luau/numbers),rz: [number](https://create.roblox.com/docs/luau/numbers)) |
| |
| fromOrientation(rx: [number](https://create.roblox.com/docs/luau/numbers),ry: [number](https://create.roblox.com/docs/luau/numbers),rz: [number](https://create.roblox.com/docs/luau/numbers)) |
| fromAxisAngle(v: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3),r: [number](https://create.roblox.com/docs/luau/numbers)) |
| fromMatrix(pos: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3),vX: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3),vY: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3),vZ: [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)) |

Properties

Methods

| |
|---|
| |
| |
| ToWorldSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)> |
| ToObjectSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)> |
| PointToWorldSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)> |
| PointToObjectSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)> |
| VectorToWorldSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)> |
| VectorToObjectSpace(...: [Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)>):[Tuple](https://create.roblox.com/docs/luau/tuples)<[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3)> |
| |
| |
| |
| |
| |
| |
| |
| |
| AngleBetween(other: [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)):[number](https://create.roblox.com/docs/luau/numbers) |

Math Operations

The [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) data type, short for coordinate frame, describes a 3D position and orientation. It is made up of a positional component and a rotational component and includes essential arithmetic operations for working with 3D data on Roblox.

```luau
-- Create a CFrame at a certain position and Euler rotation
local cf = CFrame.new(0, 5, 0) * CFrame.fromEulerAngles(math.rad(45), 0, 0)
```

For an introduction to the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) data type, see [CFrames](https://create.roblox.com/docs/workspace/cframes).

#### Positional Component

The positional component is available as a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3). In addition, the components of a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's position are also available in the [X](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#X), [Y](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#Y) and [Z](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#Z) properties like a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3).

#### Rotational Component

[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) stores 3D rotation data in a 3×3 rotation matrix. These values are returned by the [CFrame:GetComponents()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#GetComponents) function after the x, y and z positional values. This matrix is used internally when doing calculations involving rotations, using radians as their unit (for conversion from one to the other, use [math.rad()](https://create.roblox.com/docs/reference/engine/libraries/math#rad) or [math.deg()](https://create.roblox.com/docs/reference/engine/libraries/math#deg)). For more information on how the Roblox Engine performs rotations, see [Enum.RotationOrder](https://create.roblox.com/docs/reference/engine/enums/RotationOrder).

The table below represents the components of a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's rotation matrix and their relationship with the available vector properties such as [LookVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#LookVector) and [RightVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#RightVector). Although the individual components of the rotation matrix are rarely useful by themselves, the vector properties which derive from them are much more useful.

| XVector, RightVector | YVector, UpVector | ZVector, -LookVector† |
|---|---|---|
| R00 | R01 | R02 |
| R10 | R11 | R12 |
| R20 | R21 | R22 |

API Reference

Constructors

new

Returns a blank identity [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

CFrame.new()

Creates an identity [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with position (0, 0, 0) and no rotation (identity rotation matrix). This is equivalent to [CFrame.identity](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#identity).

new

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with no rotation with the position of the provided [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3).

Parameters

| pos:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The 3D position for the new CFrame. |
|---|

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) positioned at pos with no rotation (identity rotation matrix). The orientation defaults to the identity, meaning the local axes align with the world axes.

new

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the position of the first [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and an orientation pointed toward the second.

Parameters

| pos:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The world-space position of the CFrame. |
|---|
| lookAt:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The world-space point the CFrame should face toward. |

Returns a new [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) located at pos and facing towards lookAt, assuming that (0, 1, 0) is considered "up" in world space.

This constructor overload has been replaced by [CFrame.lookAt()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#lookAt), which accomplishes a similar goal. It remains for the sake of backward compatibility.

At high pitch angles (around 82 degrees), you may experience numerical instability. If this is an issue, or if you require a different "up" vector, use [CFrame.fromMatrix()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#fromMatrix) to more accurately construct the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame). Additionally, if lookAt is directly above pos (pitch angle of 90 degrees), the "up" vector switches to the X axis.

new

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with a position comprised of the provided x, y, and z components.

Parameters

| x:[number](https://create.roblox.com/docs/luau/numbers) The X component of the position. |
|---|
| y:[number](https://create.roblox.com/docs/luau/numbers) The Y component of the position. |
| z:[number](https://create.roblox.com/docs/luau/numbers) The Z component of the position. |

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) positioned at (x, y, z) with no rotation (identity rotation matrix). This is equivalent to CFrame.new(Vector3.new(x, y, z)).

new

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from position (x, y, z) and quaternion (qX, qY, qZ, qW).

Parameters

| x:[number](https://create.roblox.com/docs/luau/numbers) The X component of the position. |
|---|
| y:[number](https://create.roblox.com/docs/luau/numbers) The Y component of the position. |
| z:[number](https://create.roblox.com/docs/luau/numbers) The Z component of the position. |
| qX:[number](https://create.roblox.com/docs/luau/numbers) The X component of the quaternion rotation. |
| qY:[number](https://create.roblox.com/docs/luau/numbers) The Y component of the quaternion rotation. |
| qZ:[number](https://create.roblox.com/docs/luau/numbers) The Z component of the quaternion rotation. |
| qW:[number](https://create.roblox.com/docs/luau/numbers) The W (scalar) component of the quaternion rotation. |

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from position (x, y, z) and quaternion (qX, qY, qZ, qW). The quaternion is expected to be of unit length to represent a valid rotation. If this isn't the case, the quaternion will be normalized.

new

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from position (x, y, z) with an orientation specified by the rotation matrix.

CFrame.new(

Parameters

| x:[number](https://create.roblox.com/docs/luau/numbers) The X component of the position. |
|---|
| y:[number](https://create.roblox.com/docs/luau/numbers) The Y component of the position. |
| z:[number](https://create.roblox.com/docs/luau/numbers) The Z component of the position. |
| R00:[number](https://create.roblox.com/docs/luau/numbers) The row 1, column 1 element of the rotation matrix. |
| R01:[number](https://create.roblox.com/docs/luau/numbers) The row 1, column 2 element of the rotation matrix. |
| R02:[number](https://create.roblox.com/docs/luau/numbers) The row 1, column 3 element of the rotation matrix. |
| R10:[number](https://create.roblox.com/docs/luau/numbers) The row 2, column 1 element of the rotation matrix. |
| R11:[number](https://create.roblox.com/docs/luau/numbers) The row 2, column 2 element of the rotation matrix. |
| R12:[number](https://create.roblox.com/docs/luau/numbers) The row 2, column 3 element of the rotation matrix. |
| R20:[number](https://create.roblox.com/docs/luau/numbers) The row 3, column 1 element of the rotation matrix. |
| R21:[number](https://create.roblox.com/docs/luau/numbers) The row 3, column 2 element of the rotation matrix. |
| R22:[number](https://create.roblox.com/docs/luau/numbers) The row 3, column 3 element of the rotation matrix. |

Creates a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from position (x, y, z) with an orientation specified by the rotation matrix.

[[R00 R01 R02] [R10 R11 R12] [R20 R21 R22]]

lookAt

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the position of the first [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and an orientation pointed toward the second.

Parameters

| at:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The world-space position of the CFrame. |
|---|
| lookAt:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The world-space point the CFrame should face toward. |
| up:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) Default Value: Vector3.yAxis The unit vector specifying the upward direction. Defaults to (0, 1, 0). |

Returns a new [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the position of at and facing towards lookAt, optionally specifying the upward direction (up) with a default of (0, 1, 0).

lookAlong

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the position of the first [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and an orientation directed along the second.

Parameters

| at:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The world-space position of the CFrame. |
|---|
| direction:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The direction the CFrame should face along. |
| up:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) Default Value: Vector3.yAxis The unit vector specifying the upward direction. Defaults to (0, 1, 0). |

Returns a new [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the position of at and facing along direction, optionally specifying the upward direction (up) with a default of (0, 1, 0).

This constructor is equivalent to CFrame.lookAt(at, at + direction).

fromRotationBetweenVectors

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) representing the orientation needed to rotate from the first [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) to the second, with the position set to zero.

Parameters

| from:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) Vector representing the "from" direction. |
|---|
| to:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) Vector representing the "to" direction. |

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) whose rotation represents the shortest-arc rotation that aligns vector from with vector to. The input vectors do not need to be unit length; they are normalized internally. The resulting [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) has its position set to (0, 0, 0).

```luau
-- Rotate a direction to face another direction
local from = Vector3.new(0, 1, 0)
local to = Vector3.new(1, 0, 0)
local cf = CFrame.fromRotationBetweenVectors(from, to)
print(cf * from) --> approximately (1, 0, 0)
```

fromEulerAngles

Returns a rotated [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from angles rx, ry, and rz in radians. Rotations are applied in the optional [Enum.RotationOrder](https://create.roblox.com/docs/reference/engine/enums/RotationOrder) with a default of XYZ.

Parameters

| rx:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the X axis in radians. |
|---|
| ry:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Y axis in radians. |
| rz:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Z axis in radians. |
| order:[Enum.RotationOrder](https://create.roblox.com/docs/reference/engine/enums/RotationOrder) Default Value: Enum.RotationOrder.XYZ The order in which rotations are applied. |

Returns a rotated [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from angles rx, ry, and rz in radians. Rotations are applied in the optional [Enum.RotationOrder](https://create.roblox.com/docs/reference/engine/enums/RotationOrder) with a default of XYZ, equivalent to:

```luau
local rx, ry, rz = math.rad(30), math.rad(45), math.rad(60)
local cframe = CFrame.fromEulerAngles(rx, 0, 0) -- X
               * CFrame.fromEulerAngles(0, ry, 0) -- Y
               * CFrame.fromEulerAngles(0, 0, rz) -- Z
local rx_out, ry_out, rz_out = cframe:ToEulerAnglesXYZ()
print(string.format("rx: %.2f, ry: %.2f, rz: %.2f", math.deg(rx_out), math.deg(ry_out),
  math.deg(rz_out))) --> rx: 30.00, ry: 45.00, rz: 60.00
```

fromEulerAnglesXYZ

Parameters

| rx:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the X axis in radians. |
|---|
| ry:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Y axis in radians. |
| rz:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Z axis in radians. |

Returns a rotated [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from angles rx, ry, and rz in radians using [Enum.RotationOrder.XYZ](https://create.roblox.com/docs/reference/engine/enums/RotationOrder#XYZ), equivalent to:

```luau
local rx, ry, rz = math.rad(30), math.rad(45), math.rad(60)
local cframe = CFrame.fromEulerAngles(rx, 0, 0) -- X
               * CFrame.fromEulerAngles(0, ry, 0) -- Y
               * CFrame.fromEulerAngles(0, 0, rz) -- Z
local rx_out, ry_out, rz_out = cframe:ToEulerAnglesXYZ()
print(string.format("rx: %.2f, ry: %.2f, rz: %.2f", math.deg(rx_out), math.deg(ry_out),
  math.deg(rz_out))) --> rx: 30.00, ry: 45.00, rz: 60.00
```

fromEulerAnglesYXZ

Parameters

| rx:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the X axis in radians. |
|---|
| ry:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Y axis in radians. |
| rz:[number](https://create.roblox.com/docs/luau/numbers) Rotation angle around the Z axis in radians. |

Returns a rotated [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from angles rx, ry, and rz in radians using [Enum.RotationOrder.YXZ](https://create.roblox.com/docs/reference/engine/enums/RotationOrder#YXZ), equivalent to:

```luau
local rx, ry, rz = math.rad(30), math.rad(45), math.rad(60)
local cframe = CFrame.fromEulerAngles(0, ry, 0) -- Y
               * CFrame.fromEulerAngles(rx, 0, 0) -- X
               * CFrame.fromEulerAngles(0, 0, rz) -- Z
local rx_out, ry_out, rz_out = cframe:ToEulerAnglesYXZ()
print(string.format("rx: %.2f, ry: %.2f, rz: %.2f", math.deg(rx_out), math.deg(ry_out),
  math.deg(rz_out))) --> rx: 30.00, ry: 45.00, rz: 60.00
```

fromAxisAngle

Returns a rotated [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) from a unit [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) and a rotation in radians.

Parameters

| v:[Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) The axis of rotation (normalized internally). |
|---|
| r:[number](https://create.roblox.com/docs/luau/numbers) The rotation angle in radians. |

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) rotated r radians around the axis v. The axis vector is normalized internally, so it does not need to be unit length. The resulting [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) has no translation (position is (0, 0, 0)). A positive angle represents a counter-clockwise rotation when looking from the tip of the axis vector toward the origin (right-hand rule).

```luau
-- Rotate 90 degrees around the Y axis
local cf = CFrame.fromAxisAngle(Vector3.yAxis, math.rad(90))
```

Properties

identity

An identity [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with no translation or rotation.

An identity [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with no translation or rotation. This property is a constant and must be accessed globally as opposed to through an individual [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object.

Position

The 3D position of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

The positional component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) as a [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3). Equivalent to Vector3.new(cf.X, cf.Y, cf.Z).

Rotation

A copy of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with no translation.

A copy of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with the positional component set to (0, 0, 0), retaining only the rotational component. Useful for isolating a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation independent of its position.

X

The X coordinate of the position.

The X component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's world-space position. Equivalent to CFrame.Position.X.

Y

The Y coordinate of the position.

The Y component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's world-space position. Equivalent to CFrame.Position.Y.

Z

The Z coordinate of the position.

The Z component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's world-space position. Equivalent to CFrame.Position.Z.

LookVector

The forward-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation, equivalent to the negated form of [ZVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#ZVector).

The forward-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation, equivalent to the negated [ZVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#ZVector) or the negated third column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.LookVector)     --> (-0, -0, -1)
print(-cf.ZVector)       --> (-0, -0, -1)
print(-R02, -R12, -R22)  --> (-0 -0 -1)
```

Adding a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's [LookVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#LookVector) to itself produces a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) moved forward in whichever direction it's facing by 1 unit.

RightVector

The right-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation.

The right-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to [XVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#XVector) or the first column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.RightVector)  --> (1, 0, 0)
print(cf.XVector)      --> (1, 0, 0)
print(R00, R10, R20)   --> (1 0 0)
```

UpVector

The up-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation.

The up-direction component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to [YVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#YVector) or the second column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.UpVector)    --> (0, 1, 0)
print(cf.YVector)     --> (0, 1, 0)
print(R01, R11, R21)  --> (0 1 0)
```

XVector

The X component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to [RightVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#RightVector) or the first column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.XVector)      --> (1, 0, 0)
print(cf.RightVector)  --> (1, 0, 0)
print(R00, R10, R20)   --> (1 0 0)
```

YVector

The Y component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to [UpVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#UpVector) or the second column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.YVector)     --> (0, 1, 0)
print(cf.UpVector)    --> (0, 1, 0)
print(R01, R11, R21)  --> (0 1 0)
```

ZVector

The Z component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to the third column of the rotation matrix.

The Z component of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) object's orientation. Equivalent to the negated [LookVector](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#LookVector) or the third column of the rotation matrix.

```luau
local cf = CFrame.new(0, 0, 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()

print(cf.ZVector)      --> (0, 0, 1)
print(-cf.LookVector)  --> (0, 0, 1)
print(R02, R12, R22)   --> (0 0 1)
```

Methods

Inverse

Returns the inverse of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

Returns

The inverse CFrame that reverses this transformation.

Returns the inverse of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame), representing the transformation that undoes the original. For any [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) cf, the expression cf * cf:Inverse() produces the identity [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame). The inverse reverses both the rotation (transposing the rotation matrix) and the translation.

Lerp

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) interpolated between itself and goal by the fraction alpha.

Parameters

| goal:[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) The target CFrame to interpolate toward. |
|---|
| alpha:[number](https://create.roblox.com/docs/luau/numbers) The interpolation fraction, where 0 is the original and 1 is goal. |

Returns

The interpolated CFrame between the original and goal.

Returns a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) interpolated between itself and goal by the fraction alpha. The positional component is interpolated linearly while the rotational component is interpolated using spherical linear interpolation (slerp), producing a constant-speed rotation along the shortest arc. An alpha of 0 returns the original [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) and an alpha of 1 returns goal.

Orthonormalize

Returns an orthonormalized copy of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

CFrame:Orthonormalize():[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame)

Returns

A copy of this CFrame with its rotation matrix orthonormalized.

Returns an orthonormalized copy of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame). The [BasePart.CFrame](https://create.roblox.com/docs/reference/engine/classes/BasePart#CFrame) property automatically applies orthonormalization, but other APIs which take [CFrames](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) do not, so this method is occasionally necessary when incrementally updating a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) and using it with them.

ToWorldSpace

Receives one or more [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) objects and returns them transformed from object to world space.

Parameters

| One or more CFrames specified in object (local) space. |
|---|

Returns

The CFrames transformed into world space.

Receives one or more [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) objects and returns them transformed from object to world space. Equivalent to:

CFrame * cf

```luau
local cf = CFrame.new(5, 10, 0)

local offset = CFrame.new(0, 2, 0)

-- Output world space of offset CFrame relative to calling CFrame
print(cf:ToWorldSpace(offset))  --> 5, 12, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1
```

ToObjectSpace

Receives one or more [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) objects and returns them transformed from world to object space.

Parameters

| One or more CFrames specified in world space. |
|---|

Returns

The CFrames transformed into object (local) space.

Receives one or more [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) objects and returns them transformed from world to object space. Equivalent to:

CFrame:Inverse() * cf

PointToWorldSpace

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them transformed from object to world space.

Parameters

| One or more points specified in object (local) space. |
|---|

Returns

The points transformed into world space.

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them transformed from object to world space. Equivalent to:

CFrame * v3

```luau
local cf = CFrame.new(5, 10, 0)

-- Output core world space of the CFrame
print(cf:PointToWorldSpace())  --> 5, 10, 0
-- Output world space of a Vector3 (0, 4, 0) relative to the CFrame (object space)
print(cf:PointToWorldSpace(Vector3.new(0, 4, 0)))  --> 5, 14, 0
```

PointToObjectSpace

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them transformed from world to object space.

Parameters

| One or more points specified in world space. |
|---|

Returns

The points transformed into object (local) space.

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them transformed from world to object space. Equivalent to:

CFrame:Inverse() * v3

VectorToWorldSpace

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them rotated from object to world space.

Parameters

| One or more direction vectors specified in object (local) space. |
|---|

Returns

The vectors rotated into world space (translation ignored).

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them rotated from object to world space. Equivalent to:

(CFrame - CFrame.Position) * v3

VectorToObjectSpace

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them rotated from world to object space.

Parameters

| One or more direction vectors specified in world space. |
|---|

Returns

The vectors rotated into object (local) space (translation ignored).

Receives one or more [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) objects and returns them rotated from world to object space. Equivalent to:

(CFrame:Inverse() - CFrame:Inverse().Position) * v3

GetComponents

Returns the values x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, and R22, where x y z represent the position of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) and R00‑R22 represent its 3×3 rotation matrix.

CFrame:GetComponents():[Tuple](https://create.roblox.com/docs/luau/tuples)

Returns

The 12 numeric values: x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22.

Returns the 12 numeric components of the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) as a tuple: x, y, z (position), followed by R00, R01, R02, R10, R11, R12, R20, R21, R22 (the 3×3 rotation matrix in row-major order). This is the reverse of the 12-argument [CFrame.new()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#new) constructor.

```luau
local cf = CFrame.new(1, 2, 3) * CFrame.fromEulerAnglesXYZ(0, math.rad(90), 0)
local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cf:GetComponents()
```

ToEulerAnglesXYZ

Returns

The X-axis rotation angle in radians.

The Y-axis rotation angle in radians.

The Z-axis rotation angle in radians.

Returns the approximate angles, in radians, that could be used to generate the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) using [Enum.RotationOrder.XYZ](https://create.roblox.com/docs/reference/engine/enums/RotationOrder#XYZ). The three returned values represent rotations around the X, Y, and Z axes respectively. Due to the nature of Euler angle decomposition, the angles are approximate and subject to gimbal lock near pitch angles of ±90 degrees.

ToEulerAnglesYXZ

Returns

The X-axis rotation angle in radians.

The Y-axis rotation angle in radians.

The Z-axis rotation angle in radians.

Returns the approximate angles, in radians, that could be used to generate the [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) using [Enum.RotationOrder.YXZ](https://create.roblox.com/docs/reference/engine/enums/RotationOrder#YXZ). The three returned values represent rotations around the X, Y, and Z axes respectively. Due to the nature of Euler angle decomposition, the angles are approximate and subject to gimbal lock near pitch angles of ±90 degrees.

ToOrientation

Returns the approximate angles (in radians) that could be used to generate the CFrame using the YXZ rotation order.

Returns

The X-axis rotation angle in radians.

The Y-axis rotation angle in radians.

The Z-axis rotation angle in radians.

ToAxisAngle

Returns a tuple containing a unit [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) axis and a rotation angle in radians.

Returns

A unit vector representing the axis of rotation.

The rotation angle in radians.

Returns a unit [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) representing the axis of rotation and a number representing the angle of rotation in radians. A positive angle represents counter-clockwise rotation when looking from the tip of the axis vector toward the origin (right-hand rule). This is the inverse of [CFrame.fromAxisAngle()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#fromAxisAngle).

components

CFrame:components():[Tuple](https://create.roblox.com/docs/luau/tuples)

Returns

The 12 numeric values: x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22.

FuzzyEq

Returns true if the other [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) is sufficiently close to this [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) in both position and rotation.

Parameters

| other:[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) The CFrame to compare against. |
|---|
| epsilon:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 0.00001 (1e-5) The tolerance for comparing position and rotation components. |

Returns

True if the two CFrames are within epsilon of each other.

Returns true if the other [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) is sufficiently close to this [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) in both position and rotation. The epsilon value is used to control the tolerance for this similarity; this value is optional and should be a small positive value if provided. The similarity for position is component-wise while rotation uses a fast approximation of the angle difference.

AngleBetween

Returns the angle, in radians, between the orientation of one [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) and another.

Parameters

| other:[CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) The CFrame whose orientation is compared against this CFrame. |
|---|

Returns

The angle in radians between the two orientations, in the range [0, pi].

Returns the angle, in radians, between the orientation of one [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) and another. This function does not take the position of either [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) into account and only looks at the relative orientation.

Math Operations

`CFrame` * `CFrame`

Produces a new [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) representing the composition of the two [CFrames](https://create.roblox.com/docs/reference/engine/datatypes/CFrame).

Composes two [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) transformations, producing a new [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) that applies the right operand's transform in the left operand's local space. This is equivalent to [CFrame:ToWorldSpace()](https://create.roblox.com/docs/reference/engine/datatypes/CFrame#ToWorldSpace) and is the standard way to combine translations and rotations.

`CFrame` + `Vector3`

Produces a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with its position offset by the [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) in world space. The orientation remains unchanged. Only the translational component is affected; rotation is preserved as-is.

`CFrame` - `Vector3`

Produces a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) translated in world space by the negative [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3).

Produces a [CFrame](https://create.roblox.com/docs/reference/engine/datatypes/CFrame) with its position offset by the negated [Vector3](https://create.roblox.com/docs/reference/engine/datatypes/Vector3) in world space. The orientation remains unchanged. Equivalent to CFrame + (-v).


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/Frame
---
For Agents \| This page is available as markdown: https://create.roblox.com/docs/reference/engine/classes/Frame.md \| Documentation index: https://create.roblox.com/docs/llms.txt \| Engine API index: https://create.roblox.com/docs/reference/engine/llms.txt

[Creator](https://create.roblox.com/)

[Home](https://create.roblox.com/)

[Learn](https://create.roblox.com/docs)

[Store](https://create.roblox.com/store/)

[Forum](https://devforum.roblox.com/)

[Updates](https://create.roblox.com/updates)

[Roblox.com](https://roblox.com/)

Engine API

- [Overview](https://create.roblox.com/docs/reference/engine)


- [Classes](https://create.roblox.com/docs/reference/engine/classes)











  - [Object](https://create.roblox.com/docs/reference/engine/classes/Object)


    - [Capture](https://create.roblox.com/docs/reference/engine/classes/Capture)


      - [ScreenshotCapture](https://create.roblox.com/docs/reference/engine/classes/ScreenshotCapture)


      - [VideoCapture](https://create.roblox.com/docs/reference/engine/classes/VideoCapture)

    - [ConfigSnapshot](https://create.roblox.com/docs/reference/engine/classes/ConfigSnapshot)


    - [EditableImage](https://create.roblox.com/docs/reference/engine/classes/EditableImage)


    - [EditableMesh](https://create.roblox.com/docs/reference/engine/classes/EditableMesh)


    - [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance)


      - [AccessoryDescription](https://create.roblox.com/docs/reference/engine/classes/AccessoryDescription)


      - [Accoutrement](https://create.roblox.com/docs/reference/engine/classes/Accoutrement)


        - [Accessory](https://create.roblox.com/docs/reference/engine/classes/Accessory)


        - [Hat](https://create.roblox.com/docs/reference/engine/classes/Hat)

      - [AdPortal](https://create.roblox.com/docs/reference/engine/classes/AdPortal)


      - [AdService](https://create.roblox.com/docs/reference/engine/classes/AdService)


      - [AdvancedDragger](https://create.roblox.com/docs/reference/engine/classes/AdvancedDragger)


      - [AnalyticsService](https://create.roblox.com/docs/reference/engine/classes/AnalyticsService)


      - [Animation](https://create.roblox.com/docs/reference/engine/classes/Animation)


      - [AnimationClip](https://create.roblox.com/docs/reference/engine/classes/AnimationClip)


        - [CurveAnimation](https://create.roblox.com/docs/reference/engine/classes/CurveAnimation)


        - [KeyframeSequence](https://create.roblox.com/docs/reference/engine/classes/KeyframeSequence)

      - [AnimationClipProvider](https://create.roblox.com/docs/reference/engine/classes/AnimationClipProvider)


      - [AnimationController](https://create.roblox.com/docs/reference/engine/classes/AnimationController)


      - [AnimationNodeDefinition](https://create.roblox.com/docs/reference/engine/classes/AnimationNodeDefinition)


      - [AnimationPlayer](https://create.roblox.com/docs/reference/engine/classes/AnimationPlayer)


      - [AnimationRigData](https://create.roblox.com/docs/reference/engine/classes/AnimationRigData)


      - [AnimationTrack](https://create.roblox.com/docs/reference/engine/classes/AnimationTrack)


      - [AnimationValueNodeDefinition](https://create.roblox.com/docs/reference/engine/classes/AnimationValueNodeDefinition)


      - [AnimationValueOutputDefinition](https://create.roblox.com/docs/reference/engine/classes/AnimationValueOutputDefinition)


      - [Animator](https://create.roblox.com/docs/reference/engine/classes/Animator)


      - [AssetDeliveryProxy](https://create.roblox.com/docs/reference/engine/classes/AssetDeliveryProxy)


      - [AssetPatchSettings](https://create.roblox.com/docs/reference/engine/classes/AssetPatchSettings)


      - [AssetService](https://create.roblox.com/docs/reference/engine/classes/AssetService)


      - [Atmosphere](https://create.roblox.com/docs/reference/engine/classes/Atmosphere)


      - [Attachment](https://create.roblox.com/docs/reference/engine/classes/Attachment)


        - [Bone](https://create.roblox.com/docs/reference/engine/classes/Bone)

      - [AudioAnalyzer](https://create.roblox.com/docs/reference/engine/classes/AudioAnalyzer)


      - [AudioChannelMixer](https://create.roblox.com/docs/reference/engine/classes/AudioChannelMixer)


      - [AudioChannelSplitter](https://create.roblox.com/docs/reference/engine/classes/AudioChannelSplitter)


      - [AudioChorus](https://create.roblox.com/docs/reference/engine/classes/AudioChorus)


      - [AudioCompressor](https://create.roblox.com/docs/reference/engine/classes/AudioCompressor)


      - [AudioDeviceInput](https://create.roblox.com/docs/reference/engine/classes/AudioDeviceInput)


      - [AudioDeviceOutput](https://create.roblox.com/docs/reference/engine/classes/AudioDeviceOutput)


      - [AudioDistortion](https://create.roblox.com/docs/reference/engine/classes/AudioDistortion)


      - [AudioEcho](https://create.roblox.com/docs/reference/engine/classes/AudioEcho)


      - [AudioEmitter](https://create.roblox.com/docs/reference/engine/classes/AudioEmitter)


      - [AudioEqualizer](https://create.roblox.com/docs/reference/engine/classes/AudioEqualizer)


      - [AudioFader](https://create.roblox.com/docs/reference/engine/classes/AudioFader)


      - [AudioFilter](https://create.roblox.com/docs/reference/engine/classes/AudioFilter)


      - [AudioFlanger](https://create.roblox.com/docs/reference/engine/classes/AudioFlanger)


      - [AudioGate](https://create.roblox.com/docs/reference/engine/classes/AudioGate)


      - [AudioLimiter](https://create.roblox.com/docs/reference/engine/classes/AudioLimiter)


      - [AudioListener](https://create.roblox.com/docs/reference/engine/classes/AudioListener)


      - [AudioPitchShifter](https://create.roblox.com/docs/reference/engine/classes/AudioPitchShifter)


      - [AudioPlayer](https://create.roblox.com/docs/reference/engine/classes/AudioPlayer)


      - [AudioRecorder](https://create.roblox.com/docs/reference/engine/classes/AudioRecorder)


      - [AudioReverb](https://create.roblox.com/docs/reference/engine/classes/AudioReverb)


      - [AudioSearchParams](https://create.roblox.com/docs/reference/engine/classes/AudioSearchParams)


      - [AudioSpeechToText](https://create.roblox.com/docs/reference/engine/classes/AudioSpeechToText)


      - [AudioStreamReader](https://create.roblox.com/docs/reference/engine/classes/AudioStreamReader)


      - [AudioStreamWriter](https://create.roblox.com/docs/reference/engine/classes/AudioStreamWriter)


      - [AudioTextToSpeech](https://create.roblox.com/docs/reference/engine/classes/AudioTextToSpeech)


      - [AudioTremolo](https://create.roblox.com/docs/reference/engine/classes/AudioTremolo)


      - [AvatarAccessoryRules](https://create.roblox.com/docs/reference/engine/classes/AvatarAccessoryRules)


      - [AvatarAnimationRules](https://create.roblox.com/docs/reference/engine/classes/AvatarAnimationRules)


      - [AvatarBodyRules](https://create.roblox.com/docs/reference/engine/classes/AvatarBodyRules)


      - [AvatarClothingRules](https://create.roblox.com/docs/reference/engine/classes/AvatarClothingRules)


      - [AvatarCollisionRules](https://create.roblox.com/docs/reference/engine/classes/AvatarCollisionRules)


      - [AvatarCreationService](https://create.roblox.com/docs/reference/engine/classes/AvatarCreationService)


      - [AvatarEditorService](https://create.roblox.com/docs/reference/engine/classes/AvatarEditorService)


      - [AvatarRules](https://create.roblox.com/docs/reference/engine/classes/AvatarRules)


      - [Backpack](https://create.roblox.com/docs/reference/engine/classes/Backpack)


      - [BadgeService](https://create.roblox.com/docs/reference/engine/classes/BadgeService)


      - [BaseCoreGuiConfiguration](https://create.roblox.com/docs/reference/engine/classes/BaseCoreGuiConfiguration)


        - [CapturesViewConfiguration](https://create.roblox.com/docs/reference/engine/classes/CapturesViewConfiguration)


        - [PlayerListConfiguration](https://create.roblox.com/docs/reference/engine/classes/PlayerListConfiguration)


        - [SelfViewConfiguration](https://create.roblox.com/docs/reference/engine/classes/SelfViewConfiguration)

      - [BasePlayerGui](https://create.roblox.com/docs/reference/engine/classes/BasePlayerGui)


        - [CoreGui](https://create.roblox.com/docs/reference/engine/classes/CoreGui)


        - [PlayerGui](https://create.roblox.com/docs/reference/engine/classes/PlayerGui)


        - [StarterGui](https://create.roblox.com/docs/reference/engine/classes/StarterGui)

      - [BaseRemoteEvent](https://create.roblox.com/docs/reference/engine/classes/BaseRemoteEvent)


        - [RemoteEvent](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent)


        - [UnreliableRemoteEvent](https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent)

      - [BaseWrap](https://create.roblox.com/docs/reference/engine/classes/BaseWrap)


        - [WrapDeformer](https://create.roblox.com/docs/reference/engine/classes/WrapDeformer)


        - [WrapLayer](https://create.roblox.com/docs/reference/engine/classes/WrapLayer)


        - [WrapTarget](https://create.roblox.com/docs/reference/engine/classes/WrapTarget)

      - [Beam](https://create.roblox.com/docs/reference/engine/classes/Beam)


      - [BindableEvent](https://create.roblox.com/docs/reference/engine/classes/BindableEvent)


      - [BindableFunction](https://create.roblox.com/docs/reference/engine/classes/BindableFunction)


      - [BodyMover](https://create.roblox.com/docs/reference/engine/classes/BodyMover)


        - [BodyAngularVelocity](https://create.roblox.com/docs/reference/engine/classes/BodyAngularVelocity)


        - [BodyForce](https://create.roblox.com/docs/reference/engine/classes/BodyForce)


        - [BodyGyro](https://create.roblox.com/docs/reference/engine/classes/BodyGyro)


        - [BodyPosition](https://create.roblox.com/docs/reference/engine/classes/BodyPosition)


        - [BodyThrust](https://create.roblox.com/docs/reference/engine/classes/BodyThrust)


        - [BodyVelocity](https://create.roblox.com/docs/reference/engine/classes/BodyVelocity)


        - [RocketPropulsion](https://create.roblox.com/docs/reference/engine/classes/RocketPropulsion)

      - [BodyPartDescription](https://create.roblox.com/docs/reference/engine/classes/BodyPartDescription)


      - [BrowserService](https://create.roblox.com/docs/reference/engine/classes/BrowserService)


      - [CacheableContentProvider](https://create.roblox.com/docs/reference/engine/classes/CacheableContentProvider)


        - [HSRDataContentProvider](https://create.roblox.com/docs/reference/engine/classes/HSRDataContentProvider)


        - [MeshContentProvider](https://create.roblox.com/docs/reference/engine/classes/MeshContentProvider)


        - [SlimContentProvider](https://create.roblox.com/docs/reference/engine/classes/SlimContentProvider)


        - [SolidModelContentProvider](https://create.roblox.com/docs/reference/engine/classes/SolidModelContentProvider)

      - [CaptureService](https://create.roblox.com/docs/reference/engine/classes/CaptureService)


      - [ChangeHistoryService](https://create.roblox.com/docs/reference/engine/classes/ChangeHistoryService)


      - [CharacterAppearance](https://create.roblox.com/docs/reference/engine/classes/CharacterAppearance)


        - [BodyColors](https://create.roblox.com/docs/reference/engine/classes/BodyColors)


        - [CharacterMesh](https://create.roblox.com/docs/reference/engine/classes/CharacterMesh)


        - [Clothing](https://create.roblox.com/docs/reference/engine/classes/Clothing)


          - [Pants](https://create.roblox.com/docs/reference/engine/classes/Pants)


          - [Shirt](https://create.roblox.com/docs/reference/engine/classes/Shirt)

        - [ShirtGraphic](https://create.roblox.com/docs/reference/engine/classes/ShirtGraphic)


        - [Skin](https://create.roblox.com/docs/reference/engine/classes/Skin)

      - [Chat](https://create.roblox.com/docs/reference/engine/classes/Chat)


      - [ClickDetector](https://create.roblox.com/docs/reference/engine/classes/ClickDetector)


        - [DragDetector](https://create.roblox.com/docs/reference/engine/classes/DragDetector)

      - [Clouds](https://create.roblox.com/docs/reference/engine/classes/Clouds)


      - [ClusterPacketCache](https://create.roblox.com/docs/reference/engine/classes/ClusterPacketCache)


      - [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService)


      - [CommerceService](https://create.roblox.com/docs/reference/engine/classes/CommerceService)


      - [CompositeValueCurve](https://create.roblox.com/docs/reference/engine/classes/CompositeValueCurve)


      - [ConfigService](https://create.roblox.com/docs/reference/engine/classes/ConfigService)


      - [Configuration](https://create.roblox.com/docs/reference/engine/classes/Configuration)


      - [ConfigureServerService](https://create.roblox.com/docs/reference/engine/classes/ConfigureServerService)


      - [Constraint](https://create.roblox.com/docs/reference/engine/classes/Constraint)


        - [AlignOrientation](https://create.roblox.com/docs/reference/engine/classes/AlignOrientation)


        - [AlignPosition](https://create.roblox.com/docs/reference/engine/classes/AlignPosition)


        - [AngularVelocity](https://create.roblox.com/docs/reference/engine/classes/AngularVelocity)


        - [AnimationConstraint](https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint)


        - [BallSocketConstraint](https://create.roblox.com/docs/reference/engine/classes/BallSocketConstraint)


        - [HingeConstraint](https://create.roblox.com/docs/reference/engine/classes/HingeConstraint)


        - [LineForce](https://create.roblox.com/docs/reference/engine/classes/LineForce)


        - [LinearVelocity](https://create.roblox.com/docs/reference/engine/classes/LinearVelocity)


        - [PlaneConstraint](https://create.roblox.com/docs/reference/engine/classes/PlaneConstraint)


          - [Plane](https://create.roblox.com/docs/reference/engine/classes/Plane)

        - [RigidConstraint](https://create.roblox.com/docs/reference/engine/classes/RigidConstraint)


        - [RodConstraint](https://create.roblox.com/docs/reference/engine/classes/RodConstraint)


        - [RopeConstraint](https://create.roblox.com/docs/reference/engine/classes/RopeConstraint)


        - [SlidingBallConstraint](https://create.roblox.com/docs/reference/engine/classes/SlidingBallConstraint)


          - [CylindricalConstraint](https://create.roblox.com/docs/reference/engine/classes/CylindricalConstraint)


          - [PrismaticConstraint](https://create.roblox.com/docs/reference/engine/classes/PrismaticConstraint)

        - [SpringConstraint](https://create.roblox.com/docs/reference/engine/classes/SpringConstraint)


        - [Torque](https://create.roblox.com/docs/reference/engine/classes/Torque)


        - [TorsionSpringConstraint](https://create.roblox.com/docs/reference/engine/classes/TorsionSpringConstraint)


        - [UniversalConstraint](https://create.roblox.com/docs/reference/engine/classes/UniversalConstraint)


        - [VectorForce](https://create.roblox.com/docs/reference/engine/classes/VectorForce)

      - [ContentProvider](https://create.roblox.com/docs/reference/engine/classes/ContentProvider)


      - [ContextActionService](https://create.roblox.com/docs/reference/engine/classes/ContextActionService)


      - [Controller](https://create.roblox.com/docs/reference/engine/classes/Controller)


        - [HumanoidController](https://create.roblox.com/docs/reference/engine/classes/HumanoidController)


        - [SkateboardController](https://create.roblox.com/docs/reference/engine/classes/SkateboardController)


        - [VehicleController](https://create.roblox.com/docs/reference/engine/classes/VehicleController)

      - [ControllerBase](https://create.roblox.com/docs/reference/engine/classes/ControllerBase)


        - [AirController](https://create.roblox.com/docs/reference/engine/classes/AirController)


        - [ClimbController](https://create.roblox.com/docs/reference/engine/classes/ClimbController)


        - [GroundController](https://create.roblox.com/docs/reference/engine/classes/GroundController)


        - [SwimController](https://create.roblox.com/docs/reference/engine/classes/SwimController)

      - [ControllerManager](https://create.roblox.com/docs/reference/engine/classes/ControllerManager)


      - [ControllerService](https://create.roblox.com/docs/reference/engine/classes/ControllerService)


      - [CookiesService](https://create.roblox.com/docs/reference/engine/classes/CookiesService)


      - [CoreGuiConfiguration](https://create.roblox.com/docs/reference/engine/classes/CoreGuiConfiguration)


      - [CreatorStoreService](https://create.roblox.com/docs/reference/engine/classes/CreatorStoreService)


      - [CustomEvent](https://create.roblox.com/docs/reference/engine/classes/CustomEvent)


      - [CustomEventReceiver](https://create.roblox.com/docs/reference/engine/classes/CustomEventReceiver)


      - [CustomLog](https://create.roblox.com/docs/reference/engine/classes/CustomLog)


      - [DataModelMesh](https://create.roblox.com/docs/reference/engine/classes/DataModelMesh)


        - [BevelMesh](https://create.roblox.com/docs/reference/engine/classes/BevelMesh)


          - [BlockMesh](https://create.roblox.com/docs/reference/engine/classes/BlockMesh)


          - [CylinderMesh](https://create.roblox.com/docs/reference/engine/classes/CylinderMesh)

        - [FileMesh](https://create.roblox.com/docs/reference/engine/classes/FileMesh)


          - [SpecialMesh](https://create.roblox.com/docs/reference/engine/classes/SpecialMesh)

      - [DataStoreGetOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreGetOptions)


      - [DataStoreIncrementOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreIncrementOptions)


      - [DataStoreInfo](https://create.roblox.com/docs/reference/engine/classes/DataStoreInfo)


      - [DataStoreKey](https://create.roblox.com/docs/reference/engine/classes/DataStoreKey)


      - [DataStoreKeyInfo](https://create.roblox.com/docs/reference/engine/classes/DataStoreKeyInfo)


      - [DataStoreObjectVersionInfo](https://create.roblox.com/docs/reference/engine/classes/DataStoreObjectVersionInfo)


      - [DataStoreOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreOptions)


      - [DataStoreService](https://create.roblox.com/docs/reference/engine/classes/DataStoreService)


      - [DataStoreSetOptions](https://create.roblox.com/docs/reference/engine/classes/DataStoreSetOptions)


      - [Debris](https://create.roblox.com/docs/reference/engine/classes/Debris)


      - [DebugSettings](https://create.roblox.com/docs/reference/engine/classes/DebugSettings)


      - [Dialog](https://create.roblox.com/docs/reference/engine/classes/Dialog)


      - [DialogChoice](https://create.roblox.com/docs/reference/engine/classes/DialogChoice)


      - [DigitsRigDescription](https://create.roblox.com/docs/reference/engine/classes/DigitsRigDescription)


      - [DraftsService](https://create.roblox.com/docs/reference/engine/classes/DraftsService)


      - [Dragger](https://create.roblox.com/docs/reference/engine/classes/Dragger)


      - [DraggerService](https://create.roblox.com/docs/reference/engine/classes/DraggerService)


      - [EncodingService](https://create.roblox.com/docs/reference/engine/classes/EncodingService)


      - [EulerRotationCurve](https://create.roblox.com/docs/reference/engine/classes/EulerRotationCurve)


      - [ExperienceInviteOptions](https://create.roblox.com/docs/reference/engine/classes/ExperienceInviteOptions)


      - [ExperienceNotificationService](https://create.roblox.com/docs/reference/engine/classes/ExperienceNotificationService)


      - [Explosion](https://create.roblox.com/docs/reference/engine/classes/Explosion)


      - [FaceControls](https://create.roblox.com/docs/reference/engine/classes/FaceControls)


      - [FaceInstance](https://create.roblox.com/docs/reference/engine/classes/FaceInstance)


        - [Decal](https://create.roblox.com/docs/reference/engine/classes/Decal)


          - [Texture](https://create.roblox.com/docs/reference/engine/classes/Texture)

      - [Feature](https://create.roblox.com/docs/reference/engine/classes/Feature)


        - [Hole](https://create.roblox.com/docs/reference/engine/classes/Hole)


        - [MotorFeature](https://create.roblox.com/docs/reference/engine/classes/MotorFeature)

      - [File](https://create.roblox.com/docs/reference/engine/classes/File)


      - [Fire](https://create.roblox.com/docs/reference/engine/classes/Fire)


      - [FlagStandService](https://create.roblox.com/docs/reference/engine/classes/FlagStandService)


      - [FloatCurve](https://create.roblox.com/docs/reference/engine/classes/FloatCurve)


      - [Folder](https://create.roblox.com/docs/reference/engine/classes/Folder)


        - [GeneratedFolder](https://create.roblox.com/docs/reference/engine/classes/GeneratedFolder)

      - [ForceField](https://create.roblox.com/docs/reference/engine/classes/ForceField)


      - [FriendService](https://create.roblox.com/docs/reference/engine/classes/FriendService)


      - [FunctionalTest](https://create.roblox.com/docs/reference/engine/classes/FunctionalTest)


      - [GamePassService](https://create.roblox.com/docs/reference/engine/classes/GamePassService)


      - [GameSettings](https://create.roblox.com/docs/reference/engine/classes/GameSettings)


      - [GamepadService](https://create.roblox.com/docs/reference/engine/classes/GamepadService)


      - [GenerationService](https://create.roblox.com/docs/reference/engine/classes/GenerationService)


      - [Geometry](https://create.roblox.com/docs/reference/engine/classes/Geometry)


      - [GeometryService](https://create.roblox.com/docs/reference/engine/classes/GeometryService)


      - [GetTextBoundsParams](https://create.roblox.com/docs/reference/engine/classes/GetTextBoundsParams)


      - [GlobalDataStore](https://create.roblox.com/docs/reference/engine/classes/GlobalDataStore)


        - [DataStore](https://create.roblox.com/docs/reference/engine/classes/DataStore)


        - [OrderedDataStore](https://create.roblox.com/docs/reference/engine/classes/OrderedDataStore)

      - [GroupService](https://create.roblox.com/docs/reference/engine/classes/GroupService)


      - [GuiBase](https://create.roblox.com/docs/reference/engine/classes/GuiBase)


        - [GuiBase2d](https://create.roblox.com/docs/reference/engine/classes/GuiBase2d)


          - [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject)


            - [CanvasGroup](https://create.roblox.com/docs/reference/engine/classes/CanvasGroup)


            - [Frame](https://create.roblox.com/docs/reference/engine/classes/Frame)


            - [GuiButton](https://create.roblox.com/docs/reference/engine/classes/GuiButton)


              - [ImageButton](https://create.roblox.com/docs/reference/engine/classes/ImageButton)


              - [TextButton](https://create.roblox.com/docs/reference/engine/classes/TextButton)

            - [GuiLabel](https://create.roblox.com/docs/reference/engine/classes/GuiLabel)


              - [ImageLabel](https://create.roblox.com/docs/reference/engine/classes/ImageLabel)


              - [TextLabel](https://create.roblox.com/docs/reference/engine/classes/TextLabel)

            - [InputActionLabel](https://create.roblox.com/docs/reference/engine/classes/InputActionLabel)


            - [ScrollingFrame](https://create.roblox.com/docs/reference/engine/classes/ScrollingFrame)


            - [TextBox](https://create.roblox.com/docs/reference/engine/classes/TextBox)


            - [TextChannelWindow](https://create.roblox.com/docs/reference/engine/classes/TextChannelWindow)


            - [VideoDisplay](https://create.roblox.com/docs/reference/engine/classes/VideoDisplay)


            - [VideoFrame](https://create.roblox.com/docs/reference/engine/classes/VideoFrame)


            - [ViewportFrame](https://create.roblox.com/docs/reference/engine/classes/ViewportFrame)

          - [LayerCollector](https://create.roblox.com/docs/reference/engine/classes/LayerCollector)


            - [BillboardGui](https://create.roblox.com/docs/reference/engine/classes/BillboardGui)


            - [PluginGui](https://create.roblox.com/docs/reference/engine/classes/PluginGui)


              - [DockWidgetPluginGui](https://create.roblox.com/docs/reference/engine/classes/DockWidgetPluginGui)

            - [ScreenGui](https://create.roblox.com/docs/reference/engine/classes/ScreenGui)


              - [GuiMain](https://create.roblox.com/docs/reference/engine/classes/GuiMain)

            - [SurfaceGuiBase](https://create.roblox.com/docs/reference/engine/classes/SurfaceGuiBase)


              - [AdGui](https://create.roblox.com/docs/reference/engine/classes/AdGui)


              - [SurfaceGui](https://create.roblox.com/docs/reference/engine/classes/SurfaceGui)

        - [GuiBase3d](https://create.roblox.com/docs/reference/engine/classes/GuiBase3d)


          - [FloorWire](https://create.roblox.com/docs/reference/engine/classes/FloorWire)


          - [InstanceAdornment](https://create.roblox.com/docs/reference/engine/classes/InstanceAdornment)


            - [SelectionBox](https://create.roblox.com/docs/reference/engine/classes/SelectionBox)

          - [PVAdornment](https://create.roblox.com/docs/reference/engine/classes/PVAdornment)


            - [HandleAdornment](https://create.roblox.com/docs/reference/engine/classes/HandleAdornment)


              - [BoxHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/BoxHandleAdornment)


              - [ConeHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/ConeHandleAdornment)


              - [CylinderHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/CylinderHandleAdornment)


              - [ImageHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/ImageHandleAdornment)


              - [LineHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/LineHandleAdornment)


              - [PyramidHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/PyramidHandleAdornment)


              - [SphereHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/SphereHandleAdornment)


              - [WireframeHandleAdornment](https://create.roblox.com/docs/reference/engine/classes/WireframeHandleAdornment)

            - [SelectionSphere](https://create.roblox.com/docs/reference/engine/classes/SelectionSphere)

          - [PartAdornment](https://create.roblox.com/docs/reference/engine/classes/PartAdornment)


            - [HandlesBase](https://create.roblox.com/docs/reference/engine/classes/HandlesBase)


              - [ArcHandles](https://create.roblox.com/docs/reference/engine/classes/ArcHandles)


              - [Handles](https://create.roblox.com/docs/reference/engine/classes/Handles)

            - [SurfaceSelection](https://create.roblox.com/docs/reference/engine/classes/SurfaceSelection)

          - [SelectionLasso](https://create.roblox.com/docs/reference/engine/classes/SelectionLasso)


            - [SelectionPartLasso](https://create.roblox.com/docs/reference/engine/classes/SelectionPartLasso)


            - [SelectionPointLasso](https://create.roblox.com/docs/reference/engine/classes/SelectionPointLasso)

        - [Path2D](https://create.roblox.com/docs/reference/engine/classes/Path2D)

      - [GuiService](https://create.roblox.com/docs/reference/engine/classes/GuiService)


      - [GuidRegistryService](https://create.roblox.com/docs/reference/engine/classes/GuidRegistryService)


      - [HapticEffect](https://create.roblox.com/docs/reference/engine/classes/HapticEffect)


      - [HapticService](https://create.roblox.com/docs/reference/engine/classes/HapticService)


      - [HeapProfilerService](https://create.roblox.com/docs/reference/engine/classes/HeapProfilerService)


      - [HeightmapImporterService](https://create.roblox.com/docs/reference/engine/classes/HeightmapImporterService)


      - [HiddenSurfaceRemovalAsset](https://create.roblox.com/docs/reference/engine/classes/HiddenSurfaceRemovalAsset)


      - [Highlight](https://create.roblox.com/docs/reference/engine/classes/Highlight)


      - [Hopper](https://create.roblox.com/docs/reference/engine/classes/Hopper)


      - [HttpService](https://create.roblox.com/docs/reference/engine/classes/HttpService)


      - [Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid)


      - [HumanoidDescription](https://create.roblox.com/docs/reference/engine/classes/HumanoidDescription)


      - [HumanoidRigDescription](https://create.roblox.com/docs/reference/engine/classes/HumanoidRigDescription)


      - [IKControl](https://create.roblox.com/docs/reference/engine/classes/IKControl)


      - [ILegacyStudioBridge](https://create.roblox.com/docs/reference/engine/classes/ILegacyStudioBridge)


      - [IncrementalPatchBuilder](https://create.roblox.com/docs/reference/engine/classes/IncrementalPatchBuilder)


      - [InputAction](https://create.roblox.com/docs/reference/engine/classes/InputAction)


      - [InputBinding](https://create.roblox.com/docs/reference/engine/classes/InputBinding)


      - [InputContext](https://create.roblox.com/docs/reference/engine/classes/InputContext)


      - [InputObject](https://create.roblox.com/docs/reference/engine/classes/InputObject)


      - [InsertService](https://create.roblox.com/docs/reference/engine/classes/InsertService)


      - [InstanceFileSyncService](https://create.roblox.com/docs/reference/engine/classes/InstanceFileSyncService)


      - [IntegrityService](https://create.roblox.com/docs/reference/engine/classes/IntegrityService)


      - [JointInstance](https://create.roblox.com/docs/reference/engine/classes/JointInstance)


        - [DynamicRotate](https://create.roblox.com/docs/reference/engine/classes/DynamicRotate)


          - [RotateP](https://create.roblox.com/docs/reference/engine/classes/RotateP)


          - [RotateV](https://create.roblox.com/docs/reference/engine/classes/RotateV)

        - [Glue](https://create.roblox.com/docs/reference/engine/classes/Glue)


        - [ManualSurfaceJointInstance](https://create.roblox.com/docs/reference/engine/classes/ManualSurfaceJointInstance)


          - [ManualGlue](https://create.roblox.com/docs/reference/engine/classes/ManualGlue)


          - [ManualWeld](https://create.roblox.com/docs/reference/engine/classes/ManualWeld)

        - [Motor](https://create.roblox.com/docs/reference/engine/classes/Motor)


          - [Motor6D](https://create.roblox.com/docs/reference/engine/classes/Motor6D)

        - [Rotate](https://create.roblox.com/docs/reference/engine/classes/Rotate)


        - [Snap](https://create.roblox.com/docs/reference/engine/classes/Snap)


        - [VelocityMotor](https://create.roblox.com/docs/reference/engine/classes/VelocityMotor)


        - [Weld](https://create.roblox.com/docs/reference/engine/classes/Weld)

      - [JointsService](https://create.roblox.com/docs/reference/engine/classes/JointsService)


      - [KeyboardService](https://create.roblox.com/docs/reference/engine/classes/KeyboardService)


      - [Keyframe](https://create.roblox.com/docs/reference/engine/classes/Keyframe)


      - [KeyframeMarker](https://create.roblox.com/docs/reference/engine/classes/KeyframeMarker)


      - [KeyframeSequenceProvider](https://create.roblox.com/docs/reference/engine/classes/KeyframeSequenceProvider)


      - [Light](https://create.roblox.com/docs/reference/engine/classes/Light)


        - [PointLight](https://create.roblox.com/docs/reference/engine/classes/PointLight)


        - [SpotLight](https://create.roblox.com/docs/reference/engine/classes/SpotLight)


        - [SurfaceLight](https://create.roblox.com/docs/reference/engine/classes/SurfaceLight)

      - [Lighting](https://create.roblox.com/docs/reference/engine/classes/Lighting)


      - [LocalizationService](https://create.roblox.com/docs/reference/engine/classes/LocalizationService)


      - [LocalizationTable](https://create.roblox.com/docs/reference/engine/classes/LocalizationTable)


      - [LogService](https://create.roblox.com/docs/reference/engine/classes/LogService)


      - [LoginService](https://create.roblox.com/docs/reference/engine/classes/LoginService)


      - [LuaSettings](https://create.roblox.com/docs/reference/engine/classes/LuaSettings)


      - [LuaSourceContainer](https://create.roblox.com/docs/reference/engine/classes/LuaSourceContainer)


        - [BaseScript](https://create.roblox.com/docs/reference/engine/classes/BaseScript)


          - [Script](https://create.roblox.com/docs/reference/engine/classes/Script)


            - [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript)

        - [ModuleScript](https://create.roblox.com/docs/reference/engine/classes/ModuleScript)

      - [LuaWebService](https://create.roblox.com/docs/reference/engine/classes/LuaWebService)


      - [MLService](https://create.roblox.com/docs/reference/engine/classes/MLService)


      - [MakeupDescription](https://create.roblox.com/docs/reference/engine/classes/MakeupDescription)


      - [MarkerCurve](https://create.roblox.com/docs/reference/engine/classes/MarkerCurve)


      - [MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService)


      - [MatchmakingService](https://create.roblox.com/docs/reference/engine/classes/MatchmakingService)


      - [MaterialService](https://create.roblox.com/docs/reference/engine/classes/MaterialService)


      - [MaterialVariant](https://create.roblox.com/docs/reference/engine/classes/MaterialVariant)


      - [MemStorageConnection](https://create.roblox.com/docs/reference/engine/classes/MemStorageConnection)


      - [MemoryStoreHashMap](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreHashMap)


      - [MemoryStoreQueue](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreQueue)


      - [MemoryStoreService](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreService)


      - [MemoryStoreSortedMap](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreSortedMap)


      - [Message](https://create.roblox.com/docs/reference/engine/classes/Message)


        - [Hint](https://create.roblox.com/docs/reference/engine/classes/Hint)

      - [MessagingService](https://create.roblox.com/docs/reference/engine/classes/MessagingService)


      - [ModerationService](https://create.roblox.com/docs/reference/engine/classes/ModerationService)


      - [Mouse](https://create.roblox.com/docs/reference/engine/classes/Mouse)


        - [PlayerMouse](https://create.roblox.com/docs/reference/engine/classes/PlayerMouse)


        - [PluginMouse](https://create.roblox.com/docs/reference/engine/classes/PluginMouse)

      - [MouseService](https://create.roblox.com/docs/reference/engine/classes/MouseService)


      - [NetworkMarker](https://create.roblox.com/docs/reference/engine/classes/NetworkMarker)


      - [NetworkPeer](https://create.roblox.com/docs/reference/engine/classes/NetworkPeer)


        - [NetworkClient](https://create.roblox.com/docs/reference/engine/classes/NetworkClient)


        - [NetworkServer](https://create.roblox.com/docs/reference/engine/classes/NetworkServer)

      - [NetworkReplicator](https://create.roblox.com/docs/reference/engine/classes/NetworkReplicator)


        - [ClientReplicator](https://create.roblox.com/docs/reference/engine/classes/ClientReplicator)


        - [ServerReplicator](https://create.roblox.com/docs/reference/engine/classes/ServerReplicator)

      - [NetworkSettings](https://create.roblox.com/docs/reference/engine/classes/NetworkSettings)


      - [NoCollisionConstraint](https://create.roblox.com/docs/reference/engine/classes/NoCollisionConstraint)


      - [OpenCloudApiV1](https://create.roblox.com/docs/reference/engine/classes/OpenCloudApiV1)


      - [OpenCloudService](https://create.roblox.com/docs/reference/engine/classes/OpenCloudService)


      - [PVInstance](https://create.roblox.com/docs/reference/engine/classes/PVInstance)


        - [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart)


          - [CornerWedgePart](https://create.roblox.com/docs/reference/engine/classes/CornerWedgePart)


          - [FormFactorPart](https://create.roblox.com/docs/reference/engine/classes/FormFactorPart)


            - [Part](https://create.roblox.com/docs/reference/engine/classes/Part)


              - [FlagStand](https://create.roblox.com/docs/reference/engine/classes/FlagStand)


              - [Platform](https://create.roblox.com/docs/reference/engine/classes/Platform)


              - [Seat](https://create.roblox.com/docs/reference/engine/classes/Seat)


              - [SkateboardPlatform](https://create.roblox.com/docs/reference/engine/classes/SkateboardPlatform)


              - [SpawnLocation](https://create.roblox.com/docs/reference/engine/classes/SpawnLocation)

            - [WedgePart](https://create.roblox.com/docs/reference/engine/classes/WedgePart)

          - [Terrain](https://create.roblox.com/docs/reference/engine/classes/Terrain)


          - [TriangleMeshPart](https://create.roblox.com/docs/reference/engine/classes/TriangleMeshPart)


            - [MeshPart](https://create.roblox.com/docs/reference/engine/classes/MeshPart)


            - [PartOperation](https://create.roblox.com/docs/reference/engine/classes/PartOperation)


              - [IntersectOperation](https://create.roblox.com/docs/reference/engine/classes/IntersectOperation)


              - [NegateOperation](https://create.roblox.com/docs/reference/engine/classes/NegateOperation)


              - [UnionOperation](https://create.roblox.com/docs/reference/engine/classes/UnionOperation)

          - [TrussPart](https://create.roblox.com/docs/reference/engine/classes/TrussPart)


          - [VehicleSeat](https://create.roblox.com/docs/reference/engine/classes/VehicleSeat)

        - [Camera](https://create.roblox.com/docs/reference/engine/classes/Camera)


          - [ViewportCamera](https://create.roblox.com/docs/reference/engine/classes/ViewportCamera)

        - [Model](https://create.roblox.com/docs/reference/engine/classes/Model)


          - [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor)


          - [BackpackItem](https://create.roblox.com/docs/reference/engine/classes/BackpackItem)


            - [HopperBin](https://create.roblox.com/docs/reference/engine/classes/HopperBin)


            - [Tool](https://create.roblox.com/docs/reference/engine/classes/Tool)


              - [Flag](https://create.roblox.com/docs/reference/engine/classes/Flag)

          - [ProceduralModel](https://create.roblox.com/docs/reference/engine/classes/ProceduralModel)


          - [Status](https://create.roblox.com/docs/reference/engine/classes/Status)


          - [WorldRoot](https://create.roblox.com/docs/reference/engine/classes/WorldRoot)


            - [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace)


            - [WorldModel](https://create.roblox.com/docs/reference/engine/classes/WorldModel)

      - [PackageLink](https://create.roblox.com/docs/reference/engine/classes/PackageLink)


      - [PackageService](https://create.roblox.com/docs/reference/engine/classes/PackageService)


      - [Pages](https://create.roblox.com/docs/reference/engine/classes/Pages)


        - [AudioPages](https://create.roblox.com/docs/reference/engine/classes/AudioPages)


        - [BanHistoryPages](https://create.roblox.com/docs/reference/engine/classes/BanHistoryPages)


        - [CapturesPages](https://create.roblox.com/docs/reference/engine/classes/CapturesPages)


        - [CatalogPages](https://create.roblox.com/docs/reference/engine/classes/CatalogPages)


        - [DataStoreKeyPages](https://create.roblox.com/docs/reference/engine/classes/DataStoreKeyPages)


        - [DataStoreListingPages](https://create.roblox.com/docs/reference/engine/classes/DataStoreListingPages)


        - [DataStorePages](https://create.roblox.com/docs/reference/engine/classes/DataStorePages)


        - [DataStoreVersionPages](https://create.roblox.com/docs/reference/engine/classes/DataStoreVersionPages)


        - [FriendPages](https://create.roblox.com/docs/reference/engine/classes/FriendPages)


        - [InventoryPages](https://create.roblox.com/docs/reference/engine/classes/InventoryPages)


        - [MemoryStoreHashMapPages](https://create.roblox.com/docs/reference/engine/classes/MemoryStoreHashMapPages)


        - [OutfitPages](https://create.roblox.com/docs/reference/engine/classes/OutfitPages)


        - [RecommendationPages](https://create.roblox.com/docs/reference/engine/classes/RecommendationPages)


        - [StandardPages](https://create.roblox.com/docs/reference/engine/classes/StandardPages)

      - [PartOperationAsset](https://create.roblox.com/docs/reference/engine/classes/PartOperationAsset)


      - [ParticleEmitter](https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter)


      - [ParticleEmitter2D](https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter2D)


      - [Path](https://create.roblox.com/docs/reference/engine/classes/Path)


      - [PathfindingLink](https://create.roblox.com/docs/reference/engine/classes/PathfindingLink)


      - [PathfindingModifier](https://create.roblox.com/docs/reference/engine/classes/PathfindingModifier)


      - [PathfindingService](https://create.roblox.com/docs/reference/engine/classes/PathfindingService)


      - [PhysicsService](https://create.roblox.com/docs/reference/engine/classes/PhysicsService)


      - [PhysicsSettings](https://create.roblox.com/docs/reference/engine/classes/PhysicsSettings)


      - [PlaceSettings](https://create.roblox.com/docs/reference/engine/classes/PlaceSettings)


      - [Player](https://create.roblox.com/docs/reference/engine/classes/Player)


      - [PlayerScripts](https://create.roblox.com/docs/reference/engine/classes/PlayerScripts)


      - [PlayerViewService](https://create.roblox.com/docs/reference/engine/classes/PlayerViewService)


      - [Players](https://create.roblox.com/docs/reference/engine/classes/Players)


      - [Plugin](https://create.roblox.com/docs/reference/engine/classes/Plugin)


      - [PluginAction](https://create.roblox.com/docs/reference/engine/classes/PluginAction)


      - [PluginCapabilities](https://create.roblox.com/docs/reference/engine/classes/PluginCapabilities)


      - [PluginConnectionService](https://create.roblox.com/docs/reference/engine/classes/PluginConnectionService)


      - [PluginDebugService](https://create.roblox.com/docs/reference/engine/classes/PluginDebugService)


      - [PluginDragEvent](https://create.roblox.com/docs/reference/engine/classes/PluginDragEvent)


      - [PluginGuiService](https://create.roblox.com/docs/reference/engine/classes/PluginGuiService)


      - [PluginManagementService](https://create.roblox.com/docs/reference/engine/classes/PluginManagementService)


      - [PluginManager](https://create.roblox.com/docs/reference/engine/classes/PluginManager)


      - [PluginManagerInterface](https://create.roblox.com/docs/reference/engine/classes/PluginManagerInterface)


      - [PluginMenu](https://create.roblox.com/docs/reference/engine/classes/PluginMenu)


      - [PluginService](https://create.roblox.com/docs/reference/engine/classes/PluginService)


      - [PluginToolbar](https://create.roblox.com/docs/reference/engine/classes/PluginToolbar)


      - [PluginToolbarButton](https://create.roblox.com/docs/reference/engine/classes/PluginToolbarButton)


      - [PointsService](https://create.roblox.com/docs/reference/engine/classes/PointsService)


      - [PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService)


      - [PoseBase](https://create.roblox.com/docs/reference/engine/classes/PoseBase)


        - [NumberPose](https://create.roblox.com/docs/reference/engine/classes/NumberPose)


        - [Pose](https://create.roblox.com/docs/reference/engine/classes/Pose)

      - [PostEffect](https://create.roblox.com/docs/reference/engine/classes/PostEffect)


        - [BloomEffect](https://create.roblox.com/docs/reference/engine/classes/BloomEffect)


        - [BlurEffect](https://create.roblox.com/docs/reference/engine/classes/BlurEffect)


        - [ColorCorrectionEffect](https://create.roblox.com/docs/reference/engine/classes/ColorCorrectionEffect)


        - [ColorGradingEffect](https://create.roblox.com/docs/reference/engine/classes/ColorGradingEffect)


        - [DepthOfFieldEffect](https://create.roblox.com/docs/reference/engine/classes/DepthOfFieldEffect)


        - [SunRaysEffect](https://create.roblox.com/docs/reference/engine/classes/SunRaysEffect)

      - [ProcessInstancePhysicsService](https://create.roblox.com/docs/reference/engine/classes/ProcessInstancePhysicsService)


      - [ProximityPrompt](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt)


      - [ProximityPromptService](https://create.roblox.com/docs/reference/engine/classes/ProximityPromptService)


      - [PublishService](https://create.roblox.com/docs/reference/engine/classes/PublishService)


      - [RecommendationService](https://create.roblox.com/docs/reference/engine/classes/RecommendationService)


      - [ReflectionMetadata](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadata)


      - [ReflectionMetadataCallbacks](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataCallbacks)


      - [ReflectionMetadataClasses](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataClasses)


      - [ReflectionMetadataEnums](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataEnums)


      - [ReflectionMetadataEvents](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataEvents)


      - [ReflectionMetadataFunctions](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataFunctions)


      - [ReflectionMetadataItem](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataItem)


        - [ReflectionMetadataClass](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataClass)


        - [ReflectionMetadataEnum](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataEnum)


        - [ReflectionMetadataEnumItem](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataEnumItem)


        - [ReflectionMetadataMember](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataMember)

      - [ReflectionMetadataProperties](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataProperties)


      - [ReflectionMetadataYieldFunctions](https://create.roblox.com/docs/reference/engine/classes/ReflectionMetadataYieldFunctions)


      - [ReflectionService](https://create.roblox.com/docs/reference/engine/classes/ReflectionService)


      - [RemoteCommandService](https://create.roblox.com/docs/reference/engine/classes/RemoteCommandService)


      - [RemoteDebuggerServer](https://create.roblox.com/docs/reference/engine/classes/RemoteDebuggerServer)


      - [RemoteFunction](https://create.roblox.com/docs/reference/engine/classes/RemoteFunction)


      - [RenderSettings](https://create.roblox.com/docs/reference/engine/classes/RenderSettings)


      - [ReplicatedFirst](https://create.roblox.com/docs/reference/engine/classes/ReplicatedFirst)


      - [ReplicatedStorage](https://create.roblox.com/docs/reference/engine/classes/ReplicatedStorage)


      - [RotationCurve](https://create.roblox.com/docs/reference/engine/classes/RotationCurve)


      - [RunService](https://create.roblox.com/docs/reference/engine/classes/RunService)


      - [SceneAnalysisService](https://create.roblox.com/docs/reference/engine/classes/SceneAnalysisService)


      - [ScreenshotHud](https://create.roblox.com/docs/reference/engine/classes/ScreenshotHud)


      - [ScriptContext](https://create.roblox.com/docs/reference/engine/classes/ScriptContext)


      - [ScriptDebuggerService](https://create.roblox.com/docs/reference/engine/classes/ScriptDebuggerService)


      - [ScriptDocument](https://create.roblox.com/docs/reference/engine/classes/ScriptDocument)


      - [ScriptEditorService](https://create.roblox.com/docs/reference/engine/classes/ScriptEditorService)


      - [ScriptProfilerService](https://create.roblox.com/docs/reference/engine/classes/ScriptProfilerService)


      - [ScriptService](https://create.roblox.com/docs/reference/engine/classes/ScriptService)


      - [Selection](https://create.roblox.com/docs/reference/engine/classes/Selection)


      - [SelectionHighlightManager](https://create.roblox.com/docs/reference/engine/classes/SelectionHighlightManager)


      - [SensorBase](https://create.roblox.com/docs/reference/engine/classes/SensorBase)


        - [AtmosphereSensor](https://create.roblox.com/docs/reference/engine/classes/AtmosphereSensor)


        - [BuoyancySensor](https://create.roblox.com/docs/reference/engine/classes...


---
# SOURCE: https://create.roblox.com/docs/reference/engine/classes/Instance
---
Instance

Instance is the base class for all classes in the Roblox class hierarchy which can be part of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) tree.

Instance is the base class for all classes in the Roblox class hierarchy which can be part of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) tree.

It is not possible to directly create root Instance objects, but the special [Instance.new()](https://create.roblox.com/docs/reference/engine/datatypes/Instance#new) constructor creates objects via code, taking the name of the class as a parameter and returning the created object.

API Reference

Properties

Archivable

This property determines whether the instance should be included when the experience is published or saved, or when [Clone()](https://create.roblox.com/docs/reference/engine/classes/Instance#Clone) is called on one of the instance's ancestors. Calling [Clone()](https://create.roblox.com/docs/reference/engine/classes/Instance#Clone) directly on an instance will return nil if that instance is not [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable).

Copying an object in Studio using the Duplicate or Copy/Paste options will ignore its own [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable) property and set [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable) to true for the copy.

Code Samples

Archivable

```luau
local part = Instance.new("Part")
print(part:Clone())  --> Part
part.Archivable = false
print(part:Clone())  --> nil
```

Capabilities

The set of capabilities allowed to be used for scripts inside this container.

The set of capabilities allowed to be used for scripts inside this instance. For the capabilities to take effect, [Instance.Sandboxed](https://create.roblox.com/docs/reference/engine/classes/Instance#Sandboxed) property must be enabled.

This property is used by an experimental feature. See [script capabilities](https://create.roblox.com/docs/scripting/capabilities) for further details.

IsInSandbox

Indicates whether the instance is inside a sandboxed container.

This read-only property returns true if the instance is contained within a sandboxed container — that is, if the instance itself or any of its ancestors has [Instance.Sandboxed](https://create.roblox.com/docs/reference/engine/classes/Instance#Sandboxed) enabled. Otherwise it returns false.

This property is not scriptable and is only visible in Studio's Properties window. See [script capabilities](https://create.roblox.com/docs/scripting/capabilities) for further details.

Name

A non-unique identifier of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance).

A non-unique identifier of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance). Names are used to keep the object hierarchy organized, along with allowing scripts to access specific objects. The name of an instance cannot exceed 100 characters in size.

The name of an object is often used to access the object through the data model hierarchy using the following methods:

```luau
local Workspace = game:GetService("Workspace")

local baseplate = Workspace.Baseplate
local baseplate = Workspace["Baseplate"]
local baseplate = Workspace:FindFirstChild("BasePlate")
```

In order to make an object accessible using the dot operator (.), its name must start with an underscore or letter, and the rest of the name can only contain letters, numbers, or underscores (no other special characters). If an object's name does not follow this syntax, it will not be accessible using the dot operator and Luau will not interpret its name as an identifier.

If more than one object with the same name are siblings, any attempt to index an object by that name will return only one of the objects, similar to [Instance:FindFirstChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChild), but not always the desired object. If a specific object needs to be accessed through code, it's recommended to give it a unique name or guarantee that none of its siblings share the same name.

See also [Instance:GetFullName()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetFullName) to obtain a full name including the object's hierarchy.

Parent

Determines the hierarchical parent of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance).

The Parent property determines the hierarchical parent of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance). The following terminology is commonly used when talking about how this property is set:

- An object is a child of, or is parented to, another object when its Parent is set to that object.
- The descendants of an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) are the children of that object, plus the descendants of the children as well.
- The ancestors of an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) are all the objects that the instance is a descendant of.

It is from the Parent property that many other API members get their name, such as [GetChildren()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) and [FindFirstChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChild). This property is also used to manage whether an object exists in the experience or needs to be removed. As long as an object's parent is in the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel), is stored in a variable, or is referenced by another object's property, the object remains in the experience; otherwise, the object will automatically be removed.

Calling [Destroy()](https://create.roblox.com/docs/reference/engine/classes/Instance#Destroy) will set the Parent of an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) and all of its descendants to nil, and also lock the Parent property. An error is raised when setting the Parent of a destroyed object.

Newly created objects using [Instance.new()](https://create.roblox.com/docs/reference/engine/datatypes/Instance#new) will not have a parent, and usually will not be visible or function until one is set.

#### Object Replication

An object created by the server will not replicate to clients until it is parented to some object that is replicated. When creating an object and setting many properties, it's recommended to set the Parent property last. This ensures the object replicates once, instead of replicating many property changes.

```luau
local Workspace = game:GetService("Workspace")

-- Set new instance's parent last (recommended)
local part = Instance.new("Part")
part.Position = Vector3.new(0, 10, 0)
part.Parent = Workspace
```

However, if parenting parts to a [Model](https://create.roblox.com/docs/reference/engine/classes/Model) whose parent hasn't been set yet, parenting each part to that model is acceptable since the model would not have replicated.

PredictionMode

Reflects the client-side prediction mode applied to the instance under server-authoritative physics.

This property reflects the [Enum.PredictionMode](https://create.roblox.com/docs/reference/engine/enums/PredictionMode) currently applied to the instance, which determines whether the instance's state is predicted on the client ahead of the authoritative server state under server-authoritative physics. It defaults to [Automatic](https://create.roblox.com/docs/reference/engine/enums/PredictionMode).

This property is read-only and cannot be assigned directly from a script; the prediction mode is set through [RunService:SetPredictionMode()](https://create.roblox.com/docs/reference/engine/classes/RunService#SetPredictionMode). The property is shown in Studio's Properties window only when the experience uses server-authoritative physics.

- [Automatic](https://create.roblox.com/docs/reference/engine/enums/PredictionMode) (default) — the engine automatically decides whether to predict the instance. Currently, only [BaseParts](https://create.roblox.com/docs/reference/engine/classes/BasePart) near the local player character's [Humanoid](https://create.roblox.com/docs/reference/engine/classes/Humanoid) are predicted, within a dynamic radius that grows and shrinks based on the device's capacity to handle the simulation load.
- [On](https://create.roblox.com/docs/reference/engine/enums/PredictionMode) — the instance is always predicted. If it is a [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart), its physics properties are predicted ahead of the replicated authoritative server state, and mismatches in the instance's attributes between the client and server cause a rollback and resimulation.
- [Off](https://create.roblox.com/docs/reference/engine/enums/PredictionMode) — the instance is not predicted, and regular network ownership semantics apply.

Sandboxed

When enabled, the instance can only access abilities in its Capabilities list.

Turns the instance to be a sandboxed container, an experimental feature which limits the actions that scripts inside a particular container can perform. See [script capabilities](https://create.roblox.com/docs/scripting/capabilities) for further details.

UniqueId

A unique identifier for the instance.

Instance.UniqueId:UniqueId

A unique identifier for the instance, distinct from [Instance.Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name) which is not necessarily unique. This property is visible in the Properties window in Studio but is not readable or writable from scripts.

Methods

AddTag

Applies a tag to the instance.

Instance:AddTag(tag:[string](https://create.roblox.com/docs/luau/strings)):()

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to apply to the instance. |
|---|

Returns
()

This method applies a tag to the instance, with no effect if the tag is already applied. Successfully adding a tag will fire a signal created by [CollectionService:GetInstanceAddedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceAddedSignal) with the given tag.

#### Warnings

- An instance's tags that were added client-side will be dropped if the server later adds or removes a tag on that instance because the server replicates all tags together and overwrites previous tags.
- When tagging an instance, it is common that some resources are used to give the tag its functionality, for example event connections or tables. To prevent memory leaks, it's a good idea to clean these up (disconnect, set to nil, etc.) when no longer needed for a tag. Do this when calling [Instance:RemoveTag()](https://create.roblox.com/docs/reference/engine/classes/Instance#RemoveTag), calling [Instance:Destroy()](https://create.roblox.com/docs/reference/engine/classes/Instance#Destroy), or in a function connected to a signal returned by [CollectionService:GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal).

ClearAllChildren

This method destroys all of an instance's children.

Instance:ClearAllChildren():()

Returns
()

This method destroys all of an instance's children and descendants.

```luau
local part = Instance.new("Part")

-- Add some sparkles
for i = 1, 3 do
	local sparkles = Instance.new("Sparkles")
	sparkles.Parent = part

  local sc = Instance.new("Sparkles")
  sc.Parent = sparkles
end

print("Children:", #part:GetChildren())  --> Children: 3

part:ClearAllChildren()

print("Children:", #part:GetChildren())  --> Children: 0
```

If you do not wish to destroy all children and descendants, use either [Instance:GetChildren()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren) or [Instance:GetDescendants()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetDescendants) to loop through those children/descendants and select what to destroy. For example, the following code sample will destroy all [BaseParts](https://create.roblox.com/docs/reference/engine/classes/BasePart) descending from a [Model](https://create.roblox.com/docs/reference/engine/classes/Model):

```luau
local Workspace = game:GetService("Workspace")

local model = Workspace:FindFirstChild("TestModel")

for _, descendant in model:GetDescendants() do
	if descendant:IsA("BasePart") then
		descendant:Destroy()
	end
end
```

Clone

Create a copy of an instance and all its descendants, ignoring instances that are not [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable).

Clone() creates a copy of an instance and all of its descendants, ignoring all instances that are not [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable). The copy of the root instance is returned by this method and its [Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) is set to nil. Note that if the instance itself has [Archivable](https://create.roblox.com/docs/reference/engine/classes/Instance#Archivable) set to false, this method will return nil.

If a reference property such as [ObjectValue.Value](https://create.roblox.com/docs/reference/engine/classes/ObjectValue#Value) is set in a cloned instance, the value of the copy's property depends on the original's value:

- If a reference property refers to an instance that was also cloned, the copy will refer to the copy.
- If a reference property refers to an instance that was not cloned, the same value is maintained in the copy.

Code Samples

Cloning an Instance

```luau
local Workspace = game:GetService("Workspace")

-- Get a reference to an existing object
local model = script.Parent.Model

-- Create a clone of the model
local clone = model:Clone()

-- Move the clone so it's not overlapping the original model
clone:PivotTo(model.PrimaryPart.CFrame - (Vector3.xAxis * 10))

-- Add the clone to the Workspace
clone.Parent = Workspace
```

Destroy

Instance:Destroy():()

Returns
()

Sets the [Instance.Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) property to nil, locks the [Instance.Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) property, disconnects all connections, and calls Destroy() on all children. This method is the correct way to dispose of objects that are no longer required.

Disposing of unneeded objects is important, since unnecessary objects and connections in a place use up memory which can lead to serious performance issues over time.

As a best practice after calling Destroy() on an object, set any variables referencing the object (or its descendants) to nil. This prevents your code from accessing anything to do with the object.

```luau
local part = Instance.new("Part")
part.Name = "Hello, world"
part:Destroy()
-- Don't do this:
print(part.Name)  --> "Hello, world"
-- Do this to prevent the above line from working:
part = nil
```

Once an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) has been destroyed by this method, it cannot be reused because the [Instance.Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) property is locked. To temporarily remove an object instead of destroying it, set [Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) to nil. For example:

```luau
local Workspace = game:GetService("Workspace")

object.Parent = nil
task.wait(2)
object.Parent = Workspace
```

To destroy an object after a set amount of time, use [Debris:AddItem()](https://create.roblox.com/docs/reference/engine/classes/Debris#AddItem).

Code Samples

Instance:Destroy()

Demonstrates destroying a Part using the [Instance:Destroy()](https://create.roblox.com/docs/reference/engine/classes/Instance#Destroy) function.

This function is the correct way to dispose of objects that are no longer required.

```luau
local part = script.Parent.Part

part:Destroy()
```

FindFirstChild

Returns the first child of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) found with the given name.

Parameters

| name:[string](https://create.roblox.com/docs/luau/strings) The [Instance.Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name) to be searched for. |
|---|
| recursive:[boolean](https://create.roblox.com/docs/luau/booleans) Default Value: false Whether or not the search should be conducted recursively. |

Returns the first child of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) with the given name, or nil if no such child exists. If the optional recursive argument is true, this method searches all descendants rather than only the immediate children of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance).

#### Checking the Existence of an Object

FindFirstChild() is necessary if you need to verify an object exists before continuing. Attempting to index a child by name using the dot operator throws an error if the child doesn't exist.

```luau
local Workspace = game:GetService("Workspace")

-- The following line errors if the part doesn't exist in the workspace
Workspace.Part.Transparency = 0.5
```

A better approach is to use FindFirstChild() to first check for Part, then use an if statement to run code that needs it.

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace:FindFirstChild("Part")
if part then
	part.Transparency = 0.5
end
```

#### Finding a Child Whose Name Matches a Property

Sometimes the [Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name) of an object is the same as that of a property of its [Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent). When using the dot operator, properties take precedence over children if they share a name.

In the following example, a [Folder](https://create.roblox.com/docs/reference/engine/classes/Folder) called Color is added to a [Part](https://create.roblox.com/docs/reference/engine/classes/Part), which also has the [Part.Color](https://create.roblox.com/docs/reference/engine/classes/Part#Color) property. Notice that part.Color refers to the [Color3](https://create.roblox.com/docs/reference/engine/datatypes/Color3) property value, not the child [Folder](https://create.roblox.com/docs/reference/engine/classes/Folder) instance. A benefit of using [FindFirstChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChild) is that the introduction of new properties does not impose a risk on your code.

```luau
local part = Instance.new("Part")
local folder = Instance.new("Folder")
folder.Name = "Color"
folder.Parent = part
local c1 = part.Color  -- The property
local c2 = part:FindFirstChild("Color")  -- The child folder
```

#### Performance Notes

[FindFirstChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChild) takes about 20% longer than using the dot operator and almost 8 times longer than simply storing a reference to an object. Therefore, you should avoid calling it in performance-dependent code such as in tight loops or functions connected to [RunService.Heartbeat](https://create.roblox.com/docs/reference/engine/classes/RunService#Heartbeat) and [RunService.PreRender](https://create.roblox.com/docs/reference/engine/classes/RunService#PreRender). Instead, store the result in a variable, or consider using [ChildAdded](https://create.roblox.com/docs/reference/engine/classes/Instance#ChildAdded) or [WaitForChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#WaitForChild) to detect when a child of a given name becomes available.

Code Samples

Instance:FindFirstChild

The below would look in Workspace for an object name "Brick". If found, it will change the name of the object to "Foo".

```luau
local found = workspace:FindFirstChild("Brick")

if found then
	found.Name = "Foo"
end
```

FindFirstChildOfClass

Returns the first child of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) whose [ClassName](https://create.roblox.com/docs/reference/engine/classes/Object#ClassName) is equal to the given class name.

Returns the first child of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) whose [ClassName](https://create.roblox.com/docs/reference/engine/classes/Object#ClassName) is equal to the given className. Unlike [Instance:FindFirstChildWhichIsA()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChildWhichIsA), this method only returns objects whose class matches className, ignoring class inheritance. If no matching child is found, this method returns nil.

Code Samples

Instance:FindFirstChildOfClass

```luau
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()

local humanoid

while not humanoid do
	humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		character.ChildAdded:Wait()
	end
end
```

FindFirstChildWhichIsA

Parameters

| className:[string](https://create.roblox.com/docs/luau/strings) The [Object.ClassName](https://create.roblox.com/docs/reference/engine/classes/Object#ClassName) to be searched for. |
|---|
| recursive:[boolean](https://create.roblox.com/docs/luau/booleans) Default Value: false Whether or not the search should be conducted recursively. |

Returns the first child of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) for whom [Object:IsA()](https://create.roblox.com/docs/reference/engine/classes/Object#IsA) returns true for the given className.

If no matching child is found, this method returns nil. If the optional recursive argument is true, this method searches all descendants rather than only the immediate children of the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance).

Unlike [Instance:FindFirstChildOfClass()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChildOfClass), this method uses [Object:IsA()](https://create.roblox.com/docs/reference/engine/classes/Object#IsA) which respects class inheritance. For example:

```luau
print(part:IsA("Part")) --> true
print(part:IsA("BasePart")) --> true
print(part:IsA("Instance")) --> true
```

Therefore, the following code sample will return the first [BasePart](https://create.roblox.com/docs/reference/engine/classes/BasePart) child, regardless of if it is a [WedgePart](https://create.roblox.com/docs/reference/engine/classes/WedgePart), [MeshPart](https://create.roblox.com/docs/reference/engine/classes/MeshPart) or [Part](https://create.roblox.com/docs/reference/engine/classes/Part).

```luau
local part = object:FindFirstChildWhichIsA("BasePart")
```

Developers looking for a child by name, should use [Instance:FindFirstChild()](https://create.roblox.com/docs/reference/engine/classes/Instance#FindFirstChild) instead.

GetActor

Returns the [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) associated with the Instance, if any.

Instance:GetActor():[Actor](https://create.roblox.com/docs/reference/engine/classes/Actor)?

If the [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) is an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor), the [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) itself is returned. Otherwise, its closest ancestor [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor) is returned. If no ancestor is an [Actor](https://create.roblox.com/docs/reference/engine/classes/Actor), the result is nil.

GetAttribute

Returns the value which has been assigned to the given attribute name.

Instance:GetAttribute(attribute:[string](https://create.roblox.com/docs/luau/strings)):Variant

Parameters

| attribute:[string](https://create.roblox.com/docs/luau/strings) The name of the attribute being retrieved. |
|---|

Returns
Variant

The value which has been assigned to the given attribute name. If no attribute has been assigned, nil is returned.

This method returns the value which has been assigned to the given attribute name. If no attribute has been assigned, nil is returned.

For example, the following code snippet sets and then gets the value of the instance's InitialPosition attribute:

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace.Part
part:SetAttribute("InitialPosition", part.Position)

local initialPosition = instance:GetAttribute("InitialPosition")
print(initialPosition)
```

- [Instance:SetAttribute()](https://create.roblox.com/docs/reference/engine/classes/Instance#SetAttribute) which sets the attribute with the given name to the given value.
- [Instance:GetAttributes()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetAttributes) which returns a dictionary of key‑value pairs for each of the instance's attributes.

GetAttributeChangedSignal

Returns an event that fires when the given attribute changes.

Parameters

| attribute:[string](https://create.roblox.com/docs/luau/strings) The name of the specified attribute for which the change signal is being returned. |
|---|

Returns

An event that fires when the given attribute changes.

This method returns an event that behaves exactly like the [Changed](https://create.roblox.com/docs/reference/engine/classes/Object#Changed) event, except that it only fires when the specific given attribute changes; effectively it is similar to [GetPropertyChangedSignal()](https://create.roblox.com/docs/reference/engine/classes/Object#GetPropertyChangedSignal) but for attributes.

It's generally a good idea to use this method instead of a connection to [Changed](https://create.roblox.com/docs/reference/engine/classes/Object#Changed) with a function that checks the attribute name. Subsequent calls to this method on the same object with the same attribute name return the same event.

The following code example returns a signal that fires the function attributeChanged() when the part's InitialPosition attribute changes:

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace.Part
part:SetAttribute("InitialPosition", part.Position)

local function attributeChanged()
	print("Attribute changed")
end

part:GetAttributeChangedSignal("InitialPosition"):Connect(attributeChanged)
```

See also [Instance.AttributeChanged](https://create.roblox.com/docs/reference/engine/classes/Instance#AttributeChanged) which fires whenever any attribute is changed on the instance.

GetAttributes

Returns a dictionary of the instance's attributes.

Returns

A dictionary of string → variant pairs for each attribute where the string is the name of the attribute and the variant is a non-nil value.

This method returns a dictionary of key‑value pairs for each attribute where the key is the attribute's name and the value is a non‑nil value.

For example, the following code snippet outputs an instance's attributes and values:

```luau
local Workspace = game:GetService("Workspace")

local part = Workspace.Part
part:SetAttribute("InitialPosition", part.Position)
part:SetAttribute("CanUse", true)

for name, value in part:GetAttributes() do
	print(name .. " = " .. value)
end
```

See also [Instance:GetAttribute()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetAttribute) which returns the value that has been assigned to the given attribute name.

GetChildren

Returns an array containing all of the instance's children.

Instance:GetChildren():Instances

Returns
Instances

An array containing the instance's children.

Returns an array (a numerically indexed table) containing all of the instance's direct children, or every [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) whose [Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent) is equal to the object. The array can be iterated upon using either a numeric or generic for loop:

```luau
local Workspace = game:GetService("Workspace")

-- Numeric loop example
local children = Workspace:GetChildren()
for i = 1, #children do
	local child = children[i]
	print(child.Name .. " is child number " .. i)
end
```

```luau
local Workspace = game:GetService("Workspace")

-- Generic loop example
local children = Workspace:GetChildren()
for i, child in children do
	print(child.Name .. " is child number " .. i)
end
```

Note that the returned array is not sorted in any particular order, so manual sorting (for example using [table.sort()](https://create.roblox.com/docs/reference/engine/libraries/table#sort)) is advised for sorting the children returned by this method.

See also the [GetDescendants()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetDescendants) method.

Code Samples

Instance:GetChildren

The below would print the name of all objects currently in Workspace when ran.

```luau
local children = workspace:GetChildren()

for i = 1, #children do
	print(i, children[i].Name)
end
```

GetDebugId

Returns a coded string of the debug ID used internally by Roblox.

Parameters

| scopeLength:[number](https://create.roblox.com/docs/luau/numbers) Default Value: 4 The scope length. |
|---|

Returns

The Debug ID string.

Returns a coded string of the debug ID used internally by Roblox. Note that:

- This item is protected. Attempting to use it in a [Script](https://create.roblox.com/docs/reference/engine/classes/Script) or [LocalScript](https://create.roblox.com/docs/reference/engine/classes/LocalScript) will cause an error.
- A debug ID is an ID used in debugging processes. It allows a debugger to read each instruction before an application processes it. All objects in Roblox act like processes and each run instructions (or 'code') that can be debugged if needed.
- This can be helpful for plugins which need to distinguish similar objects from one-another (such as objects that share the same name).

Code Samples

Instance:GetDebugId

```luau
print(workspace:GetDebugId()) --> 39FA_12
print(workspace:GetDebugId(10)) --> 39FA2FEF4D_12
print(workspace:GetDebugId(math.huge)) --> 12
```

GetDescendants

Returns an array containing all of the descendants of the instance.

Instance:GetDescendants():Instances

Returns
Instances

An array containing the instance's descendants.

This object method returns an array that contains all of the descendants of that object. Unlike [Instance:GetChildren()](https://create.roblox.com/docs/reference/engine/classes/Instance#GetChildren), which only returns the immediate children of an object, this method finds every child of the object, every child of those children, and so on.

Note that the returned array is not sorted in any particular order, so manual sorting (for example using [table.sort()](https://create.roblox.com/docs/reference/engine/libraries/table#sort)) is advised for sorting the descendants returned by this method. Also consdier the [QueryDescendants()](https://create.roblox.com/docs/reference/engine/classes/Instance#QueryDescendants) method to query descendants by a combination of selectors and combinators.

Code Samples

Instance:GetDescendants

GetDescendants is often used to do something to all the descendants that are a particular type of object. The code in this example uses GetDescendants and [Instance:IsA()](https://create.roblox.com/docs/reference/engine/classes/Instance#IsA) to find all of the parts in the workspace and turns them green.

```luau
local descendants = workspace:GetDescendants()

-- Loop through all of the descendants of the Workspace. If a
-- BasePart is found, the code changes that parts color to green
for _, descendant in pairs(descendants) do
	if descendant:IsA("BasePart") then
		descendant.BrickColor = BrickColor.Green()
	end
end
```

GetFullName

Returns a string describing the instance's ancestry.

Returns a string describing the instance's ancestry. The string is a concatenation of the [Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name) of the object and its ancestors, separated by periods. The [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel) (game) is not considered. For example, a [Part](https://create.roblox.com/docs/reference/engine/classes/Part) in the [Workspace](https://create.roblox.com/docs/reference/engine/classes/Workspace) may return [Workspace.Part](https://create.roblox.com/docs/reference/engine/classes/Workspace#Part).

When called on an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) that is not a descendant of the [DataModel](https://create.roblox.com/docs/reference/engine/classes/DataModel), this method considers all ancestors up to and including the topmost one without a [Parent](https://create.roblox.com/docs/reference/engine/classes/Instance#Parent).

This method is useful for logging and debugging. You shouldn't attempt to parse the returned string for any useful operation; this method does not escape periods (or any other symbol) in object names. In other words, although its output often appears to be a valid Luau identifier, it is not guaranteed.

Code Samples

Instance:GetFullName


[... middle omitted — see footer ...]


Check whether the instance has a given tag.

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to check for on the instance. |
|---|

Returns

true if the instance has the given tag, false otherwise.

This method returns true if the provided tag has been added to the object. You can add tags either in Studio in the [Properties](https://create.roblox.com/docs/studio/properties) window or at runtime with [AddTag()](https://create.roblox.com/docs/reference/engine/classes/Instance#AddTag).

IsAncestorOf

Returns true if an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) is an ancestor of the given descendant.

Code Samples

Instance:IsAncestorOf()

Demonstrates determining if one instance is the ancestor of another using [Instance:IsAncestorOf()](https://create.roblox.com/docs/reference/engine/classes/Instance#IsAncestorOf)

Workspace and SpawnLocation are ancestors of the SpawnLocation's decal. Workspace is an ancestor of SpawnLocation.

SpawnLocation and its decal are descendants of Workspace, not ancenstors. Decal is a descendant to SpawnLocation, not an ancestor.

```luau
local Workspace = game:GetService("Workspace")
local spawnLocation = Workspace.SpawnLocation
local decal = spawnLocation.Decal

-- These statements are true
print(Workspace:IsAncestorOf(spawnLocation))
print(Workspace:IsAncestorOf(decal))
print(spawnLocation:IsAncestorOf(decal))

-- These statements are false
print(spawnLocation:IsAncestorOf(Workspace))
print(decal:IsAncestorOf(Workspace))
print(decal:IsAncestorOf(spawnLocation))
```

IsDescendantOf

Returns true if an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) is a descendant of the given ancestor.

Returns true if an [Instance](https://create.roblox.com/docs/reference/engine/classes/Instance) is a descendant of the given ancestor.

Note that IsDescendantOf() cannot be used with a parameter of nil to check if an object has been removed.

See also [Instance:IsAncestorOf()](https://create.roblox.com/docs/reference/engine/classes/Instance#IsAncestorOf).

Code Samples

Instance:IsDescendantOf

```luau
local part = Instance.new("Part")
print(part:IsDescendantOf(game))
--> false

part.Parent = workspace
print(part:IsDescendantOf(game))
--> true

part.Parent = game
print(part:IsDescendantOf(game))
--> true
```

IsPropertyModified

Returns true if the value stored in the specified property is not equal to the code-instantiated default.

Parameters

| property:[string](https://create.roblox.com/docs/luau/strings) Name of the property to query. |
|---|

Returns

Boolean indicating whether the property is modified from its code‑instantiated default.

This method indicates whether a specific property has been modified from the code‑instantiated default. If called on an instance newly created via code ([Instance.new()](https://create.roblox.com/docs/reference/engine/datatypes/Instance#new)), this method will return false. If called on an object newly created by Studio workflows such as [Explorer](https://create.roblox.com/docs/studio/explorer) window insertion, the result may differ.

For example, querying the [BackgroundColor3](https://create.roblox.com/docs/reference/engine/classes/TextLabel#BackgroundColor3) property of a [TextLabel](https://create.roblox.com/docs/reference/engine/classes/TextLabel) inserted via the [Explorer](https://create.roblox.com/docs/studio/explorer) will return true, but querying the same property of a [TextLabel](https://create.roblox.com/docs/reference/engine/classes/TextLabel) created through [Instance.new()](https://create.roblox.com/docs/reference/engine/datatypes/Instance#new) will return false, assuming no other changes were made to its [BackgroundColor3](https://create.roblox.com/docs/reference/engine/classes/TextLabel#BackgroundColor3).

Note that this method only returns useful results for services and user‑creatable instances. Return values for system‑populated properties of instances like [PackageLink](https://create.roblox.com/docs/reference/engine/classes/PackageLink) is undefined behavior.

Also note that if this method returns true, styling will not affect the property because explicitly modifying a property takes precedence over styling it. To reset a property to its code‑instantiated default and allow styling on it, use [ResetPropertyToDefault()](https://create.roblox.com/docs/reference/engine/classes/Instance#ResetPropertyToDefault).

QueryDescendants

Returns an array containing all descendants of the instance that match the selector string.

Instance:QueryDescendants(selector:[string](https://create.roblox.com/docs/luau/strings)):Instances

Parameters

| selector:[string](https://create.roblox.com/docs/luau/strings) Selector string used to filter elements. |
|---|

Returns
Instances

An array of instances (empty if nothing matched the selector).

This object method returns an array that contains all descendants of the object that match the provided selector string. selector can include multiple selectors and combinators to match characteristics such as the class name, instance name, and hierarchy relationships, as well as specific values of instance properties and attributes. The selector grammar is similar to the one used in [StyleRule](https://create.roblox.com/docs/reference/engine/classes/StyleRule), with only a few differences regarding which parts of the grammar are supported or not.

#### Selectors

- ClassName — Matches instances of the specified class in a [Object:IsA()](https://create.roblox.com/docs/reference/engine/classes/Object#IsA) relationship.
- .Tag — Matches instances tagged with a [CollectionService](https://create.roblox.com/docs/reference/engine/classes/CollectionService) tag.
- #Name — Matches instances of a specific [Instance.Name](https://create.roblox.com/docs/reference/engine/classes/Instance#Name).
- [property = value] — Matches instances which have the specified property and that property has the specified value. Boolean, number, and string values are supported. Letters, numbers, _, and - can be used without putting the value in quotation marks.
- [$attribute] — Matches instances which have the specified [attribute](https://create.roblox.com/docs/studio/properties#instance-attributes) set.
- [$attribute = value] — Matches instances which have the specified attribute and that attribute has the specified value. Same limitations apply as for property selectors. If you want to check for the absence of an attribute, do not query it as nil; instead use the :not pseudo‑class as in :not([$attribute]).

Selectors can also be combined. For example, Model.Apple[$Variety = Fuji][$Flavor = 4] will match instances which are a [Model](https://create.roblox.com/docs/reference/engine/classes/Model) tagged as Apple and which have a Variety attribute equal to Fuji as well as a Flavor attribute equal to 4.

```luau
local Workspace = game:GetService("Workspace")

-- Get all MeshPart descendants
print(Workspace:QueryDescendants("MeshPart"))

-- Get all descendants tagged as "Fruit"
print(Workspace:QueryDescendants(".Fruit"))

-- Get all descendants with the name "RedTree"
print(Workspace:QueryDescendants("#RedTree"))

-- Get all descendants with CanCollide property set to false
print(Workspace:QueryDescendants("[CanCollide = false]"))

-- Get all descendants with a "FuelCapacity" attribute assigned
print(Workspace:QueryDescendants("[$FuelCapacity]"))
-- Get all descendants with a "FuelCapacity" attribute set to 75
print(Workspace:QueryDescendants("[$FuelCapacity = 75]"))
```

#### Combinators

Combinators let you mix basic selectors to match deeper hierarchy relationships.

- > — Matches instances that are direct children of the previous filter matches.
- >> — Matches instances that are descendants of the previous filter matches. This is the default first filter, meaning that SpotLight.Red is the same as >> SpotLight.Red.
- , — Specifies a list of multiple independent selectors for the descendant query. Only elements matching the filter are placed in the returned array; nil will not be included for non‑matches in a query list.

```luau
local Workspace = game:GetService("Workspace")

-- Get direct children of any Model that are tagged as "SwordPart"
print(Workspace:QueryDescendants("Model > .SwordPart"))

-- Get direct children which are a Part and are tagged as "Apple"
print(Workspace:QueryDescendants("> Part.Apple"))

-- Get descendants of any Model with an attribute "OnFire" set to true
print(Workspace:QueryDescendants("Model >> [$OnFire = true]"))

-- Get MeshPart descendants tagged as "SwordPart" OR with an attribute "OnFire" set to true
print(Workspace:QueryDescendants("MeshPart.SwordPart, MeshPart[$OnFire = true]"))
```

#### Pseudo-class selectors

- :not(complex-selector-list) — Allows selecting instances which do not match any of the selectors inside, effectively performing a negation of the selectors. Since the expression inside is a list of complex selectors, it's possible to filter based on multiple conditions.
- :has(relative-selector-list) — Allows selecting instances based on which instances they contain inside. The selector list is evaluated relative to each instance.
- :in-radius(studs, complex-selector-list) Selects instances within the specified number of studs. The selector list is evaluated against all instances matching the query. It's effectively evaluating a join.

```luau
local Workspace = game:GetService("Workspace")

-- Get all descendants which are NOT of class SpotLight
print(Workspace:QueryDescendants(":not(SpotLight)"))
-- Get all descendants which are NOT of class SpotLight OR PointLight
print(Workspace:QueryDescendants(":not(SpotLight, PointLight)"))
-- Get all descendants which do NOT have an attribute "OnFire"
print(Workspace:QueryDescendants(":not([$OnFire])"))
-- Get all descendants EXCEPT children of a Model tagged as "SwordPart"
print(Workspace:QueryDescendants(":not(Model > .SwordPart)"))

-- Get descendants which contain a Tool instance as their own descendant
print(Workspace:QueryDescendants(":has(Tool)"))
-- Get MeshPart descendants which contain a direct child tagged as "SwordPart"
print(Workspace:QueryDescendants("MeshPart:has(> .SwordPart)"))

-- Get MeshPart descendants with direct children NOT of SurfaceAppearance or Texture class
print(Workspace:QueryDescendants("MeshPart:has(> :not(SurfaceAppearance, Texture))"))

-- Get Fireball Models within 10 studs of a HumanoidRootPart (Players or NPC's)
print(Workspace:QueryDescendants("Model.FireBall:in-radius(10, Model:has(>
  Part#HumanoidRootPart))"))
```

RemoveTag

Removes a tag from the instance.

Instance:RemoveTag(tag:[string](https://create.roblox.com/docs/luau/strings)):()

Parameters

| tag:[string](https://create.roblox.com/docs/luau/strings) The tag to remove from the instance. |
|---|

Returns
()

This method removes a tag from an instance. It will not throw an error if the object does not have the tag. Successfully removing a tag will fire a signal created by [CollectionService:GetInstanceRemovedSignal()](https://create.roblox.com/docs/reference/engine/classes/CollectionService#GetInstanceRemovedSignal) with the given tag.

Note that when tagging an instance, it's common...

──────── [TRUNCATED] ────────
Showing 33,517 chars (head) + 11,244 chars (tail) of 50,000 total clean characters.
Full text saved to: ~/.hermes/profiles/0c57620ed75eb45fea695d30e306d8442ddb35928dfcda81a18a2aa49d996d19/cache/web/create.roblox.com-e452dccf37.md
To read the omitted middle: read_file path="~/.hermes/profiles/0c57620ed75eb45fea695d30e306d8442ddb35928dfcda81a18a2aa49d996d19/cache/web/create.roblox.com-e452dccf37.md" offset=622 limit=200  (the file is the complete page; raise/lower offset to page through it).
─────────────────────────────
