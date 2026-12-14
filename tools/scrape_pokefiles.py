#!/usr/bin/env python3
"""
Scraper oficial do pokefiles.com para o álbum TCG do Apokelypse 2.

Consulta a API pública do pokefiles.com (Supabase REST), normaliza raridades em
6 tiers padronizados (common, uncommon, rare, holo, ultra, secret), baixa e
otimiza as imagens das cartas (WebP qualidade 90, máx. 245px de largura), símbolos e logos dos
sets para res://assets/tcg/<set_id>/, e consolida tudo em data/tcg_catalog.json.

Uso:
  python3 tools/scrape_pokefiles.py --list-sets
  python3 tools/scrape_pokefiles.py --sets base1 sv3pt5
  python3 tools/scrape_pokefiles.py --sets base1 sv3pt5 --workers 8 --force
"""
from __future__ import annotations

import argparse
import concurrent.futures
import io
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

from PIL import Image

SUPABASE_URL = "https://eivmesyxetwfzqvoigbr.supabase.co/rest/v1"
SUPABASE_ANON_KEY = (
    "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9."
    "eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVpdm1lc3l4ZXR3Znpxdm9pZ2JyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjMyMzcxMDEsImV4cCI6MjA3ODgxMzEwMX0."
    "0iN3vD_JXuH8BmX_adgXVQQIHur9z9EiEbK2nEFQLBk"
)

PROJECT_ROOT = Path(__file__).resolve().parent.parent
ASSETS_TCG_DIR = PROJECT_ROOT / "assets" / "tcg"
CATALOG_PATH = PROJECT_ROOT / "data" / "tcg_catalog.json"

EXACT_RARITY_TIER: dict[str, str] = {
    "": "common",
    "common": "common",
    "promo": "common",
    "uncommon": "uncommon",
    "rare": "rare",
    "classic collection": "rare",
    "rare holo": "holo",
    "double rare": "holo",
    "rare holo ex": "holo",
    "rare holo gx": "holo",
    "rare holo v": "holo",
    "amazing rare": "holo",
    "radiant rare": "holo",
    "rare holo lv.x": "holo",
    "rare prime": "holo",
    "rare break": "holo",
    "rare prism star": "holo",
    "rare shining": "holo",
    "ace spec rare": "holo",
    "ultra rare": "ultra",
    "illustration rare": "ultra",
    "rare ultra": "ultra",
    "rare holo vmax": "ultra",
    "rare holo vstar": "ultra",
    "shiny rare": "ultra",
    "trainer gallery rare holo": "ultra",
    "rare holo star": "ultra",
    "legend": "ultra",
    "special illustration rare": "secret",
    "hyper rare": "secret",
    "mega hyper rare": "secret",
    "rare secret": "secret",
    "rare rainbow": "secret",
    "shiny ultra rare": "secret",
    "rare shiny gx": "secret",
}


def normalize_tier(rarity: str | None) -> str:
    """Normaliza qualquer string de raridade do pokefiles.com em 1 dos 6 tiers."""
    if rarity is None:
        return "common"
    norm = rarity.strip().lower()
    if norm in EXACT_RARITY_TIER:
        return EXACT_RARITY_TIER[norm]
    if any(k in norm for k in ("hyper", "secret", "rainbow", "special illustration")):
        return "secret"
    if any(k in norm for k in ("ultra", "illustration", "vmax", "vstar", "shiny")):
        return "ultra"
    if any(k in norm for k in ("holo", "double", "ex", "gx")):
        return "holo"
    if "rare" in norm:
        return "rare"
    if "uncommon" in norm:
        return "uncommon"
    return "common"


def natural_card_key(card: dict[str, Any]) -> tuple[int, int, str]:
    """Ordena cartas naturalmente: número inteiro crescente e depois sufixo alfabético."""
    num_str = str(card.get("number", "")).strip()
    m = re.search(r"(\d+)", num_str)
    if m:
        num_val = int(m.group(1))
        has_prefix = 0 if num_str[0].isdigit() else 1
        return (has_prefix, num_val, num_str)
    return (2, 999999, num_str)


