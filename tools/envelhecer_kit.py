#!/usr/bin/env python3
"""Traz peças do kit Quaternius (CC0, arte/terceiros/quaternius, fora do git) para arte/final/3d/kit/,
com as texturas "trim" envelhecidas para a paleta da masmorra: menos saturação, mais escuro, marrom
quente, manchas de sujeira e, no metal, ferrugem. Os ~100 modelos do kit dividem só essas 4 texturas.

Uso: python3 tools/envelhecer_kit.py Peca1 Peca2 ...   (nomes de Exports/glTF, sem extensão)
Depois: `godot --headless --path . --import` e `python3 tools/envelhecer_kit.py --import` (limita a 512 px).
"""
import glob
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageFilter

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
KIT = R + "arte/terceiros/quaternius/"
DEST = R + "arte/final/3d/kit/"
LADO = 1024
rng = np.random.default_rng(7)


def ruido(n, esc):
    r = Image.fromarray((rng.random((n // esc, n // esc)) * 255).astype(np.uint8))
    r = r.resize((n, n), Image.BICUBIC).filter(ImageFilter.GaussianBlur(esc / 3))
    return np.asarray(r).astype(float) / 255


def envelhecer(nome):
    im = Image.open(KIT + f"Textures/T_Trim_{nome}_BaseColor.png").resize((LADO, LADO), Image.LANCZOS)
    modo = im.mode
    a = np.asarray(im.convert("RGB")).astype(float) / 255
    a = a * 0.6 + a.mean(2, keepdims=True) * 0.4           # tira 40% da saturação
    a = a ** 1.3                                            # escurece os meios-tons
    a *= np.array([0.88, 0.78, 0.64])                       # marrom quente da paleta
    if nome == "Metal":                                     # ferrugem em manchas
        m = np.clip((ruido(LADO, 48) * 0.7 + ruido(LADO, 12) * 0.3 - 0.35) * 2.2, 0, 1)[..., None]
        a = a * (1 - m * 0.8) + np.array([0.30, 0.16, 0.08]) * m * 0.8
    a *= (0.62 + 0.38 * (ruido(LADO, 64) * 0.6 + ruido(LADO, 16) * 0.4))[..., None]   # sujeira
    a *= (0.9 + 0.1 * rng.random((LADO, LADO)))[..., None]                            # granulado
    out = Image.fromarray((a.clip(0, 1) * 255).round().astype(np.uint8))
    if modo == "RGBA":
        out.putalpha(im.getchannel("A"))
    out.save(DEST + f"T_Trim_{nome}_BaseColor.png")


def main():
    os.makedirs(DEST, exist_ok=True)
    if sys.argv[1:] == ["--import"]:
        ref = open(glob.glob(R + "arte/final/3d/catre_Color_*.jpg.import")[0]).read()
        params = ref[ref.index("[params]"):]
        for f in glob.glob(DEST + "*.png.import"):
            s = open(f).read()
            if "Normal" in f:   # normal map: mantém o tipo, só limita o tamanho
                s = s.replace("process/size_limit=0", "process/size_limit=512")
            elif "[params]" in s:
                s = s[:s.index("[params]")] + params
            open(f, "w").write(s)
            print("ajustado", os.path.basename(f))
        return
    usadas = set()
    for p in sys.argv[1:]:
        for ext in ("gltf", "bin"):
            shutil.copy(KIT + f"Exports/glTF/{p}.{ext}", DEST)
        for im in json.load(open(KIT + f"Exports/glTF/{p}.gltf")).get("images", []):
            usadas.add(im["uri"])
    for uri in sorted(usadas):
        tipo = uri.split("_")[2]
        if uri.endswith("_BaseColor.png"):
            envelhecer(tipo)
        else:   # normal e ORM: só reduz
            Image.open(KIT + "Textures/" + uri).resize((LADO, LADO), Image.LANCZOS).save(DEST + uri)
        print("textura", uri)


if __name__ == "__main__":
    main()
