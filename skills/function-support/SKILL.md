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
Aturan menulis fungsi agent-side Roblox Luau: error selalu tampak, deklarasi bebas race, types, mutability, performance. Sumber: create.roblox.com/docs/luau, devforum (tutorials terverifikasi), dan repo referensi /workspace/luau-reference (Roblox-Luau-Reference, 16 sections/136 subsections, verified Studio 733).

## When to Use
- Menulis/mereview script Luau hasil kerja agent (UI runtime, driver, helper).
- Men-debug silent failure (pcall tanpa handler) atau konflik render/input.
- Menilai apakah operasi fisika/teleport akan mereplikasi (network ownership).
- Memilih type annotations, compiler directive, atau pattern performa.

## 1. Error WAJIB tampak (ganti pcall -> xpcall)
`pcall` tanpa handler = silent no-op, penyebab bug tersulit dilacak. Standar (docs: LuaGlobals.xpcall + debug.traceback):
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
- Lua hoisting: `local function` dideklarasi SETELAH pemanggilnya tidak dikenal pemanggil (dianggap global nil) -> "attempt to call nil" yang ditelan pcall = diam total. Definisikan helper SEBELUM dipakai, urut dependensi bawah-ke-atas.
- Satu tanggung jawab per fungsi; loop utama (RenderStep/Heartbeat) hanya baca state + tulis output; perubahan state lewat callback UI/event (anti conditional race).

## 3. Penamaan
- camelCase (konvensi Luau docs); noun untuk data, verb untuk aksi (`snapTo`, `getSeat`). Nama bisa ditebak tanpa baca body; konsisten satu istilah satu konsep.

## 4. Fakta engine (docs resmi)
- **Network ownership** (create.roblox.com/docs/physics/network-ownership): server default pegang semua BasePart; server SELALU pegang anchored; unanchored dekat karakter otomatis milik client. PivotTo/teleport pada assembly yang dipegang server TIDAK mereplikasi — pastikan client pegang ownership dulu (mis. duduk di seat).
- **Render priority**: script lain yang bind render/heartbeat bisa menulis ulang nilai tiap frame. Bind di `Enum.RenderPriority.Last.Value + 1`; `UnbindFromRenderStep` dulu saat re-execute.
- **Scope/functions** (docs/luau): parameter kurang = nil, lebih = diabaikan; colon notation kirim self otomatis.
- **ProximityPrompt** = gerbang aksi fisik; trigger: `fireproximityprompt`.

## 5. Kekeliruan AI yang harus diwaspadai (self-knowledge)
- Mengarang nama API/field dari ingatan -> copy dari kode proven atau docs.
- Mengaku paham video/visual; AI hanya baca metadata/transcript.
- Silent pcall / log minim -> selalu surface error.
- Menebak payload remote tanpa dump -> padang asumsi.
- Anggap semua game sama; cek dulu, lapor pro/kontra jujur.

## 6. Mutability (binding vs value)
Sumber: devforum Mutability in Luau + koreksi reply.
- Immutable value (number/string/boolean/function/Vector3/CFrame/Color3/TweenInfo): setiap operasi bikin COPY. Mutable (table/buffer/thread/userdata/Instance): original bisa berubah.
- **Bug klasik — mutate binding bukan value**: `local hp = humanoid.Health; hp = hp - dmg` TIDAK mengurangi HP (cuma reassign binding, kode diam "berhasil"). Wajib tulis balik ke field: `humanoid.Health = math.max(hp - dmg, 0)`.
- Konvensi fungsi: no-mut -> return copy; mut -> jangan return data (kecuali chaining); dokumen `(mut)`/`(no_mut)` di params bila tidak obvious.
- Userdata/Instance = reference (makanya `local D = workspace.Destroy; D(workspace)` tetap jalan; Instance tidak di-GC selama ada referensi Luau).

