# Techniques from Tesker video series (curated)

Field-tested bypass/automation patterns distilled from tutorial videos. Each entry: technique -> mechanism -> when to use.

## 1. UI/GUI anti-cheat detection & bypass
- Game scans PlayerGui/CoreGui for foreign ScreenGui (labels/textbox fingerprinting).
- Bypass: host script UI in `gethui()` instead of CoreGui/PlayerGui - not scanned by these detectors.
- Detection method #2 (checking visible UI traits) exists but is unreliable - assume method #1 (instance scan) first.

## 2. Actor scripts / Parallel Luau (hidden logic)
- Devs hide logic in Actors (Parallel Luau): separate thread, invisible to main thread state.
- Enter via `getactors()` (initialized actors) + `run_on_actor(actor, fn)`; detect parallel state with `isparallel`.
- Functions/tables under an actor are NOT reachable from the main thread - access them from within the actor context first, then hook/modify there.
- CRITICAL: hooks on the main thread do NOT catch calls made inside an actor. If a bypass works but detection persists, suspect actor-resident logic.
- Actor -> main thread needs explicit Communication Channels (SharedTable/Bindables actor pattern); actor cannot see main-thread changes.

## 3. Server handshakes (anti-cheat reporting)
- Killing/disabling the anti-cheat is NOT enough: the server expects valid periodic reports (handshake). Silence itself flags.
- Procedure: locate AC -> identify the SPECIFIC function generating/validating the handshake -> SPY on it first (observe real inputs/outputs) -> hook so output MATCHES what the server expects (replay healthy format, never return random/false).
- Maps to Adonis-style setups: hook Detected/Kill AND keep the reporting remote's normal traffic intact.

## 4. Dehashing obfuscated remotes
- Some games rename Remote* to hashes. Mapping lives in the wrapper ModuleScript.
- Procedure: read the module's Source (getloadedmodules -> Source/decompile) or CALL the wrapper function and observe which remote it returns -> build table hash->semantic name -> use semantic names thereafter.

## 5. getgenv() vs _G for state
- Globals in the normal Roblox env (`_G.x`) are visible to anti-cheat memory scans; `getgenv()` is executor-private and invisible.
- Store bypass flags/state in getgenv, never _G.

## 6. Overwriting globals via getsenv
- `getsenv(localScript)` returns the script's environment; assigning `getsenv(s).FuncName = repl` replaces the global-as-local the script calls by name.
- Cheaper than hookmetamethod for functions referenced by name inside one script; alternative when getgc table-scanning fails (e.g. Adonis Detected/Kill).

## 7. getgc-based value modification (gun-mod pattern)
- getgc(true) -> filter functions by tight conditions: Name + number of Params + Constants content. Loose matching modifies the WRONG function (thousands of objects).
- Then debug.setupvalue/setconstant to change held values (damage, ammo, flags).

## 8. Physical trigger automation (official paths)
- `fireproximityprompt(pp)`: fires ProximityPrompt without being near; find via workspace:GetDescendants filter on ProximityPrompt/ActionText. Client-side HoldDuration/Enabled can be tweaked but SERVER cooldown/range stays authoritative.
- `firetouchinterest(part1, part2, 0 then 1)`: simulate touch (0=on, 1=off) for Touched-driven checkpoints/finish lines. Prefer real physics path when the server validates travel.
- `fireclickdetector(cd, dist?, ev?)`: ClickDetector equivalent.

