#!/usr/bin/env python3
"""Valida a integridade dos JSONs em data/ (roda sem Godot).

Uso: python3 tools/validate_json.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"

ERRORS: list[str] = []


def err(msg: str) -> None:
    ERRORS.append(msg)


def load(name: str):
    path = DATA / name
    if not path.exists():
        err(f"{name}: arquivo não existe")
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        err(f"{name}: JSON inválido — {exc}")
        return None


def main() -> int:
    items = load("items.json")
    recipes = load("recipes.json")
    enemies = load("enemies.json")
    waves = load("waves.json")
    pieces = load("building_pieces.json")
    biomes = load("biomes.json")

    item_ids: set[str] = set()
    if isinstance(items, list):
        for item in items:
            iid = item.get("id")
            if not iid:
                err(f"items.json: item sem id — {item}")
                continue
            if iid in item_ids:
                err(f"items.json: id duplicado — {iid}")
            item_ids.add(iid)
            for field in ("name", "stack", "category"):
                if field not in item:
                    err(f"items.json: {iid} sem campo {field}")
            if int(item.get("stack", 0)) <= 0:
                err(f"items.json: {iid} com stack <= 0")

    if isinstance(recipes, list):
        for recipe in recipes:
            rid = recipe.get("id", "?")
            output = recipe.get("output")
            if output not in item_ids:
                err(f"recipes.json: {rid} tem output desconhecido — {output}")
            if int(recipe.get("output_count", 0)) <= 0:
                err(f"recipes.json: {rid} com output_count <= 0")
            inputs = recipe.get("inputs") or {}
            if not inputs:
                err(f"recipes.json: {rid} sem inputs")
            for iid, count in inputs.items():
                if iid not in item_ids:
                    err(f"recipes.json: {rid} usa input desconhecido — {iid}")
                if float(count) <= 0:
                    err(f"recipes.json: {rid} com quantidade <= 0 de {iid}")
            station = recipe.get("station")
            if station is not None and station not in item_ids:
                err(f"recipes.json: {rid} com estação desconhecida — {station}")

    enemy_ids: set[str] = set()
    if isinstance(enemies, list):
        for enemy in enemies:
            eid = enemy.get("id")
            if not eid:
                err(f"enemies.json: inimigo sem id — {enemy}")
                continue
            enemy_ids.add(eid)
            for field in ("hp", "damage", "speed"):
                if float(enemy.get(field, 0)) <= 0:
                    err(f"enemies.json: {eid} com {field} <= 0")
            for drop in enemy.get("drops", []):
                if drop.get("item") not in item_ids:
                    err(f"enemies.json: {eid} dropa item desconhecido — {drop.get('item')}")

    if isinstance(waves, dict):
        days = waves.get("days", [])
        expected = list(range(1, 11))
        got = [int(d.get("day", -1)) for d in days]
        if got != expected:
            err(f"waves.json: dias devem ser 1..10 — obtido {got}")
        for day in days:
            for eid in (day.get("weights") or {}):
                if eid not in enemy_ids:
                    err(f"waves.json: dia {day.get('day')} referencia inimigo desconhecido — {eid}")
            boss = day.get("boss")
            if boss and boss not in enemy_ids:
                err(f"waves.json: boss desconhecido — {boss}")
        cycle = waves.get("cycle") or {}
        if int(cycle.get("days_to_win", 0)) != 10:
            err("waves.json: cycle.days_to_win deve ser 10")

    if isinstance(pieces, list):
        for piece in pieces:
            pid = piece.get("id", "?")
            if pid not in item_ids:
                err(f"building_pieces.json: {pid} sem item correspondente em items.json")
            if float(piece.get("hp", 0)) <= 0:
                err(f"building_pieces.json: {pid} com hp <= 0")
            if not piece.get("support"):
                err(f"building_pieces.json: {pid} sem regra de suporte")
            for material in (piece.get("cost") or {}):
                if material not in item_ids:
                    err(f"building_pieces.json: {pid} custa material desconhecido — {material}")

    if isinstance(biomes, dict):
        zones = biomes.get("zones", [])
        if len(zones) != 4:
            err(f"biomes.json: esperado 4 zonas, obtido {len(zones)}")
        zone_ids = set()
        for zone in zones:
            zone_ids.add(zone.get("id"))
            for resource in zone.get("resources", []):
                if resource not in item_ids:
                    err(f"biomes.json: zona {zone.get('id')} referencia recurso desconhecido — {resource}")

        gen = biomes.get("generation")
        if not isinstance(gen, dict):
            err("biomes.json: bloco generation ausente (ilha procedural)")
        else:
            if int(gen.get("resolution", 0)) <= 32:
                err("biomes.json: generation.resolution deve ser > 32")
            spawn = gen.get("spawn") or {}
            if float(spawn.get("flat_height", 0)) <= 0:
                err("biomes.json: spawn.flat_height deve ser > 0")
            if float(spawn.get("clearing_radius", 0)) <= 0:
                err("biomes.json: spawn.clearing_radius deve ser > 0")
            props = gen.get("props") or {}
            if not props:
                err("biomes.json: generation.props vazio")
            for prop_id, cfg in props.items():
                if int(cfg.get("count", 0)) <= 0:
                    err(f"biomes.json: prop {prop_id} com count <= 0")
                for zone in cfg.get("zones", []):
                    if zone not in zone_ids:
                        err(f"biomes.json: prop {prop_id} em zona desconhecida — {zone}")
                scale = cfg.get("scale", [0, 0])
                if len(scale) != 2 or float(scale[0]) <= 0 or float(scale[1]) < float(scale[0]):
                    err(f"biomes.json: prop {prop_id} com scale inválido — {scale}")

    if ERRORS:
        print(f"✗ {len(ERRORS)} problema(s) encontrado(s):\n")
        for problem in ERRORS:
            print(f"  - {problem}")
        return 1
    print("✓ data/*.json válido: itens, receitas, inimigos, ondas, peças e biomas consistentes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