## 7. Type annotations & --!strict
Sumber: devforum guide MaximumADHD + kritik post #21 (kontrak tipe).
- `--!strict` di atas script = analyzer ketat (jangan fallback `any`).
- Null types: `Instance?` wajib di-refine (`if x then` / `if not x then return end` / `assert(x)` / inline `x and x + 1`) sebelum di-index; Luau narrow otomatis di scope itu.
- `any` = mematikan check (hindari); `unknown` wajib di-`type`/`typeof` dulu; `never` = refinement mustahil (dipakai untuk exhaustiveness checking tagged union).
- Concrete types: `typeof(x) == "Instance"` cuma top-level; downcast subclass pakai `x:IsA("BasePart")` (juga men-refine).
- Function types: `(A) -> Part?` = fungsi return nullable; `((A) -> Part)?` = nullable function. Variadic: `(...: unknown)`; nama di vararg type = syntax error.
- Dictionaries: indexer `{ [Player]: Vector3? }` (key bisa Instance) + `type X = { Field: T }`; inline via typecast `{} :: { [number]: T }`.
- OOP pattern contract: `export type Class = typeof(setmetatable({} :: {Field: T}, Mt))` ENFORCE kontrak (analyzer membandingkan). Alternatif cast-ke-unknown (`(...) :: unknown :: Type`) TIDAK enforce — tidak ada warning saat deviasi; hindari kecuali bug generics+metatables memaksa.
- `typeof()` pada class dengan private fields juga expose yang seharusnya private — untuk public API, tulis tipe manual (pola keduanya punya trade-off; pilih sadar).
- Type functions (advanced, new solver): `index<Type,"Key">`, `keyof<Type>`, custom `type function f(t: type)` + library `types.*` (unionof/intersectionof/singleton/newfunction/generic) untuk autocomplete presisi. Masih ada fitur missing (singleton generics/numbers) — gunakan sadar; referensi /workspace/luau-reference.

## 8. Compiler directives (fakta, bukan magic)
Sumber: devforum thread directives + reply verified + bytecode thread.
- `--!native` = native code generation (JIT-style). Worth it HANYA untuk math/loop/data-processing heavy; untuk UI/instance/remote calls bedanya tidak signifikan. Platform-dependent; server umumnya lebih baik. Desain sistem yang baik > directive.
- `--!optimize 2` = compiler agresif (live experiences sudah level 2; Studio default lebih rendah untuk debugging). Efek terukur di bytecode: `pairs/next` loop pakai FORGPREP_NEXT khusus; LOADN mengganti LOADK untuk literal kecil dipakai sekali.
- `--!strict` = type checking mode (bukan performance); bisa diset via Workspace property untuk semua script.
- Fastcalls: builtin (`math.*`, `table.*`, `type`, `rawget`...) dioptimasi VM skip call overhead; operator langsung (`//` IDIV, `#` LENGTH) > pemanggilan fungsi setara.
- Benchmark di bytecode, bukan iman: `os.clock()` + loop besar; hati-hati dead-code elimination.

## 9. Performance facts (terverifikasi)
- String: `..` (CONCAT tunggal) > `string.format` > backtick interpolation (backtick = sugar untuk format) — verified via bytecode.
- `a ~= a` lebih cepat 1.5x dari `math.isnan(a)` dalam branching if (isnan ok untuk readability non-branch).
- Perulangan table: generalized iteration (`for i,v in t`) + idiom ipairs/pairs/next dikompilasi ke bytecode khusus.
- Table internals: array part vs hash part; `#t` adalah border bukan length terjamin — jangan berandalkan `#` untuk tabel bercampur key.
- Watch berkelanjutan = CollectionService collections (class/tag filter termurah, `:has()`/`>>`/`:in-radius()` sangat mahal); scan sekali = GetDescendants + filter (beda tujuan, jangan dicampur).

## 10. Modern syntax (opsional — cek kompatibilitas)
- **Conditional bindings (full release Des 2026)**: `if local x = f() then` (narrow + scope sempit), `while local job = table.remove(q) do` (drain loop tanpa break), `if const` (immutable). Limit: 1 nama 1 value, belum multi-return/compound.
- Gunakan bila environment target mendukung (Studio 733+/live release); executor/luau-lsp lama mungkin belum parse — jangan jadikan default tanpa cek.
- `const` binding, string interpolation `` `x {y}` ``, generalized iteration — preferensi gaya, cek dulu per environment.

## Referensi
- https://create.roblox.com/docs/luau (functions, scope, tables)
- https://create.roblox.com/docs/physics/network-ownership
- /workspace/luau-reference/ (Roblox-Luau-Reference repo — kamus 16 sections, verified)
- Staging devforum: /workspace/REF_*.md / REF_*_RAW.html (type annotations, type functions, bytecode, metatables, mutability, cframe, collections, directives)
- Luau bytecode source: github.com/luau-lang/luau (Common/include/Luau/Bytecode.h)