def api_get(path: str, headers_extra: dict[str, str] | None = None) -> Any:
    headers = {
        "apikey": SUPABASE_ANON_KEY,
        "Authorization": f"Bearer {SUPABASE_ANON_KEY}",
        "User-Agent": "Apokelypse2-TCG-Scraper/1.0",
        "Accept": "application/json",
    }
    if headers_extra:
        headers.update(headers_extra)
    req = urllib.request.Request(f"{SUPABASE_URL}{path}", headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def fetch_all_sets() -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    offset = 0
    page_size = 500
    while True:
        batch = api_get(
            f"/pokemon_sets?select=id,name,series,printed_total,total,ptcgo_code,release_date,logo_url,symbol_url"
            f"&order=release_date.asc&limit={page_size}&offset={offset}"
        )
        if not batch:
            break
        rows.extend(batch)
        if len(batch) < page_size:
            break
        offset += page_size
    return rows


def fetch_set_cards(set_id: str) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    offset = 0
    page_size = 500
    encoded_id = urllib.parse.quote(set_id, safe="")
    while True:
        batch = api_get(
            f"/pokemon_cards?select=id,set_id,name,number,rarity,image_small,image_large,types,hp,artist"
            f"&set_id=eq.{encoded_id}&limit={page_size}&offset={offset}"
        )
        if not batch:
            break
        rows.extend(batch)
        if len(batch) < page_size:
            break
        offset += page_size
    rows.sort(key=natural_card_key)
    return rows


def download_and_save_image(
    url: str,
    dest: Path,
    max_width: int,
    max_height: int | None = None,
    keep_alpha: bool = False,
    force: bool = False,
) -> bool:
    if not url:
        return False
    if dest.exists() and not force and dest.stat().st_size > 0:
        return True
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": "Apokelypse2-TCG-Scraper/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read()
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        print(f"  [WARN] Falha ao baixar {url}: {exc}", file=sys.stderr)
        return False

    try:
        with Image.open(io.BytesIO(raw)) as img:
            if keep_alpha:
                img = img.convert("RGBA")
            else:
                if img.mode in ("RGBA", "LA") or (img.mode == "P" and "transparency" in img.info):
                    bg = Image.new("RGBA", img.size, (0, 0, 0, 0))
                    bg.paste(img.convert("RGBA"), (0, 0))
                    img = bg.convert("RGB")
                else:
                    img = img.convert("RGB")

            w, h = img.size
            scale = min(1.0, max_width / float(w))
            if max_height is not None:
                scale = min(scale, max_height / float(h))
            if scale < 1.0:
                nw = max(1, int(round(w * scale)))
                nh = max(1, int(round(h * scale)))
                img = img.resize((nw, nh), Image.Resampling.LANCZOS)

            tmp = dest.with_suffix(".tmp")
            if dest.suffix == ".webp":
                img.save(tmp, format="WEBP", quality=90, method=4)
                # Manter o WebP original no PCK, sem recompressão pelo Godot.
                dest.with_suffix(".webp.import").write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")
            else:
                img.save(tmp, format="PNG", optimize=True)
            tmp.replace(dest)
            return True
    except Exception as exc:
        print(f"  [WARN] Falha ao processar imagem {url}: {exc}", file=sys.stderr)
        return False


def download_card_task(task: tuple[dict[str, Any], Path, bool]) -> tuple[str, bool]:
    card, dest, force = task
    url_small = str(card.get("image_small") or "").strip()
    url_large = str(card.get("image_large") or "").strip()
    ok = False
    if url_small:
        ok = download_and_save_image(url_small, dest, max_width=245, keep_alpha=False, force=force)
    if not ok and url_large:
        ok = download_and_save_image(url_large, dest, max_width=245, keep_alpha=False, force=force)
    return str(card["id"]), ok


def load_existing_catalog() -> dict[str, Any]:
    if CATALOG_PATH.exists():
        try:
            data = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("sets"), list):
                return data
        except Exception:
            pass
    return {"sets": []}