## 9. Recon loader (field-tested template, per game)
- Rantai baca script per instance: `Source` (kalau readable) -> Luacid runtime decompile -> `getscriptbytecode` base64 (fallback, decompile offline di agent). Kirim ketiganya sebagai payload berbeda; jangan asumsikan Source terbuka (banyak game proteksi). `getscriptbytecode` return NIL (bukan error) untuk script tanpa bytecode (sunc docs) — cek nil langsung, tanpa pcall.
- Load Luacid di loader: `loadstring(game:HttpGet("https://luacid.dev/script.lua"))()` lalu pakai global `decompile(script)`; cek sukses sebelum mengandalkan.
- Struktur loader: bypass preloader (xpcall silent) -> task.spawn background work -> env probe -> summary (remote map + Actor + hierarchy counts) POST duluan -> dump scripts batched (8-10/batch, 0.3s jeda).
- Executor `request` sering gagal kirim JSON besar satu kali - batch kecil + jeda; `HttpService:JSONEncode` di sisi executor.
- Base64 encode bytecode: WAJIB `crypt.base64encode` (standar executor). HttpService TIDAK punya Base64Encode - dan indexing member yang ga ada di HttpService THROW (bukan nil), jadi jangan cek nil dari HS. Cek type(crypt)=="table" dulu, tanpa pcall.
- Filter target dump: container game saja (skip engine Rbx*/CoreScript), dedupe FullName. JANGAN filter ukuran — file kecil = logic penting (lihat pitfall filter ukuran di bawah).
- **PITFALL FILTER UKURAN (terbukti mahal): skip <2KB menciptakan blindspot — file kecil (Config/Constants/Utils) justru berisi validasi & payload shape yang dibutuhkan saat emulate.** Kalau payload remote gagal dan controller-nya ga ada di dump, cek dulu apakah file-nya ke-filter ukuran sebelum berasumsi tidak ada. Mode BRUTAL saat user minta struktur lengkap: enumerasi SEMUA LocalScript+ModuleScript (PlayerScripts, PlayerGui, ReplicatedStorage, workspace, StarterPlayer, StarterGui, Lighting, getnilinstances), nol filter ukuran, kirim dulu daftar path lengkap (audit enumerasi) lalu verifikasi dump vs daftar 1:1 — coverage dinyatakan dari enumerasi penuh, bukan dari yang lolos filter.
- Luacid runtime dapat return string komentar (failure note) alih-alih source - cek head result BUKAN `--` komentar sebelum menganggapnya source valid; kalau bukan source, jatuh ke bytecode b64.
- Offline decompile (agent): decode b64 -> `curl -X POST https://api.luacid.dev/decompile -H 'Content-Type: application/octet-stream' -H 'User-Agent: Mozilla/5.0' --data-binary @script.luac` -> text/plain source. WAJIB User-Agent browser — request tanpa UA (python urllib default, curl default) dibalas 403 Forbidden. Teruji ratusan file.
- Setelah decompile: enumerasi aksi multiplexer = grep `InvokeServer` di semua file hasil decompile; tiap match = satu pasangan (ActionName, payload shape) siap dipakai emulate.
- Order dump GEDE DULU (sort desc by size): file penting mendarat paling awal, aman saat sesi putus; hasil verifikasi lapangan: game open-world 42.790 'script' mentah -> 27 file bernilai setelah filter + dedupe.

## 11. RemoteFunction multiplexer (pola server modern)
- Game modern sering memakai SATU RemoteFunction (mis. `PlayerAction`) sebagai multiplexer semua aksi - nama aksi ada di payload, bukan di nama remote.
- Konskuensi recon: nama remote TIDAK mengungkap sistem; pelajari payload dari kode client asli (decompile caller) sebelum emulate, danobservasi pemanggilan asli via getconnections/hook __namecall satu sesi.
- Kelebihan utk dev: satu titik rate-limit + sanity check; kelemahan utk exploiter: pola payload bisa dipelajari dari client.

## 12. Vehicle control (auto-drive pattern)
- Game berbasis kendaraan pakai VehicleSeat (sering bernama "DriverSeat"): kontrol fisik client = set `seat.ThrottleFloat` / `seat.SteerFloat` langsung di LocalScript - jalur fisik resmi, bukan remote curang.
- Seat detection: `humanoid.SeatPart` (ikuti pola game decompiled; poling via `GetPropertyChangedSignal("SeatPart")`). JANGAN cari VehicleSeat di character descendants - motor bukan anak character, hasil selalu nil walau sudah duduk.
- SEBELUM reimplement auto-drive, cek apakah game punya sistem bawaan: decompile `*Controller` di PlayerScripts (AutoDriveController/SeatController/JobController). Game ship otomasi lengkap (pathfinding RoadGraph, lane offset, traffic avoidance, pickup/dropoff routing) yang cukup diaktifkan lewat attribute client - contoh terbukti: `lp:SetAttribute("AutoDrive", true)` -> game nyetir sendiri via VehicleInputController internal (TouchThrottle/TouchSteer/KeyBrake). Menyalakan saklar milik game > reimplement; scan filter dump <2KB bisa melewatkan controller ini - pastikan controller besar ikut terdump.
- Auto-steer: sudut antara `hrp.CFrame.LookVector` dan arah target (XZ plane) -> `SteerFloat = clamp(angle*1.5, -1, 1)`; kurangi throttle saat angle besar.
- Target route sering SUDAH ada di config client (RaceConfig.Checkpoints: Position + radius) - baca config dulu sebelum menghitung path sendiri.
- Speed limit server-side (config RIDE_LIMITS) tetap berlaku - auto-drive hanya pengemudi otomatis, bukan speedhack.

