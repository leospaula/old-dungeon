#!/usr/bin/env python3
"""Segunda etapa do `assar_piso.gd`: recorta a área das pedras (tira a moldura do ladrilho), gera o normal map
a partir da altura e salva arte/texturas/piso_<nome>_cor.png e piso_<nome>_normal.png (1024 px).

Uso: python3 tools/assar_piso.py <pasta-do-assar_piso.gd> <nome> [tamanho_m=1.0] [forca=1.0] [contraste=1.0] [escuro=0.55] [manchas=0.45]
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
ESCURO = float(sys.argv[6]) if len(sys.argv) > 6 else 0.55   # multiplica a cor (pedra escura)
MANCHAS = float(sys.argv[7]) if len(sys.argv) > 7 else 0.45  # força das manchas de umidade (0–1)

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

# Envelhecimento (02/12: "parece que foi limpo recentemente"): pedra escura, sujeira nas juntas e manchas.
rng = np.random.default_rng(3)


def ruido_ciclico(celulas, sigma):
    """Ruído suave que se repete sem costura (o ladrilho é repetido no chão)."""
    r = rng.random((celulas, celulas))
    g = Image.fromarray((np.tile(r, (3, 3)) * 255).astype(np.uint8)).resize((LADO * 3, LADO * 3), Image.BICUBIC)
    g = np.asarray(g).astype(float)[LADO:2 * LADO, LADO:2 * LADO] / 255
    for eixo in (0, 1):
        for _ in range(sigma):
            g = (np.roll(g, 1, eixo) + g * 2 + np.roll(g, -1, eixo)) / 4
    return (g - g.min()) / (g.max() - g.min())


hn = (h - h.min()) / (h.max() - h.min())               # 0 = fundo da junta, 1 = topo da pedra
fundo = np.clip((0.8 - hn) / 0.35, 0, 1)                # juntas e bordas baixas
borda = fundo.copy()
for eixo in (0, 1):                                     # a sujeira "sobe" um pouco pela borda da pedra
    for _ in range(6):
        borda = (np.roll(borda, 2, eixo) + borda * 2 + np.roll(borda, -2, eixo)) / 4
c = np.asarray(cor).astype(float) / 255
cinza = c.mean(2, keepdims=True)
c = (c * 0.7 + cinza * 0.3) * ESCURO                    # menos saturação, bem mais escura
lodo = np.array([0.30, 0.27, 0.20])                     # marrom-esverdeado de terra úmida
c = c * (1 - 0.75 * fundo[..., None]) + lodo * 0.12 * fundo[..., None]
c *= (1 - 0.35 * borda)[..., None]
mancha = ruido_ciclico(6, 40) * 0.6 + ruido_ciclico(16, 12) * 0.4
c *= (1 - MANCHAS + MANCHAS * mancha)[..., None]                  # umidade e sujeira em manchas grandes
c *= (0.85 + 0.15 * rng.random((LADO, LADO)))[..., None]   # granulado
cor = Image.fromarray((c.clip(0, 1) * 255).round().astype(np.uint8))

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
