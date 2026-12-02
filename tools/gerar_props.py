#!/usr/bin/env python3
"""Gera no Tripo o modelo 3D de props a partir do rascunho escolhido.

Uso:
    python3 tools/gerar_props.py <pasta-de-rascunhos> nome[:faces] [nome[:faces] ...]
    python3 tools/gerar_props.py --import nome [nome ...]   # depois do `godot --import`: texturas a 512 px

Depois de gerar: `godot --headless --path . --import` e então `--import` com os mesmos nomes. Sem isso a
textura do modelo entra cheia no pacote do navegador (305 MB em vez de 12 MB na Parte I, 02/12).

A pasta tem os rascunhos (<nome><versão>.png) e um escolhas.json com {"escolhida": {nome: versão}}.
Para cada nome: copia o rascunho para arte/final/props/<nome>.png, faz o recorte (alfa duro) e gera
arte/final/3d/<nome>.glb (Tripo v3.1, textura detalhada, sem PBR, limite de faces; padrão 3000).

O id de cada tarefa vai para <pasta>/tripo.log antes da espera: se o processo cair, o modelo pode ser
baixado de novo com `python3 tools/tripo.py v3 ...` ou `tools/tripo.py baixar <task_id> destino.glb`,
sem pagar de novo. Rode desacoplado do terminal (setsid nohup) para não perder tarefas pagas.
"""
import concurrent.futures as cf
import glob
import importlib.util
import json
import os
import shutil
import sys

from PIL import Image

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
spec = importlib.util.spec_from_file_location("tripo", R + "tools/tripo.py")
t = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t)


def um(pasta, esc, nome, faces):
    try:
        k = esc[nome]
        p = R + f"arte/final/props/{nome}.png"
        shutil.copy(f"{pasta}/{nome}{k}.png", p)
        im = Image.open(p).convert("RGBA")
        im.putalpha(im.getchannel("A").point(lambda v: 255 if v >= 128 else 0))
        im.save(R + f"arte/final/props/{nome}-recorte.png")
        print("INICIO", nome, flush=True)
        tok = t.enviar_imagem(R + f"arte/final/props/{nome}-recorte.png", versao=3)
        d = t.v3("generation/image-to-model", {"input": tok, "model": "v3.1-20260211", "texture": True, "pbr": False,
                                               "texture_quality": "detailed", "face_limit": faces, "auto_size": True},
                 R + f"arte/final/3d/{nome}.glb")
        return nome, d.get("status"), d.get("credits_consumed", d.get("consumed_credit"))
    except BaseException as e:
        return nome, "ERRO", str(e)[:300]
    finally:
        print("FIM", nome, flush=True)


def ajustar_import(nomes):
    """Copia do catre as opções de importação da textura (VRAM S3TC, limite 512 px)."""
    ref = open(glob.glob(R + "arte/final/3d/catre_Color_*.jpg.import")[0]).read()
    params = ref[ref.index("[params]"):]
    for n in nomes:
        for f in glob.glob(R + f"arte/final/3d/{n}_*.import"):
            s = open(f).read()
            if "[params]" in s:
                open(f, "w").write(s[:s.index("[params]")] + params)
                print("ajustado", os.path.basename(f))


def main():
    if len(sys.argv) > 2 and sys.argv[1] == "--import":
        return ajustar_import(sys.argv[2:])
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    pasta = os.path.abspath(sys.argv[1])
    esc = json.load(open(f"{pasta}/escolhas.json"))["escolhida"]
    jobs = []
    for a in sys.argv[2:]:
        nome, _, f = a.partition(":")
        jobs.append((nome, int(f or 3000)))
    with cf.ThreadPoolExecutor(5) as ex:
        res = list(ex.map(lambda j: um(pasta, esc, *j), jobs))
    print("RESULTADO")
    for r in res:
        print(*r)
    print(t.chamar("GET", "/user/balance"))


if __name__ == "__main__":
    main()