## 13. Ragdoll & crash detection (gerak fisika kendaraan)
- Sebelum terbang/drive via velocity (vfly-style), GREP dumps untuk sistem ragdoll: `Ragdoll*` (Config/Signal/Rig), `DeathWobble`, `Burnout*` — game racing modern punya detektor crash.
- Trigger umum (contoh terbukti RagdollConfig): deceleration kagetan (`CRASH_DECEL` studs/s², `CRASH_MIN_SPEED`), barrier hit (`BARRIER_SPEED_WRECKED`). CFrame teleport & lerp agresif melampauinya -> karakter terlepas seat / ragdoll.
- Kill-switch resmi sering ada: attribute global (mis. `ReplicatedStorage:GetAttribute("RagdollEnabled") = false`) dicek `IsEnabled()` client-side + `humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll/FallingDown, false)`.
- Pola gerak aman: BodyVelocity (MaxForce besar) + BodyGyro (P~100000, D~5000) di SeatPart kendaraan (bukan HRP) -> karakter ikut via SeatWeld. Velocity di-lerp halus (akselerasi di bawah threshold crash, k=dt*0.5 terbukti; dt*4 -> ragdoll). Stop: lerp ke 0 bertahap baru Destroy.
- JANGAN anchor part kendaraan/karakter: anchor motong SeatWeld -> karakter hantu jalan sendiri, motor ditinggal.
- Raycast tanah WAJIB exclude seluruh parent chain kendaraan (`while up and up ~= workspace`) — cuma exclude 1 model masih kena part sendiri -> clamp tanah terus dorong naik ke langit.
- Ghost ala user: CanCollide KENDARAAN tetap ON (biar trigger gerbang/checkpoint), matikan CanCollide hanya part lain (karakter).

## 14. NexusUI (OrbitalWhitelist/Nexus-UI) API benar
- `NL:CreateWindow({ Title, Size = Vector2.new(w,h), Keybind })` — TIDAK ada `:Window()` / `SizeUi`.
- `win:Tab(nama, icon)` POSITIONAL (bukan table); `tab:Section(teks)` positional.
- `Toggle` & `Slider` ada di **Tab**, BUKAN di Section: `tab:Toggle({Name, Default, Callback})`, `tab:Slider({Name, Min, Max, Default, Increment, Callback})`.
- Icon valid (dari dds): info, chart-column, wheat, trophy, motorbike, map-pin, users, settings. Icon asing bisa error.
- Bungkus pcall dengan RETURN error value lalu `warn` — pcall tanpa err print = UI blank tanpa jejak.
- UI otonom (toggle/slider) taruh di paling atas script sebelum logic sesi/sessionId — kalau di dalam branch, UI baru muncul saat branch terpenuhi.
- UI toggle harus BISA MENGULANG flow: bungkus flow utama farm jadi named function + flag running, toggle ON = restart flow (reset state internal: sessionId, finished), toggle OFF = hentikan loop (`and running` di kondisi while). Flow sekali-jalan via task.spawn tanpa re-entry = toggle habis mati ga ngapa-ngapain.

## 15. URUTAN WAJIB saat user lapor physics bug (belajar dari farm aktivitas)
- SEBELUM brute-force mode gerak: GREP dumps utk code fisika terkait game itu (pola nama: Ragdoll*, DeathWobble, Burnout, *Feel, crash detector, *Resistance, *Hold, PhysicsConfig, MovementConfig). Jawaban "ada logic resmi" (config/attribute kill-switch) jauh lebih terkonfirmasi daripada eksperimen CFrame berulang.
- Deteksi jenis game (kendaraan/fighting/parkour dll) dari dumps dulu, lalu cari SISTEM fisika yang khas jenis itu — contoh konkrit di game motor: SeatPart + Vehicles folder + race zones → bedah fisika & race flow sebelum nulis farm. Kata "race" di contoh = CONTOH, bukan syarat; prinsip berlaku untuk sistem fisika apapun.