def scrape_sets(set_ids: list[str], workers: int, force: bool, force_covers: bool = False) -> None:
    all_sets = {s["id"]: s for s in fetch_all_sets()}
    missing = [sid for sid in set_ids if sid not in all_sets]
    if missing:
        raise SystemExit(f"Set(s) não encontrado(s) no pokefiles.com: {', '.join(missing)}")

    catalog = load_existing_catalog()
    by_set_id: dict[str, dict[str, Any]] = {s["id"]: s for s in catalog.get("sets", []) if isinstance(s, dict) and "id" in s}

    for sid in set_ids:
        smeta = all_sets[sid]
        print(f"[pokefiles] Baixando metadados do set '{sid}' ({smeta.get('name')})...")
        cards = fetch_set_cards(sid)
        set_dir = ASSETS_TCG_DIR / sid
        set_dir.mkdir(parents=True, exist_ok=True)

        cover_force = force or force_covers
        symbol_rel = ""
        symbol_url = str(smeta.get("symbol_url") or "").strip()
        if symbol_url and download_and_save_image(symbol_url, set_dir / "symbol.png", max_width=32, max_height=32, keep_alpha=True, force=cover_force):
            symbol_rel = f"res://assets/tcg/{sid}/symbol.png"

        logo_rel = ""
        logo_url = str(smeta.get("logo_url") or "").strip()
        if logo_url and download_and_save_image(logo_url, set_dir / "logo.png", max_width=320, max_height=160, keep_alpha=True, force=cover_force):
            logo_rel = f"res://assets/tcg/{sid}/logo.png"

        tasks = [(c, set_dir / f"{c['id']}.webp", force) for c in cards]
        ok_count = 0
        fail_ids: list[str] = []
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
            for cid, ok in pool.map(download_card_task, tasks):
                if ok:
                    ok_count += 1
                else:
                    fail_ids.append(cid)

        print(f"  -> {ok_count}/{len(cards)} cartas salvas em {set_dir}")
        if fail_ids:
            print(f"  [WARN] {len(fail_ids)} cartas falharam: {fail_ids[:10]}", file=sys.stderr)

        out_cards: list[dict[str, Any]] = []
        for c in cards:
            cid = str(c["id"])
            img_path = set_dir / f"{cid}.webp"
            if not img_path.exists():
                continue
            raw_rarity = c.get("rarity")
            rarity_str = str(raw_rarity).strip() if raw_rarity is not None else "Common"
            if not rarity_str:
                rarity_str = "Common"
            tier = normalize_tier(raw_rarity)
            types = c.get("types")
            if not isinstance(types, list):
                types = []
            out_cards.append({
                "id": cid,
                "number": str(c.get("number") or ""),
                "name": str(c.get("name") or cid),
                "rarity": rarity_str,
                "tier": tier,
                "artist": str(c.get("artist") or ""),
                "types": [str(t) for t in types],
                "hp": str(c.get("hp") or ""),
                "image": f"res://assets/tcg/{sid}/{cid}.webp",
            })

        by_set_id[sid] = {
            "id": sid,
            "name": str(smeta.get("name") or sid),
            "series": str(smeta.get("series") or ""),
            "ptcgo_code": str(smeta.get("ptcgo_code") or ""),
            "printed_total": int(smeta.get("printed_total") or len(out_cards)),
            "release_date": str(smeta.get("release_date") or ""),
            "total": len(out_cards),
            "symbol": symbol_rel,
            "logo": logo_rel,
            "cards": out_cards,
        }

    # Mantém a ordem solicitada para novos sets e ordenação por data de lançamento
    ordered_sets = sorted(by_set_id.values(), key=lambda s: (str(s.get("release_date", "")), str(s.get("id", ""))))
    CATALOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    CATALOG_PATH.write_text(json.dumps({"sets": ordered_sets}, ensure_ascii=False, indent=2), encoding="utf-8")
    total_cards = sum(len(s["cards"]) for s in ordered_sets)
    print(f"[pokefiles] Catálogo atualizado: {CATALOG_PATH} ({len(ordered_sets)} sets, {total_cards} cartas)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Scraper TCG do pokefiles.com para Apokelypse 2.")
    parser.add_argument("--list-sets", action="store_true", help="Lista os sets disponíveis no pokefiles.com")
    parser.add_argument("--sets", nargs="+", default=[], help="IDs dos sets para baixar (ex.: base1 sv3pt5)")
    parser.add_argument("--workers", type=int, default=8, help="Threads simultâneas de download (padrão: 8)")
    parser.add_argument("--force", action="store_true", help="Re-baixa imagens mesmo que já existam")
    parser.add_argument("--force-covers", action="store_true", help="Re-baixa apenas logo.png e symbol.png dos sets")
    args = parser.parse_args()

    if args.list_sets:
        sets = fetch_all_sets()
        for s in sets:
            print(f"{s['id']:12s} | {str(s.get('release_date','')):10s} | {str(s.get('total','')):4s} | {s.get('series','')} — {s.get('name','')}")
        print(f"Total: {len(sets)} sets")
        return

    if not args.sets:
        parser.error("Informe --list-sets ou --sets <id1> [<id2> ...]")

    scrape_sets(args.sets, workers=args.workers, force=args.force, force_covers=args.force_covers)


if __name__ == "__main__":
    main()
