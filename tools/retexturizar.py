#!/usr/bin/env python3
"""Retextura no Tripo (API v3, /models/texture) modelos prontos de terceiros, no estilo da masmorra.

Uso: python3 tools/retexturizar.py <estilo.png | -> <saida-dir> modelo.glb:"descrição" [modelo.glb:"descrição" ...]
  estilo.png: um rascunho nosso aprovado (vai como style_image junto do texto).
Rode desacoplado (setsid nohup ... >> <saida-dir>/tripo.log): o id da tarefa vai para o log antes da espera;
se o processo cair, `python3 tools/tripo.py baixar <task_id> destino.glb` recupera sem pagar de novo.
Custo (02/12): qualidade "detailed" = 20 créditos por modelo; importar não custa.
"""
import concurrent.futures as cf
import importlib.util
import json
import os
import sys
import time
import urllib.request

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + "/"
spec = importlib.util.spec_from_file_location("tripo", R + "tools/tripo.py")
t = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t)

ESTILO = ("hand-painted realistic dark fantasy dungeon prop, old and worn, grime and soot in crevices, "
          "scratched edges, muted warm palette")


def subir(caminho):
    return t.enviar_imagem(caminho, versao=3)   # o /v3/files aceita modelo e imagem pelo mesmo campo "file"


def um(estilo_tok, saida, arq, desc):
    nome = os.path.splitext(os.path.basename(arq))[0]
    try:
        tok = subir(arq)
        tp = {"text": f"{desc}. {ESTILO}"}
        if estilo_tok:   # 02/12: a imagem de estilo impõe o material dela (garrafa virou madeira); usar com cuidado
            tp["style_image"] = {"file_token": estilo_tok}
        corpo = {"input": tok, "texture_prompt": tp,
                 "texture_quality": "detailed", "pbr": False, "texture_alignment": "geometry"}
        r = t.chamar_v3("POST", "/models/texture", corpo)
        tid = r["task_id"]
        print("TAREFA", nome, tid, flush=True)
        while True:
            d = t.chamar_v3("GET", f"/tasks/{tid}")
            if d["status"] in ("success", "failed", "cancelled", "banned", "expired"):
                break
            time.sleep(6)
        if d["status"] != "success":
            return nome, d["status"], tid
        url = d["output"].get("model_url") or d["output"].get("model")
        req = urllib.request.Request(url, headers={"User-Agent": t.UA})
        with urllib.request.urlopen(req, timeout=300) as resp, open(f"{saida}/{nome}.glb", "wb") as f:
            f.write(resp.read())
        print("Salvo", nome, flush=True)
        return nome, "ok", d.get("credits_consumed", d.get("consumed_credit"))
    except BaseException as e:
        return nome, "ERRO", str(e)[:300]


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    estilo, saida = sys.argv[1], os.path.abspath(sys.argv[2])
    os.makedirs(saida, exist_ok=True)
    estilo_tok = None if estilo == "-" else subir(estilo)
    jobs = [a.split(":", 1) for a in sys.argv[3:]]
    with cf.ThreadPoolExecutor(1) as ex:   # a API recusa tarefas simultâneas (HTTP 429)
        res = list(ex.map(lambda j: um(estilo_tok, saida, j[0], j[1]), jobs))
    print("RESULTADO")
    for r in res:
        print(*r)
    print(json.dumps(t.chamar("GET", "/user/balance")))


if __name__ == "__main__":
    main()