## 16. Deep-analyze hierarchy DULU sebelum nulis farm (visualisasi utama)
- User preference eksplisit: visualisasikan dulu MAU BIKIN APA (flow 1-2 kalimat + langkah), baru bedah game utk tiap langkah, baru nulis. Jangan coding dulu analyzing belakangan.
- Farm kompleks = fase-fase yang masing-masing harus di-recon. Pola umum (contoh dari farm kendaraan di game balap motor): masuk ke sistem (duduk/spawn/trigger) -> cek/siapkan state milik player -> jalankan aktivitas via flow resmi game (remote/config) -> watchdog (STALL DETECTOR: ga gerak >N detik -> re-init), limit waktu acak per aktivitas, fallback manual tracking.
- Contoh konkrit farm kendaraan: 1. auto-duduk motor, 2. auto cek/spawn motor, 3. auto race: ke area race, start via remote, checkpoint, stall detector, limit waktu acak (ala DDS), fallback manual CFrame.
- Contoh fakta mahal belajar: checkpoint gagal setelah 1 (stall) karena mode gerak salah + ga ada stall detector -> sejak awal harus ada watchdog.
- Agent reasoning rendah (model tergantung user) = SEMAKIN WAJIB deep-analyze terdokumentasi di file, bukan di kepala. Keputusan dari dump, bukan dari sampel (P9).

## 17. Agent-generated features (dari reasoning logic game)
- User ingin agent bisa BIKIN FITUR SENDIRI tanpa masukan user, dari logic game yang dianalisis: setelah recon, usulkan fitur yang system game support (attribute client, config bawaan, event resmi) dan buktikan dari decompiled code sebelum implement.
- Kontra: agent reasoning lemah + user ga paham struktur game = muter-muter. Solusi: agent WAJIB menjelaskan temuan struktural ke user dengan bahasa sederhana (kayak penjelasan vfly yang berhasil karena user paham lalu ngetes) - explain-then-confirm loop, bukan silent trial-error.

