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

Peta cara menemukan 'jantung' game Roblox apa pun: bootstrap, state hub, multiplexer aksi. Bukan spesifik satu game.

## When to Use
- Mulai kerja di game Roblox baru dan perlu memetakan remotes/controllers sebelum menulis script.
- User memberi payload/log yang tidak cukup dan ada risiko menebak struktur game.
- Perlu menentukan jalur resmi (flag, prompt, client-driven sync) vs jalur infeasible.

## Aturan emas: zero-assumption
- TIDAK PERNAH menulis logic di atas payload/field yang belum terlihat. Kalau user tidak memberi payload RemoteEvent, JANGAN menebak strukturnya — tangkap sendiri (hook OnClientEvent dan dump payload pertama).
- Setiap nama fungsi/field/path yang dipakai WAJIB berasal dari: (1) kode decompiled yang terbaca, (2) dump payload nyata, (3) docs resmi (create.roblox.com/docs). Kalau ketiganya tidak ada, tandai sebagai HIPOTESIS dan verifikasi dulu sebelum dipakai.
- Berputar-putar di asumsi = buang waktu. Sumber pasti dulu, baru code.

## Protocol: find the heart
1. **Bootstrap dulu, bukan sisanya.** Main script/Bootstrap adalah peta integrasi paling padat: daftar semua controller yang di-require, remote yang di-listen, urutan init. Dari sini langsung terlihat struktur tanpa baca semua file.
2. **Temukan state hub**: 1 controller yang menerima snapshot state penuh (mis. dari remote sync) dan dipasang ke banyak panel/controller lain. Semua keputusan game mengalir dari sini.
3. **Temukan multiplexer aksi**: 1-2 RemoteEvent/RemoteFunction yang nama aksinya jadi argumen string pertama (pola `Remote:InvokeServer("NamaAksi", payload)`).
4. **Schema discovery**: OnClientEvent pertama dari remote state penuh = struktur data gratis. Dump payload sekali, petakan field, catat enum status resmi, baru tulis logic di atas field itu.
5. **Introspection surface**: cari BindableFunction bridge di PlayerGui/main gui (sering dinamai *Bridge*, OnInvoke nama-nama aksi + `GetSnapshot`). Sering jadi jalur debug state gratis.
6. **Intersaksi fisika**: cari remote yang lapor posisi/state fisika dari client (client-driven sync) — itu jalur resmi perubahan posisi tanpa menyentuh fisika.

## Hierarki penyangga umum (di luar remotes)
- **Properties**: state visual/fisik langsung di instance (mis. VehicleSeat.ThrottleFloat).
- **Attributes**: flag gameplay di instance (mis. attribute boolean di LocalPlayer). Cek `Instance:GetAttribute()` di decompiled — sering ini switch resmi feature game.
- **UI interaction**: ProximityPrompt/HUD/ScreenGui; prompt = gerbang aksi fisik dekat pemain; trigger pakai `fireproximityprompt`.
- **Helper scripts**: controller/ModuleScript yang connect hierarchy — file besar (>=2KB) biasanya penting; module yang di-require Bootstrap hampir selalu penting.

## Kehati-hatian (pro/kontra)
- Tiap game beda: validator jalur (anti-off-route/road-guard), rate limit, dan server-authoritative check bisa ada atau tidak. Cek dulu di hierarchy sebelum menilai sesuatu 'aman'.
- Kontra approach client-side: game server-authoritative = kategori infeasible; laporkan jujur, jangan maksa.
- Pro approach client-side: state flag resmi, field sync client-driven, UI prompt — semua lewat jalur yang memang disediakan game.
- Snapshot rule: versi lama adalah snapshot — jangan ditimpa; versi baru per build.