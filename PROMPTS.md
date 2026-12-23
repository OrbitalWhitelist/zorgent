# PROMPTS.md — cara minta agent pakai ZorGent

## 0. Install (sekali saja)

```bash
git clone https://github.com/OrbitalWhitelist/zorgent.git
cd zorgent && ./install.sh        # auto-detect Hermes / Claude Code / Codex
./install.sh --all                # atau paksa ke semuanya
```

Tanpa sistem skill? Jalur generic: agent cukup membaca file
`skills/<nama>/SKILL.md` lewat tool baca file sebelum bekerja.

---

## 1. Agent yang SUDAH punya skill terpasang

```
Pakai skill "zorgent" untuk tugas ini. Sebelum eksekusi:
1. Load skill zorgent + function-support (aturan: error wajib tampak via
   xpcall, jangan silent pcall)
2. Sebelum nulis kode: audit dulu game-nya (protocol game-hierarchy-search
   kalau perlu memetakan remotes/hierarki) — JANGAN menebak payload remote,
   dump sendiri
3. Semua API harus dari kode proven atau docs resmi — kalau tidak yakin,
   tandai HIPOTESIS
4. Lapor: apa yang dilihat, apa yang dilakukan, kenapa — bukan cuma hasil
   akhir
```

## 2. Agent yang BELUM punya skill (kasih file langsung)

```
Baca dan ikuti playbook ini sebelum nulis kode:
https://raw.githubusercontent.com/OrbitalWhitelist/zorgent/main/skills/zorgent/SKILL.md

Tambahan wajib:
- https://raw.githubusercontent.com/OrbitalWhitelist/zorgent/main/skills/function-support/SKILL.md
- https://raw.githubusercontent.com/OrbitalWhitelist/zorgent/main/skills/game-hierarchy-search/SKILL.md

Aturan utama: error selalu surface (xpcall + traceback, no silent pcall),
deklarasi fungsi bebas race, zero-assumption (dump payload sendiri, jangan
menebak), semua teknik universal — cek pro/kontra dulu karena setiap game
beda.
```

## 3. Chat biasa (ChatGPT / Claude web — tanpa tool baca file)

```
Kamu pakai playbook ZorGent (executor-side Roblox). Ikuti aturannya:
audit sebelum kode, error jangan pernah silent (xpcall + debug.traceback),
jangan mengarang nama API/field, kalau payload remote tidak dikasih user →
hook OnClientEvent dan dump sendiri, dan lapor pro/kontra tiap teknik karena
environment game beda-beda.
```
(Paste isi `skills/zorgent/SKILL.md` setelahnya kalau mau versi penuh.)

---

## Verify agent benar-benar memuat skill

Jangan percaya "sudah dibaca" tanpa bukti. Setelah memberi skill, minta:

```
Sebelum mulai, ringkas dalam 5 bullet aturan inti yang baru kamu load dari
ZorGent. Kalau ada yang tidak kamu pahami, sebutkan.
```

Jawaban benar minimal menyentuh: xpcall non-silent, zero-assumption/dump
payload, deklarasi race-free (hoisting), network ownership sebelum teleport,
pro/kontra per game.

## Urutan load per tugas

| Tugas | Load urutan |
|---|---|
| Mapping game baru / cari remotes | game-hierarchy-search → zorgent |
| Bkin script executor / driver | zorgent → function-support |
| Arsitektur gameplay server-side | ro-engineer (→ function-support) |
| Butuh detail API Luau | docs/ROBLOX_DOCS_MASTER.md (cari section, jangan load semua) |

## Catatan

- JANGAN paste `ZorGent.md` (600KB+) ke system prompt — pakai per-skill
  SKILL.md (masing-masing 3–14KB) atau knowledge file on-demand.
- Update: `git pull` di folder repo, lalu `./install.sh` ulang.
