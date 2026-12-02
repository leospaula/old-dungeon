#!/usr/bin/env python3
"""Segunda etapa do `assar_piso.gd`: recorta a área das pedras (tira a moldura do ladrilho), gera o normal map
a partir da altura e salva arte/texturas/piso_<nome>_cor.png e piso_<nome>_normal.png (1024 px).

Uso: python3 tools/assar_piso.py <pasta-do-assar_piso.gd> <nome> [tamanho_m=1.0] [forca=1.0] [contraste=1.0]
  tamanho_m: lado real do ladrilho em metros (só para a inclinação do relevo).
"""
import sys

import numpy as np
from PIL import Image

R = __file__.rsplit("/tools/", 1)[0] + "/"
pasta, nome = sys.argv[1], sys.argv[2]
tam_m = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
forca = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
LADO = 1024
CONTRASTE = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0   # >1 realça juntas e manchas

cor = Image.open(f"{pasta}/cor.png").convert("RGB")
rg = np.asarray(Image.open(f"{pasta}/altura.png").convert("RGB")).astype(float)
h = (rg[..., 0] * 255.0 + rg[..., 1]) / 65025.0   # 16 bits: R inteiro + G fração (G cru é o mais liso)
alt = Image.fromarray(h.astype(np.float32), "F")

# Área das pedras: linhas/colunas onde boa parte está no alto. Deixa uns px da moldura (vira junta escura).
alto = h > 0.85
lin = np.where(alto.mean(1) > 0.3)[0]
col = np.where(alto.mean(0) > 0.3)[0]
m = 6
caixa = (int(col[0]) - m, int(lin[0]) - m, int(col[-1]) + m + 1, int(lin[-1]) + m + 1)
print("recorte", caixa)

cor = cor.crop(caixa).resize((LADO, LADO), Image.LANCZOS)
# Paleta: média e desvio de cada canal iguais aos da laje atual (o modelo vem claro e frio demais)
ref = np.asarray(Image.open(R + "arte/texturas/laje_cor.png").convert("RGB")).astype(float)
c = np.asarray(cor).astype(float)
c = (c - c.mean((0, 1))) / c.std((0, 1)) * ref.std((0, 1)) * CONTRASTE + ref.mean((0, 1))
cor = Image.fromarray(c.clip(0, 255).round().astype(np.uint8))
h = np.asarray(alt.crop(caixa).resize((LADO, LADO), Image.BILINEAR)).astype(float)
for eixo in (0, 1):   # desfoque gaussiano leve (σ≈1 px), com volta nas bordas: o ladrilho se repete
    h = sum(p * np.roll(h, k, eixo) for k, p in zip(range(-2, 3), (0.06, 0.24, 0.4, 0.24, 0.06)))
h *= 0.195   # metros (altura da caixa do modelo)

# Normal (convenção OpenGL, a do Godot): verde aponta para o topo da imagem.
px_m = tam_m / LADO
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px_m)
dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px_m)
n = np.dstack([-dx * forca, dy * forca, np.ones_like(h)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
img_n = Image.fromarray(((n * 0.5 + 0.5) * 255).round().astype(np.uint8))

cor.save(R + f"arte/texturas/piso_{nome}_cor.png")
img_n.save(R + f"arte/texturas/piso_{nome}_normal.png")
print("salvo", f"piso_{nome}_cor.png", f"piso_{nome}_normal.png")