## 18. Capture payload tanpa hook (prioritas)
- Saat payload remote ga ketemu di dump (controller ke-filter), URUTAN: (1) user remote-spy manual = paling aman nol tampering, (2) Cobalt file-logs (writefile, kirim file log ke agent), (3) re-dump ter-target, (4) hook __namecall = terakhir, risiko kick ACLI. Jangan langsung hook.
- **KRUSIAL Warp framework (terbukti lapangan): byte ID channel = ATTRIBUTE server di remote Reliable** — server memasang `Reliable:SetAttribute("NamaChannel", id)` sekali per SERVER session. Resolve runtime: attribute `Reliable:GetAttribute("NamaChannel")` = SNAPSHOT BASI, bukan id live — penyebab pergeserannya (counter registrasi di dalam server) TIDAK bisa dipastikan dari client dan TIDAK perlu dipastikan: yang terukur empiris adalah id live BERGESER dari attribute (dua sesi beda: attr 48->aktif 51, attr 47->aktif 50, delta +3). Kalau mekanisme tertentu ga bisa diverifikasi dari docs/client, nyatakan pola terukurnya, jangan ceritakan mekanisme dalamnya. Tembak kandidat attr..attr+4; untuk fire sekali (spawn dll) kandidat diuji SATU-SATU dengan verifikasi hasil antar fire (motor muncul = byte pemenang, dicatat + delta) supaya tidak iterasi ulang. Semua channel Warp (termasuk RaceSessionAction) kena penyakit yang sama — brute delta di SEMUA channel, bukan cuma spawn. JANGAN hardcode byte. Wrapper `Warp.Client(...):Fire()` = fallback, dan arg PERTAMANYA = flag reliable, baru payload (`Fire(true, model, area)`) — salah urutan = payload bolong (terbukti).
- Payload Warp Reliable = { { entry1, entry2... } } (batch list); wrapper Fire(reliable?, ...args) = 1 entry.
- Contoh terpetakan dari lapangan (game balap motor, payload, bukan byte) — pola umum: channel spawn kendaraan {model, "NamaArea"}; channel aksi sesi {"create"/"join"/"start", config}; teleport = payload kosong {}; join-alt {"NamaZone"} nama zone; channel setting "status"; perf telemetry {zone,frames,instances,hitchGC,memMb,fx} id kecil; Request = query/ack dengan pairing id.
- Auto-spawn pattern: cek `humanoid.SeatPart` dulu; jangan skip spawn karena 'model motor lama masih ada di folder' (bangkai motor hancur = false positive, bikin respawn gagal) — fire spawn selalu, biarkan server urus duplikat/ganti; wait motor mendarat, delay beberapa detik untuk UI game loaded, baru `seat:Sit(humanoid)`.
- Payload spawn biasanya berisi arg AREA yang divalidasi terhadap daftar di Config (mis. `Config.Areas = { Dealership, Customization }`). Kalau muncul log `Invalid area: <X>`, baca daftar area valid dari Config di dump dan CYCLE area kandidat sampai objek muncul — nilai area dari spy lama bisa sudah tidak valid di build baru.
- Warp logger bawaan: `ClientProcess.logger(NAMA, store, opt)` + `CP.getlogs(NAMA)` — key = NAMA CHANNEL STRING, bukan id angka. Hanya mencatat METADATA (counts, reliable/unreliable), BUKAN isi payload — cocok untuk peta traffic, ga cocok untuk capture payload.
- Telemetry dari executor ke agent: gunakan URL tunnel publik — alamat localhost agent (127.0.0.1:PORT) tidak terjangkau dari client game dan pengiriman gagal senyap di dalam pcall (0 terkirim tanpa error).
- Cobalt (notpoiu): repo utama private; reupload Wortexios/CobaltSpy/Cobalt = source utuh 467KB; punya bypass AC modular (Adonis: scan getreg thread source .Core.Anti/.Plugins.Anti_Cheat -> coroutine.close + hook semua fn Detected jadi yield+wait(9e9)); toggle "AnticheatBypass" di settings harus ON (default false); file logs = workspace/Cobalt/Logs/*.log via writefile - jalur tanpa server.

## 20. Bypass anticheat: pola FREEZE, bukan lawan (dari bedah Cobalt)
- Remote spy siap pakai: Cobalt (runtime spy monitor+intercept in/out, replay, block). Repo aslinya bisa jadi private — cari reupload raw .luau (467KB, bundled framework 'wax') sebelum menulis spy sendiri.
- Cobalt punya modul bypass anticheat bawaan (per-AC module {Name, Game, Detect(), Bypass()}; Game="*" = general purpose, placeId khusus = dedicated) tapi TERGANTUNG TOGGLE di settings (default OFF) — spy kedeteksi walau pakai Cobalt kalau toggle tidak dinyalakan. Cek setting dulu sebelum menulis bypass sendiri.
- Pola Adonis bypass (terbukti di source Cobalt): Detect = scan getreg() THREADS dengan source `.Core.Anti` / `.Plugins.Anti_Cheat`; Bypass = (1) coroutine.close semua thread anticheat, (2) filtergc cari table berisi `Detected` + `RLocked`, (3) hook SEMUA fungsi Detected -> `coroutine.yield() + task.wait(9e9)` — FUNGSI DETEKSI DIBEKUKAN (tidur selamanya, tanpa crash), bukan dilawan verdict manual.
- PITFALL: meng-hook detector sentral dengan verdict hasil tebakan MEMATIKAN fitur game yang dia jaga — semantik return-nya harus dibuktikan dari decompiled code, bukan dikira-kira (terbukti: hook detector yang mengembalikan nilai salah bikin spawn/UI game mati). Kalau semantik tak diketahui, freeze (yield+wait 9e9) lebih aman daripada return konstanta.
- Block kick SAJA tidak cukup: anti-tamper modern punya enforcement non-kick (blokir fitur game). Dan hook metatable GLOBAL buta terhadap proxy metatable PER-INSTANCE (traps di metamethod tertentu per remote/instance) — deteksi lewat proxy trap tetap terlihat walau hook global terpasang.
- Spy = pencatat detection-only (FireServer/InvokeServer/OnClientEvent), tanpa bypass di dalamnya — user menguji bypass-nya sendiri terpisah; spy tetap merekam jujur apa yang terjadi.

## 18b. Pipeline dump BRUTAL (fire-and-forget, terbukti lapangan)
- USER BISA TINGGALKAN GAME setelah upload selesai: decompile lanjut di server agent, bukan di Roblox. In-game cuma capture tercepat. Script boleh dibiarkan jalan berjam-jam.
- In-game: SOURCE dulu (instant, d.Source), sisanya getscriptbytecode b64; LUACID RUNTIME DI-BUANG (sumber lambat — nunggu per file).
- Base64: `crypt.base64encode` (lihat aturan base64 di §9) + assert jelas kalau executor ga punya.
- RESUME: tiap batch sukses -> appendfile progress (daftar path) di executor workspace; exec ulang = skip yang sudah terkirim. Dedupe 2 lapis: resume-set in-game (per path) + md5 manifest di worker server. Angka dump mentah yang membesar antar exec = normal (file sama kekirim ulang) — jangan dianggap anomaly.
- Enumerasi wajib SEMUA kontainer + getnilinstances, NOL FILTER UKURAN (filter 2KB = blindspot: file kecil Config/Utils justru berisi validasi & payload shape). Coverage diukur dari enumerasi penuh vs list terkirim 1:1, bukan dari subset.
- VISIBILITAS: print per file yang diproses (path + via + ukuran) — user menonton console buat diagnosa. Jangan bungkus step non-network dengan pcall: error muncul = posisi bug ketahuan langsung; pcall menyembunyikan = stuck tanpa jejak.
- SATU-SATUNYA pcall yang diizinkan: POST network — error jaringan transient (timeout) ga bisa dideteksi tanpa try-catch dan ga boleh membunuh run semalaman. Pola: batch KECIL (3 file), retry 5x dengan jeda naik (3-5s), tiap gagal di-print dengan alasannya; kalau semua attempt gagal -> catat nama file batch ke file `*_failed.txt` lalu LANJUT ke batch berikutnya (jangan stop). File gagal ga masuk progress -> otomatis di-retry saat exec berikutnya.
- Bump string versi di label print setiap patch loader — label stale bikin user meragukan apakah fix-nya sudah live (md5 tunnel vs lokal = bukti sah, tunjukkan saat diragukan).
- Anti-AFK opsional (VirtualUser saat Idled); user biasanya punya tool sendiri — tanya/ikuti pilihannya.
- Worker server (agent): watch folder dump -> decode b64 -> POST luacid octet-stream -> simpan .lua + manifest md5. User tinggal tanya agent progres, tanpa buka Roblox.
- Pitfall worker: "worker hidup tapi ga ada output" itu USUALLY = selesai semua (dedupe md5 bikin angka dump mentah >> jumlah unik), bukan hang. DIAGNOSA DULU sebelum restart: bandingkan manifest done vs md5 unik file dump — kalau sama, pekerjaan tuntas. Kalau beneran hang di satu request besar: restart worker (manifest = resume).

## 19a. Validasi progres race/aktivitas (bukti lapangan, pola umum)
- Progres race/aktivitas SERING dihitung penuh di SERVER: client ga ngirim apa-apa saat lewat milestone — server deteksi fisik (Touched part checkpoint) lalu nulis ATTRIBUTE ke Player (`checkpoint`, `lap`, `lastPassedCheckpoint`, `bestLapTime*`, `place`). Konsekuensi: farm ga perlu fire remote mid-aktivitas; cukup gerakkan fisik kendaraan melewati milestone BERURUTAN. Verifikasi progres farm real-time via AttributeChangedSignal attribute tersebut (bukan asumsi).
- Milestone wajib berurutan (assert urutan di utility game, mis. `getCheckpoints`); teleport yang bolong 1 milestone = progres ga maju = kelihatan stall (bukan ketahuan, cuma gagal). Ada juga `maxTimeBetweenCheckpoints` — farm yang diam/di-snap terlalu lama di satu titik kena DNF; stall watchdog harus reset PACE, bukan cuma snap ke waypoint.
- Snap CFrame antar milestone (bukan tween/lerp) sering lebih stabil untuk kendaraan client-authoritative (physics dikendalikan client, posisi direplikasi; server cuma validasi milestone + waktu): lompatan fisik ga memicu crash-detector decel, tapi WAJIB mendarat DI/dekat part milestone satu beat supaya Touched server ke-register (snap yang nembus part 1 frame kadang ga fire) + pace wajar di bawah waktu leaderboard manusia.
- GERAKAN MODEL (terbukti mahal): nulis property part CFrame (`seat.AssemblyCFrame`/`seat.CFrame`) bisa DITIMPA physics/ownership - snap gagal senyap. Pakai `Model:PivotTo(cf)` (method PVInstance/Model, geser seluruh model + pengendara ikut). VERIFIKASI SETELAH SNAP (print jarak, retry) - jangan percaya tanpa bukti.
- WORKFLOW CARI API (sumber dokumen resmi): (1) tentukan TIPE instance dari dump/hierarchy (motor = Model, seat = VehicleSeat, dst); (2) buka reference engine resmi: create.roblox.com/docs/reference/engine/classes/<Tipe> - baca PROPERTIES vs METHODS (contoh terbukti: docs BasePart hanya melist `CFrame`, BUKAN `AssemblyCFrame` - AssemblyCFrame ada di runtime/API dump Studio tapi ga di docs web; jangan jadi sumber ke documentation yang ga tercantum); (3) API executor (getscriptbytecode, crypt.base64encode, hookfunction) BUKAN di dokumen engine - cek docs executor (gitbook sunc dll); (4) selalu cek parent class (rantai bener: Model extends PVInstance extends Instance; BasePart juga extends Instance, PARTIKULAR di bawahnya Part/MeshPart/VehicleSeat) - method/property bisa ada di ancestor. Skill ini TIDAK menyimpan listing API engine - selalu rujuk dokumen resmi, jangan hafalan. Jangan lupa AssemblyLinearVelocity = zero tiap snap biar physics ga ngebut sendiri.
- Untuk pindahin kendaraan multipart, `Model:PivotTo(cf)` JAUH lebih andal daripada `seatPart.AssemblyCFrame = cf` — PivotTo geser seluruh model sekaligus (weld/posisi part konsisten, tahan koreksi physics), bekerja dengan/atau tanpa pengendara. Snap per-part tunggal bisa gagal senyap (posisi langsung dikoreksi balik physics) — WAJIB verifikasi jarak setelah snap (print jarak aktual, retry 2-3x, warn kalau tetap) sebelum melanjutkan flow yang bergantung posisi.
- Reward/payout dihitung server saat aktivitas selesai dan dibroadcast balik (result container berisi cash/multiplier/place/time) — GA ADA channel client->server yang memicu payout; emulate flow resmi sampai finish, jangan cari remote payout.
- Rate-limit sisi game: cooldown antar aktivitas via attribute player (mis. RaceCooldownUntil) + Warp Util.RateLimit — farm harus baca attribute cooldown sebelum mulai siklus berikutnya.
- Retoggle/re-exec saat aktivitas jalan = RESUME, bukan mulai baru: deteksi sesi aktif via tag/attribute player (mis. tag InRace / checkpoint>0), lalu langsung lanjut gerak dari posisi sekarang — bikin sesi baru saat sesi lama hidup menabrak cooldown & menggandakan state. Auto-loop pasca-finish (tunggu kecil + cek toggle) = farm AFK beneran; toggle OFF harus tetap bisa menghentikan loop.
- sessionId dari broadcast board = WAJIB filter host (entry[1] == LocalPlayer): board berisi session pemain LAIN; tanpa filter, farm tembak join/start ke session orang sebelum race sendiri dibuat. Fallback bila host bukan instance player: cocokkan zoneId di config entry dengan zone target.
- Aktivitas berbasis zona sering butuh kendaraan/player FISIK di dalam zona sebelum action remote dihormati ("Drive in to race"): CFrame create/join di luar zona = ditolak senyap. Snap kendaraan ke area start dulu, baru fire flow resmi.
- Anti-cheat jejaknya jelas walau dump client-only: validator server terlihat dari attribute yang ditulis + throttle/rate-limit di kode client — rancang farm agar pace di bawah waktu manusia normal (di bawah leaderboard top rank) dan jangan spam action remote.
- Nama menyeramkan bukan bukti anti-cheat: VERIFIKASI dengan baca source sebelum takut/avoid. Kasus nyata: semua kemunculan 'ACLI' ternyata false positive atribut UI `IsAClippedClone` (clipping) — bukan sistem anti-tamper sama sekali.

## 19. Server-side reality (devforum consensus)
- Client-side AC (memory check, CoreGui scan, client kick) semuanya spoofable; dev modern asumsikan client tampered + validasi server.
- Server-side movement validator + remote type/sanity check + rate limit = batas nyata eksploitasi client - klasifikasi request C (infeasible) untuk menembusnya, bukan coba-coba.
- Handshake deterministik (salt -> byte sum + menit-epoch -> Random.new(seed)) pecah total karena salt ada di client yang bisa didecompile.
- Sejak security capability, client tidak bisa referensi CoreGui - deteksi GUI lama melemah sendiri.

## 21. Pillar API Model/PVInstance (verified docs, fokus executor-agent)
Sumber tunggal: create.roblox.com/docs/reference/engine/classes/Model + PVInstance (parent Model — method bisa warisan ancestor).
- **Properties**: PrimaryPart = part acuan pivot (motor welded yang bisa gerak biasanya set ini — cek dulu buat paham pivot); WorldPivot = posisi pivot world (baca posisi model); Scale = EDITOR-ONLY ga bisa dari script; LevelOfDetail/ModelStreamingMode = streaming (motor "hilang" di client jauh).
- **Methods**: :PivotTo(cf) = gerak instant seluruh model + pengendara ikut (senjata utama teleport — nulis property CFrame part seperti seat.AssemblyCFrame bisa ditimpa physics, snap gagal senyap); :GetPivot() = baca posisi/rotasi model (WAJIB buat verifikasi setelah snap — print jarak, jangan percaya tanpa bukti); :MoveTo(pos) = gerak halus non-instant; :GetBoundingBox() / :GetExtentsSize() = ukuran+facing buat snap aman ga nyangkut tanah; :ScaleTo = scaling runtime.
- Workflow: tentukan TIPE instance dari hierarchy -> buka docs tipe itu -> bedakan property vs method -> cek parent class -> API executor (crypt, getscriptbytecode) bukan di docs engine (cek docs executor). Skill ini TIDAK menyimpan listing API engine.

## 22. Peta class hierarchy Roblox (verified docs) — dasar bacanya agent
Peta SEMBILAN titik ini cukup untuk 90% pekerjaan executor; sisanya turunan. Semua terverifikasi di create.roblox.com/docs/reference/engine/classes/<Nama> — satu halaman per class, listing lengkap property/method/event/benangparentnya.
- **Instance** (akar SEMUA): property generik (Name, Parent, ClassName, Attributes via Get/SetAttribute); methods navigasi (:FindFirstChild, :WaitForChild, :GetDescendants, :IsA, :GetService di game/sandbox); events (ChildAdded, AncestryChanged). KELAS INI WAJIB dikuasai — semua class lain mewarisinya.
- **PVInstance** extends Instance: perantara untuk "benda fisik" — warisan :PivotTo/:GetPivot. Tidak bisa diinstansiasi langsung.
- **Model** extends PVInstance: kumpulan part + pivot (PrimaryPart, WorldPivot, :PivotTo, :GetBoundingBox). Kendaraan/karakter/bangunan = Model.
- **BasePart** extends Instance (SAUDARA Model, bukan parentnya!): benda fisik satuan — Position, CFrame, Anchored, CanCollide, Velocity/AssemblyLinearVelocity, :GetTouchingParts. Turunan: **Part** (blok dasar), **MeshPart** (mesh), **VehicleSeat** (duduk kendaraan — Occupant, :Sit(humanoid), SeatPart di Humanoid).
- **Humanoid** extends Instance: state karakter — :MoveTo, :Sit, Health, WalkSpeed, SeatPart, events StateChanged. Karakter player punya ini.
- **Player** extends Instance: pengguna — Character (Model-nya), :GetAttribute, PlayerGui, Backpack. LocalPlayer dari Players.
- **Workspace** extends Model: dunia fisik live. BasePart harus di Workspace (atau turunannya) biar direplikasi.
- **ReplicatedStorage / ServerStorage**: container script non-fisik; remote & module untuk klien biasanya di ReplicatedStorage (bisa dibaca client).
- **RemoteEvent / RemoteFunction** (extends Instance): jembatan client<->server — :FireServer / :InvokeServer dari client, OnClientEvent / OnClientInvoke dari server. Inti semua "tembak aktivitas".
- Datatype (di docs bagian datatypes, bukan class): **CFrame** (posisi+rotasi, CFrame.new/lookAt), **Vector3** (posisi/arah), **Enum** (kumpulan konstanta). Baca docs datatypes juga — half pekerjaan snap/CFrame ada di sini.

## 23. Mandiri: selalu cek dokumentasi sendiri (anti hafalan)
- MANDIRI BERARTI: sebelum pakai/menyarankan API apa pun, agent (atau user) BUKA halaman docs class-nya dan verifikasi: (1) nama persisnya ada di listing, (2) tipe (property/method/event), (3) parent class-nya. HABIT: "instance ini apa classnya? -> buka docs class itu -> baca listingnya -> baru tulis kode". Bukan dari ingatan, bukan dari jawaban lain, bukan dari AI lain tanpa sumber.
- Halaman docs resmi: create.roblox.com/docs/reference/engine/classes/<Nama> (dan .../datatypes/<Nama>). Kalau sebuah API GA ADA di halaman itu = anggap ga ada (contoh terbukti: AssemblyCFrame, yang ada di API dump Studio tapi BUKAN di docs web — runtime mungkin punya, tapi kalau ga terdokumentasi, ga dijamin dan ga boleh jadi dasar rekomendasi).
- PAHAMI KONSEP, bukan hafal nama: bedakan (a) PROPERTY = nilai yang dibaca/ditulis (bisa ditimpa physics!), (b) METHOD = aksi atomik dijalankan game engine (biasanya lebih andal untuk aksi fisik), (c) EVENT = notifikasi pasif. Aksi fisik (pindah/duduk/putar) lebih aman via METHOD; membaca state via PROPERTY; bereaksi via EVENT.
- TEST lokal boleh jadi pelengkap (print luau), tapi TEST BUKAN PENGANTI docs: runtime bisa punya member yang tak terdokumentasi dan bisa hilang tanpa notice; docs = kontrak yang stabil.
