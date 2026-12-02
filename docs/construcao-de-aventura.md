# Construção de aventura: do texto à aventura jogável

Diário de método, escrito enquanto a **Aventura 1** é montada sala a sala. Cada etapa registra o que
foi feito, as decisões e o porquê. No fim da aventura, este documento vira uma ou mais **skills**: uma
IA recebe o texto de uma aventura, junto com os catálogos e o esquema, e gera o `aventura.json` que o
jogo carrega e roda sem montagem manual.

Este documento só cresce. Para cada sala nova, acrescente o que mudou no método, e não só o que foi feito.

---

## 0. Peças que o gerador usa (referência rápida)

| Peça | Onde | Para quê |
|---|---|---|
| Planta (geometria, áreas, portas, IDs) | `data/masmorra/layout.json`, fichas `arte/mapas/areas/area-<id>.png` | Onde cada coisa fica. Área, posição "C3" (letra = coluna, número = linha, a partir do canto superior esquerdo da caixa da área), porta "P17". |
| Esquema da aventura | `data/esquemas/aventura.schema.json` | O formato do JSON (o VS Code autocompleta). |
| Verificador | `python3 tools/validar_aventura.py <aventura.json>` | Confere esquema, referências, posições, cenas e PdMs. |
| Props | `data/catalogos/props.json` | Móveis e objetos com modelo 3D (`modelo3d`), tamanho e bloqueio. |
| Itens | `data/catalogos/itens.json` | Armas e equipamento: dano, estilo de luta e modelo 3D na mão. |
| Bestiário | `data/regras/monstros.json` | Números B/X dos monstros (CA, DV, ataques, moral, XP). |
| Modelos e animações de criaturas e PdMs | `data/regras/animacoes.json` (`criaturas`, `categorias`) | Modelo 3D, escala, categoria de animação e arma de cada criatura ou PdM. |
| Estilos de luta | `data/regras/estilos.json` | Pose de guarda e golpes por tipo de arma (besta, arco, duas mãos…). |
| Animações disponíveis | lista `pj` em `data/regras/animacoes.json` | O que um passo `anim` pode tocar (ajoelhar, levantar, golpe, besta-mirar, chutar-porta, levar-golpe, ouvir…). |
| Retratos | `arte/final/retratos/<id>.jpg` | Rosto no balão de fala e na caixa de escolha. |
| Cenas | `scripts/exploracao/cena.gd` (cabeçalho documenta todos os passos) | Executor das cenas roteirizadas. |

**A fazer (pedido do Leonardo, 27/11):** um documento de catálogo com tudo o que existe: cenários,
props, personagens, monstros, PdMs, itens, IDs, posições possíveis e o mapa. É a fonte que a IA geradora lê.

---

## 1. Ler a aventura e separar por parte e sala

- Fonte: vault `RPG/Masmorra Clássica/Aventura 1 - Fuga da Dungeon de Zastan.md`.
- Cada **parte** vira um item em `partes` (id, nome, áreas, criaturas). A parte define o **pacote de
  download** do navegador (`tools/empacotar.py`): props e criaturas da parte só baixam quando o grupo chega lá.
- Cada **seção** do texto vira uma área da planta, um evento ou uma cena. Mapear "sala 1", "sala 2"… do
  texto para os IDs da planta (`"1"`, `"2"`…) pela ficha da área.
- Nomes de PdMs e monstros ficam **genéricos** ("Hobgoblin", "Prisioneiro", "Guarda"). O papel e o nome
  próprio são decididos depois, pelo Leonardo.

## 2. Início, regras da casa e grupo

- `grupo` lista os personagens prontos disponíveis; `tamanho_grupo` diz quantos o jogador escolhe.
  A tela de escolha vem antes da aventura, e a ordem da escolha é a ordem de marcha.
- `inicio`: `capturados` (preso, `sem_equipamento`, `equipamento_em` área/pos/prop), `escada` ou `livre`.
- **Rolagens do texto que o jogo resolve com as fichas:** a aventura pedia 3d6 nos atributos. Decisão:
  usar os atributos das fichas prontas. Regra geral: **o jogo usa as regras normais** (PV, THAC0, CA das
  fichas; números dos monstros do texto quando ele os dá).

## 3. Cenário de cada área

- `luz`: `iluminado` (tochas de parede automáticas), `penumbra` (luz fraca e fria espalhada, por exemplo
  a que entra pela grade) ou escuro (sem nada).
- `props`: tipo do catálogo + `pos` (+ `giro`). Um prop que bloqueia tira as casas do caminho.
- `portas`: só as que mudam (`trancada` com `abre_com`, `inquebravel`, `emperrada`…). Grade de cela
  inquebrável = só abre com a chave.
- `leitura`: texto lido ao entrar na área pela primeira vez (vai para o registro).

## 4. PdMs (personagens do mestre)

Em `pdms`, por id: `nome`, `base` (id da criatura com modelo em `animacoes.json`, ou do bestiário),
`atitude`, `pv`, `ca`, `arma` (nome nas mensagens), `dano`, `arma3d` (item do catálogo na mão; `""` =
mão vazia), `empunhar` e `retrato`.

- O PdM **não entra no combate nem nos errantes**: é ator de cena. Bloqueia casas como qualquer pessoa.
- Aparece só quando alguém do grupo vê a casa dele (névoa), como os monstros.
- Arma na mão do PdM: `arma3d` com o item do catálogo (o carcereiro usa o `chicote`, desenhado pelo jogo
  como a funda: cabo trançado + tira de couro com física). Com `empunhar: true` ele fica em guarda com a
  arma à mostra. O passo `ataque` sem `anim` usa o golpe do estilo da arma.
- **Item que falta no catálogo vira item de verdade**, com modelo (ou desenho procedural), estilo de
  luta e lugar no arsenal do Ateliê, antes de ir para a cena.

## 5. Eventos e cenas

- **Evento** (`eventos`): `quando` (um gatilho) → `faz` (efeitos). Gatilho novo: `inicio` (segundos depois
  de a aventura começar). Efeito novo: `{"cena": "<id>"}`.
- **Cena** (`cenas`): lista de passos executados em ordem por `scripts/exploracao/cena.gd`. Enquanto a
  cena roda, o jogador só assiste: não anda, não abre porta, não troca quem lidera. A câmera continua
  livre, e um clique ou espaço pula a fala.
- **Sub-cenas** (`{"faz":"cena","id":…}`) evitam repetir trechos. Exemplo: `carcereiro-tranca` (fechar e
  trancar) e `carcereiro-sai` (guardas saem, depois o carcereiro) são usadas por mais de uma reação.
  **Separar "trancar" de "sair"** foi preciso porque uma reação tem uma fala entre as duas.

### 5.0 Encadear eventos e guardar o que a aventura muda
- Um evento pode esperar outro: `"quando": {"evento": "<id>"}` com `"atraso"` em segundos. A Seção 3
  começa 2 s depois de a cena do carcereiro terminar.
- O que a aventura muda e precisa ser lembrado (dívidas, informações já contadas, jogos interrompidos) vai
  em `aventura.estado`, que é o que entra no save.
- Informação que o grupo descobre vai para o **diário** (`tipo: "pista"`).
- Nome de PdM nos textos: `{pdm:<id>}` (por exemplo `{pdm:feiticeiro}`). O nome fica num lugar só
  (`pdms.<id>.nome`) e o Leonardo troca quando decidir.

### 5.1 Tabela de reações → passo `escolha`
A tabela do texto ("ação dos PJs → reação do PdM") vira uma `escolha`:
- cada linha vira uma opção (`texto`, `dica`, `faz`); a que encerra a situação leva `fim: true`;
- as opções sem `fim` fazem a escolha **voltar** (com `texto_depois`), como na mesa;
- o "último recurso" do texto vira `limite` + `ao_limite`: depois de N escolhas sem fim, ele acontece
  (os 12 guardas com bestas) e só sobram as opções com fim;
- `{agente}` e `{mais_forte}` nos textos viram nomes (quem age, maior FOR).
- **Dicas das opções (regra do Leonardo, 27/11):** o resultado de uma opção fica em suspense. A `dica`
  só aparece quando as opções envolvem **personagens diferentes** (quem age: "{agente} desfaz o nó") ou
  **testes** (a chance), para o jogador decidir quem é melhor para aquilo. Nunca descreve o que vai acontecer.
- **Ataques de cena são de verdade** (d20 contra THAC0 − CA, dano da arma), mas **a cena não derruba
  ninguém** (PV mínimo 1). Quem decide a luta é o combate, não a cena.

### 5.0b PdM que fica esperando o grupo → `interacao`
Recusou uma proposta? O PdM não some: vai para um canto (sentado) com um **ícone de conversa** em cima
(`interacao` {quem, cena}), e um clique nele roda a cena de novo. `fim_interacao` tira o ícone. O fluxo
vira uma pequena máquina de estados feita de cenas que se chamam: `pede` → `pede-de-novo` → `canto` (por
clique) → `desamarrar` → `propoe` → (aceitou) `rodadas` / (recusou) o ícone volta em `propoe` → (parou o
jogo) o ícone em `volta`.

### 5.1b Minijogos com PdM → passo próprio e genérico
Mecânica nova da aventura vira um **passo reutilizável**, e não código da sala. O jogo de dados do
prisioneiro virou `jogo_dados`:
- o PdM rola o dado dele, e cada personagem rola um dado diferente na ordem de marcha
  (`dados_grupo` [12, 10, 8, 6, 4]: o texto dizia "cada um escolhe outro dado");
- se alguém tirar mais, o PdM conta a próxima informação; se ele tirar mais, cada um deve `aposta` po;
  empate não conta;
- dá para parar e voltar depois (o progresso fica em `estado`);
- o dado gira em cima da cabeça de cada um (o mesmo efeito do d20 do ataque, com o número de lados).

### 5.2 Falas
- Balão sobre a cabeça de quem fala (retrato, nome e a fala entre aspas), que acompanha o personagem na
  tela. A fala também vai para o registro.
- Fica na tela por `max(2,6 s; 0,06 s por letra)`, ou até um clique.
- As falas são **escritas com palavras próprias** a partir do sentido do texto, curtas, no tom do PdM.

### 5.3 Câmera
- Passo `camera` {área, pos, dx, dz, distancia, inclinacao, guinada}: desliza até lá em 1–1,2 s.
- **No fim da cena, a câmera volta** à distância e aos ângulos que o jogador usava.
- **Corredor estreito entre paredes altas** (o vestíbulo 2 tem 2 casas de fundo): a 40–55° as paredes
  tapam o chão. Usar **68–72° de inclinação**, a 10 m, olhando do lado de onde a ação vem (do corredor
  para a cela, `guinada` −200). Escolher o sentido do giro pelo caminho mais curto a partir do ângulo do
  jogador (de −30 para −200, e não para +160).
- Conferir sempre **com imagem**: `--teste=carcereiro --fotos=<prefixo>` (uma foto a cada 1,5 s, ou
  `--fotos-ritmo=`). Para estudar um ângulo: `--camera-fixa --alvo-casa=x,y --camera=d,i,g`.

### 5.4 Movimento
- Ritmo de cena: quem anda numa cena vai a 72% do passo normal (correndo, 130%): `VEL_CENA` em
  `cena.gd`. No ritmo do jogador, os PdMs pareciam apressados (Leonardo, 27/11).
- Jogar dados não tem animação: os números só giram em cima das cabeças.
- Um ator só: `andar` (vai para a casa pedida ou para a livre mais perto; `junto` = não espera chegar).
- **Grupo de PdMs: `andar_grupo`**, a mesma mecânica da fila do grupo do jogador. Pedido do Leonardo:
  controlar o grupo, e não um de cada vez, para ficar fluido e ninguém montar em ninguém.
  - Lidera quem está mais perto do destino. O destino **mais fundo** fica com quem lidera, e os mais
    rasos com quem vem atrás. Na saída de 4 guardas enfileirados, puxar a fila pelo que estava mais longe
    da porta fazia um passar por dentro do outro.
  - A cada passo de quem lidera, cada um anda até a casa que o da frente deixou (no máximo 3 casas, sem
    atravessar ninguém). Quando quem lidera chega, os outros vão para os seus destinos, um de cada vez,
    com 0,25 s de intervalo.
  - **Saída em ordem:** primeiro o grupo (guardas), depois o líder da cena (carcereiro). Nunca os dois juntos.
  - Medida: `--medir-grupo` imprime a menor distância entre dois PdMs durante cada `andar_grupo`. Aceito
    ≥ 1,2 m (uma casa = 1,5 m).
- PJs em cena: `grupo` {deitar, levantar, recuar} e `pj` (quem age vai até a porta, rastejando ou
  correndo, e anima).

### 5.5 Poses
- **Deitar no chão:** a animação `levantar` de trás para a frente, segura no tempo 0 (estendido de
  costas). Segurar a 55% deixava o personagem sentado. Como não há animação de bruços, a fala diz
  "deitado no chão", e não "de cara no chão".
- **Levantar de joelhos:** `"anim": "ajoelhar:reverso"`. A animação `levantar` é para quem está **deitado
  no chão**: usada depois de ajoelhar, ela derruba o personagem antes de levantar.
- **Mãos amarradas:** a mão direita um pouco acima e à frente da esquerda; com as duas na mesma altura, uma
  atravessava a outra. `pose: "amarrado"` liga uma IK de dois ossos nos braços
  (`scripts/visual/maos_amarradas.gd`), que funciona por cima de qualquer animação (parado, andando,
  sentado), com uma corda nos pulsos. `pose: "solto"` solta aos poucos. Sem isso, a opção "desamarrar"
  não faz sentido na tela.
- **Sentado no chão:** `pose: "sentado"` = o "levantar" parado em 30% (joelhos para cima). Em 15%, fica
  reclinado para trás. `pose: "em_pe"` levanta dali.
- **Desamarrar, entregar, conversar:** o personagem só vai até o PdM e os dois se olham de frente
  (`pj` com `ir: "pdm:<id>"`). Não precisa ajoelhar.
- **Ameaça armada:** quem ameaça entra em **pose de combate do estilo da arma** (`guarda`: saca a arma
  e usa a guarda do estilo; besta = `besta-guarda`) e então **mira** (`mirar: "besta-mirar"`, segura em
  0,9 s). Na pose normal, a besta ficava solta na mão, num ângulo errado (print do Leonardo).
- Correndo para a posição, a arma fica guardada; ela só aparece quando o PdM toma a guarda.
- Trancar e destrancar: pausa curta mais a mensagem ("uma chave gira…"). O `examinar-ajoelhado` ficou
  estranho para uma fechadura na altura da cintura.

### 5.6 Portas por evento
- `abrir_porta` (`fresta` = só entreabre, no visual, sem liberar a passagem), `fechar_porta` (as folhas
  voltam; luz e visão param de passar, mas a grade continua deixando ver) e `trancar_porta` (estado
  `trancada` + barrada: monstros e PdMs não atravessam).

## 5.7 Seções como pontos de partida (`secoes`)
Cada seção nova ganha uma entrada em `secoes` no aventura.json, para ser testada sozinha:
- `preparar`: passos de cena que montam o mundo como ele estaria naquele ponto (PdMs onde estão, poses,
  portas). Exemplo: na seção 3, o prisioneiro já está amarrado na cela e o carcereiro na sala 4;
- `estado`: o que o `aventura.estado` já teria (dívidas, jogos…);
- `eventos_feitos`: eventos de antes, que não devem disparar;
- `evento` (ou `cena`): o que começa a seção, e `atraso`.

Abrir: `tools/secao.sh <id>` (sem argumento, lista as seções), ou `--aventura=<id> --secao=<id>`. O grupo
padrão entra sem a tela de escolha (`--escolher` para ver a tela; `--grupo=a,b,c` para escolher). Com
`--escolhas=a,b,…` as escolhas se respondem sozinhas (para os testes sem tela).
**Regra do método: ao terminar uma seção, ela entra em `secoes`.**

## 6. Verificação de cada sala
1. `python3 tools/validar_aventura.py data/aventuras/<id>/aventura.json` → "tudo certo".
2. Cena sem tela, todas as ramificações: `--teste=<cena> --escolhas=a,b,c` (respostas automáticas).
   Conferir a ordem das falas, o estado final das portas e onde cada um termina.
3. Cena com imagem: `--fotos=`. Folha de contato com as fotos e inspeção quadro a quadro (luz, câmera,
   pose, sobreposição).
4. Regressão: portas, procurar, tocha, fosso, ocupacao, corpo, marcas, combate, separar, cela.

---

## Diário por sala

### Sala 1 — a cela (26/11)
Grupo preso, sem equipamento; grade P17 trancada e inquebrável; penumbra; catres em A4 e D4; pilha de
equipamento na sala 4 (F5). Retratos e modelos dos PdMs criados antes (arte no padrão do elenco).

### Sala 2 — o carcereiro e o prisioneiro (27/11)
- Gatilho: `inicio: 10` (10 s depois de a aventura começar).
- Cena `carcereiro`:
  1. passos no corredor;
  2. câmera no vestíbulo;
  3. hobgoblin e prisioneiro surgem na sala 4 e vêm juntos (`andar_grupo`) até a frente da grade;
  4. a fala manda deitar;
  5. quem está colado na grade recua;
  6. `escolha` com as 5 reações da tabela, `limite: 3`, com os guardas como último recurso.
- Reações:
  - **deitar** (fim): abre a grade, empurra o prisioneiro para dentro, tranca, sai.
  - **recusar**: chicotada de verdade pelas barras.
  - **correr para a grade**: a grade entreabre, o PJ corre, ele bate e tranca antes; o PJ leva o tranco.
  - **fingir doença** (fim): o PJ rasteja até a grade; ele abre, joga o prisioneiro em cima, tranca, ri, sai.
  - **forçar as barras**: o mais forte tenta; o hobgoblin balança as chaves fora de alcance.
  - **Último recurso:** 4 guardas com bestas (o texto fala em "uma dúzia enche o vestíbulo e o corredor")
    vêm em grupo, tomam a guarda de besta e miram na cela.
- O prisioneiro fica na cela como PdM, para a seção 3 (o jogo de dados).

### Seção 3 — o jogo de dados do prisioneiro (27/11)
- Evento `prisioneiro-dados` encadeado na cena do carcereiro (2 s depois).
- O prisioneiro pede para desamarrar as mãos: escolha "desamarrar" (quem age vai até ele, ajoelha, desfaz o
  nó, se levanta) ou "deixar amarrado". As duas seguem.
- "Informação custa 2 po… ninguém tem, então vamos jogar" → `jogo_dados` com as 5 informações do texto, na
  ordem. Depois da 5ª ele para e lembra as dívidas.
- **Correção do Leonardo (27/11):** o prisioneiro entra de mãos amarradas e só joga e conta coisas
  **depois de solto**. Recusou soltar: ele propõe o jogo mas exige ser solto; recusou de novo: ele senta no
  canto com o ícone. Solto, ele **pergunta se o grupo aceita** o jogo; aceitando, explica as regras, **pega
  o d20**, e o grupo escolhe quem fica com cada um dos outros dados (`escolher_dados`, do maior para o menor).
- **Decisão de leitura:** "cada PJ escolhe outro dado" = cada um com um dado **diferente** (d12, d10, d8, d6,
  d4), que fecha com os 5 personagens. Ganha quem passar o d20 dele.
- Conferência: `--teste=eventos --escolhas=deitar,desamarrar,jogar,…` roda a aventura a partir do primeiro
  evento, com os encadeados; imprime o `estado` e as pistas do diário.

### Seção 4 — o prisioneiro se declara chefe da cela (30/11)
- **Decisão do texto:** "cada jogador rola 3d6 para os atributos" **não vira mecânica**: o jogo usa os
  personagens prontos, e as fichas já têm os atributos. A seção vira uma cena curta que **mostra** os
  atributos (passo `atributos`: uma linha por personagem no registro) e mantém a fala do PdM.
- **Texto que depende das fichas:** `{maior:for}`, `{menor:int}` etc. viram o nome de quem do grupo tem o
  maior/menor valor; o mesmo vale em `quem` e no `para` do `olhar` (`"maior:int"`). Assim a fala "nem o
  mais forte de vocês…" aponta para o personagem certo, qualquer que seja o grupo escolhido.
- **"Deixe-os reagir"** vira uma `escolha` com as reações possíveis (aceitar, discordar, rir). "Antes de
  virar briga" = a ameaça fica só na pose (guarda de punho, `impacto-guarda` com `ate`) e numa `mensagem`;
  não há ataque.
- **Encadear seções:** a seção começa quando a anterior acaba, por qualquer caminho. O jogo de dados acaba
  de dois jeitos (o grupo para, ou ouve tudo): `ao_parar` e `ao_fim` têm o passo `{"faz": "evento", "id":
  "prisioneiro-chefe"}`. O evento não tem `quando` (só dispara por esse passo), roda uma vez só e espera a
  cena atual acabar.
- **Teste:** `secoes` ganhou a "4"; `tools/testes.txt` tem `secao4`, `dados_fim` (joga até as 5
  informações, semente 7 = 9 rodadas) e a `aventura1` passando pela seção 4. Tempo de jogo da cena: ~26 s
  (aceitar) a ~33 s (discordar).
- Falta: animação própria de ameaça (murro na palma da mão) e de "eu mando aqui"; hoje são `impacto-guarda`
  e `vitoria-braco` da biblioteca.

### Seção 5 — os pães (30/11)
- **Tabela de métodos do livro → escolha com teste resistido** (regra da casa, Regras B-X §12): o limite
  do livro ("For 14+") vira o **atributo do PdM** que resiste (`pdms.prisioneiro.atributos`), e cada opção
  tem `teste: {atributo, contra: "prisioneiro"}`: 1d20 ≤ atributo + 10 − atributo do PdM. O botão mostra
  "FOR 16 × 14 · 60%", o d20 rola em cima de quem tenta e o registro mostra a conta. `sucesso` e `falha`
  são as duas linhas da tabela. Limite sem oponente (Con 12+ das migalhas): `dificuldade: 12`, mesma conta.
- **Por que não comparar direto com a ficha:** no livro a sorte estava nos 3d6 da Seção 4; com fichas
  prontas, comparar sem dado deixa o resultado decidido antes da escolha. Regra de leitura para o
  gerador: **todo "Atributo N+" do texto vira teste com d20** (resistido se houver quem resista).
- **"Cada PJ declara"** → passo `cada_um` com uma cena por pessoa (`paes-vez`), na ordem de marcha; `agente`
  e `{agente}` são quem está na vez. `interromper` encerra as vezes (a opção "todos juntos").
- **Quantidades da história** (10 pães) → contador `estado` (`paes_prisioneiro`); `item` com `de_estado`
  tira do contador e nunca dá mais do que sobrou; `se` decide pelo contador ou por atributo (migalhas com
  CON 12+). Nos textos, `{estado:paes_prisioneiro}`.
- **Objeto jogado** → passo `prop` com `de`: quem joga anima o arremesso e o prop voa em arco até a casa.
- **Encadear:** evento `paes` com `quando: {evento: "prisioneiro-chefe"}` e `atraso: 3`.
- **Gancho para a seção 6:** perdeu pão → berro ("LADRÕES!"); ficou com tudo → ri alto mastigando; nos dois
  casos "o barulho ecoa pelo corredor".
- Testes: `secao5` (todos conseguem), `secao5_todos`, `secao5_nada`, com `--dados=1,1,…` para forçar o
  caminho sem depender da sorte; `aventura1` vai do começo até aqui.
- Falta: som da cesta caindo e do berro do prisioneiro (hoje mudos); animação de agachar sobre a comida
  (hoje `ajoelhar` parado no meio).

### Seção 6 — o plano de fuga (30/11)
- **"Ele topa qualquer coisa plausível"** → escolha com planos fechados (o jogo não lê texto livre):
  algemar um e atacar (o plano do PdM), fingir doença, emboscada na grade, e "não temos ideia" (o PdM
  propõe o dele, como manda o livro). Ideia para o gerador: a sugestão do PdM vira **duas** opções, a
  própria e a de "sem ideia", que chega nela.
- **Quem faz a isca** → passo `escolher_pj` (botão com cada nome; vira o `agente` dos passos seguintes e
  fica em `estado.plano_isca`). Respostas de teste: `pj:Nome`.
- **A escolha vale depois:** o plano fica em `estado.plano`; o efeito é da Seção 7 (a luta). O livro não diz
  o que cada plano muda: decidir junto com a luta.
- Encadeamento: evento `plano` com `quando: {evento: "paes"}`.
- Testes: `secao6` (algemar, Durgo), `secao6_ideia`, `secao6_doente`.

### Seção 7 — a luta na cela (30/11)
- **Decisões do Leonardo (página de escolha):** A1 o prisioneiro luta do lado do grupo, controlado pelo
  jogo; N1 corrigido: quem cai a 0 PV fica desacordado e acorda com 1 PV se o grupo vencer; se todos caem,
  a aventura acaba (regra provisória até a regra opcional de ferimentos); E3 cada plano monta a luta.
  Só **1 poção de cura** (não uma por pessoa): o Leonardo vai dar sentido à comida como cura.
- **Luta de verdade numa cena** → passo `combate {monstros, aliados, surpresa, vitoria, derrota}`: os PdMs
  viram monstros (moral, XP e movimento da criatura base), os aliados agem na vez do grupo; a cena fica
  parada enquanto o jogador luta e continua pela `vitoria`.
- **Surpresa do livro** ("só os monstros rolam 1d6; 1–2 = rodada livre dos PJs") → passo `surpresa {n}`
  antes da luta, porque o resultado muda a cena (a isca só é algemada se a surpresa falhar); o `combate`
  seguinte usa o resultado.
- **Planos (E3):** algemar → ele vai até a isca, surpresa 1–3; falhou, a isca começa algemada (`algemar`;
  a 1ª vez dela é gasta se soltando). Fingir doença → a isca deita (`pose deitado`), ele entra com 1 goblin,
  surpresa 1–3. Emboscada → o grupo se cola na grade (`grupo encostar`), surpresa 1–2.
- `se` compara texto (`"estado": "plano", "igual": "doente"`); `quem`/`ate` aceitam `"estado:plano_isca"`.
- **Cuidado ao fazer surgir:** casa com prop que bloqueia (a mesa do carcereiro) prendia o goblin para
  sempre; `surgir` agora evita casas bloqueadas.
- Testes: `--auto-combate` joga a vez dos personagens como a de um aliado; luta com mais de 40 rodadas
  falha na hora. `secao7` (surpresa forçada a falhar: algemado), `secao7_surpr` (forçada a dar certo).
- Falta: som das algemas fechando (usa `correntes`), animação de algemar.

### Seção 8 — o goblin da sala 3 (01/12)
- **Decisões do Leonardo (página de escolha):** A1 o prisioneiro anda com o grupo depois da cela e luta em
  toda luta (controlado pelo jogo); B1 o goblin que foge corre pelas salas 4, 5 e 6 e vai avisar os guardas
  (`estado.goblin_fugiu = 1`: na Seção 9 os guardas não podem ser surpreendidos); C1 ouvir na porta segue a
  regra normal (quem ouviu não é surpreendido).
- **Gatilho `porta_aberta`:** o evento dispara quando alguém **do grupo** abre a porta (abrir, forçar,
  chave). PdM passando por porta fechada não dispara: os goblins da Seção 7 abriram a P13 ao passar.
- **Continuidade entre seções:** a luta da Seção 7 deixa a P13 e a P14 abertas. A vitória fecha a P13 ("alguém
  fechou pelo outro lado") e põe o goblin lá dentro. Conferir sempre o que a seção anterior deixa aberto,
  morto ou fora do lugar (o teste `eventos` imprime as portas abertas e os companheiros).
- **Companheiro** → passo `companheiro {quem, seguir}`: o PdM vem no fim da fila, segue o modo de movimento
  e entra como aliado em toda luta (errantes e cenas).
- **"Surpresa para ambos; se o goblin tiver a chance, foge"** → no `combate`: `surpresa_grupo: 2` (o grupo
  rola também, a não ser que tenha ouvido o monstro), `foge_primeiro {quem, para, chave}` (se ele agir antes
  de qualquer um do grupo — rodada de surpresa ou iniciativa — corre até `para`, abrindo as portas, e some)
  e `sem_grito` (o grito já tocou na cena).
- **Ouvir PdM:** PdM com `atitude: hostil` conta como monstro (ouve-se atrás da porta, impede o descanso);
  `som_ouvir` diz o que se ouve dele ("um chiado nervoso e unhas raspando na pedra").
- O corredor 3 é escuro e o grupo não tem tocha: o goblin aparece como "algo no escuro" (regra de visão).
- Testes: `secao8_foge` (grupo surpreendido: foge), `secao8_luta` (goblin surpreendido: luta e cai),
  `secao8_ouvir` (ouviu: grupo não é surpreendido; perde a iniciativa: foge).

### Seção 9 — os guardas da sala 4, fim da Parte I (02/12)
- **Gatilho `entrar_area`:** alguém do grupo pisa na área; o grupo para ali e a cena começa. Com
  `"estado": {chave: valor}` no `quando`, só dispara se o estado bater; com `"uma_vez": false`, pode repetir
  (um evento não começa de novo enquanto ainda está rodando).
- **"Um homem grita; 2 guardas entram pela outra porta"** → `surgir` os guardas na sala 5, `som voz_humano` +
  `mensagem` com o grito, `abrir_porta P18` (já aberta se o goblin fugiu por ela) e `andar` para dentro.
- **Continuidade da Seção 8:** `se goblin_fugiu = 1` → fala própria e combate com `surpresa: 0` (os guardas
  não rolam surpresa); senão, os dois lados rolam (1–2).
- **"PJs inconscientes → voltam à cela"** → `derrota`: passo `recapturar {area, pos}` (todos acordam com PV
  cheios na cela, com o prisioneiro; sai da tela "O grupo caiu"), `fechar_porta`/`trancar_porta` P17, os
  guardas voltam para a sala 4 e `estado guardas = de_volta`. As chaves do carcereiro ficaram com o grupo:
  a porta ganhou a opção **Abrir com a chave** (`portas.<id>.abre_com`), e o evento `sala-4-revanche`
  (entrar_area 4 + guardas = de_volta, uma_vez false) refaz a luta. A luta fica numa cena própria
  (`sala-4-luta`) chamada pelas duas.
- **"No bolso dos guardas, 1 poção para Axel e 1 por PJ"** → passo `beber {quem}` (com PV cheio ele guarda)
  e `cada_um` com `item`.
- **"Numa pilha: armaduras"** → no jogo o grupo começou **sem o próprio equipamento** (`inicio.sem_equipamento`,
  guardado em `equipamento_em`: a pilha da sala 4). Passo `devolver_equipamento`: cada um pega de volta
  armas, armadura, mochila e moedas, nos lugares de sempre; o que pegou no caminho vai para a mochila.
- **"Fim da Parte I: anote monstros, poções, algemas, fugitivos"** → passo `fim_parte {parte}`: resumo no
  registro e no diário, letreiro no centro da tela e `estado.parte-1 = concluida`.
- **Luz:** a sala 4 é cercada por outras áreas e as tochas automáticas só iam em parede "de fora": ficou
  sem tocha, e os guardas apareciam como "algo no escuro". Agora a parede entre duas áreas também recebe
  tocha (fora portas, aberturas e grades); o vestíbulo ganhou a segunda tocha.
- Testes: `secao9` (vitória, equipamento, fim da parte), `secao9_goblin` (goblin fugiu: guardas sem
  surpresa), `secao9_cela` (perde com 1 PV, acorda na cela, abre com a chave, revanche). Argumentos novos de
  teste: `--estado=chave:valor` (muda o estado da seção) e, no `--teste=sala4`, `--pv=1` e `--revanche`.

### Som das cenas (27/11)
- Cada momento da aventura ganha som de três jeitos, nesta ordem de preferência:
  1. **automático pelo evento do jogo** (porta, grade, passo, golpe, dado, tocha): nada a escrever na cena;
  2. **automático pela criatura** (`data/sons.json` → `criaturas`): cada `fala` toca a `voz` de quem fala,
     e o combate toca `alerta`, `dor` e `morte`; uma fala pode pedir outro momento (`"voz": "riso"`) ou
     nenhum (`"muda": true`);
  3. **passo `som` na cena** para o que o texto descreve e o jogo não faz sozinho: `{"faz": "som", "som":
     "chaves", "quem": "carcereiro", "volume": -4, "espera": 1.2}` (sem `quem`, toca sem posição).
- Regra de leitura do texto: todo verbo de ruído na narração ("o tilintar de chaves", "estala o chicote nas
  barras", "passos pesados") vira um passo `som` logo depois da `mensagem`.
- O que falta de som por seção fica em `Sons por cena` no cofre; o validador recusa `som` que não existe.
- **Escolha de material** (sons, arte): página local com um código por opção, prévia, link, caixa de marcar
  e campo de observação; o Leonardo devolve os códigos. É o padrão para qualquer decisão entre opções.

### Cenário vivo: props além do livro (02/12)
- **Regra:** a cada parte da aventura, levantar props e ajustes de cenário **além do que o livro pede**, para
  a masmorra parecer antiga, meio abandonada e com gente e bicho morando nela, nunca vazia e nova. Os
  props viram um **acervo** para a masmorra inteira; cada sala recebe só uma seleção (tudo junto polui).
- **Como se escolhe:** página de escolha com o levantamento por sala (o do livro com código L, o resto
  por tema: kit da masmorra, marcas de lugar antigo, sala a sala); depois outra com 2 versões de cada
  rascunho. A Parte I teve 42 escolhidos (escolhas em `arte/final/props/escolhas-parte1.json`; os rascunhos ficam em `arte/rascunhos/aventura1/props-parte1/`, fora do git, no backup do Drive).
- **Gasto:** rascunho = imagem GPT Image 2.6 (~1,25 crédito do Higgsfield), com mesa, pilha e tocha como
  referência de estilo. Modelo 3D (Tripo, 40 créditos) **só para o que entra na parte agora**; o resto
  fica com o rascunho escolhido, para gerar quando uma sala pedir (`3d_depois` no escolhas.json).
  `tools/gerar_props.py` gera e registra o id de cada tarefa (rodar desacoplado: `setsid nohup`), e
  `--import` deixa a textura em 512 px (sem isso o pacote da Parte I foi a 305 MB).
- **Tipos de prop** (`montagem` no catálogo, montados por `scripts/visual/cenario.gd`):
  - `chao`: modelo no chão; tamanho por `altura_m` ou `largura_m` (medido no modelo); com os dois, a mesa
    e o banco esticam no comprimento (o Tripo devolve a mesa alta demais se escalar só pelo comprimento);
  - `parede`: costas na parede do `lado` (N/S/L/O) da casa; `costas` diz o lado chato do modelo (o Tripo
    põe a frente em +x: costas `-x`);
  - `decalque_parede` / `decalque_chao`: imagem com transparência num quadro (o renderizador do navegador
    não tem Decal); a imagem tem que vir **sem pedra ou tijolo de fundo**, só a marca;
  - `efeito`: `poeira` (partículas na luz), `goteira` (gota + poça com reflexo), `fumaca` (tocha apagada).
  - `comportamento: "rato"`: fareja, dá corridinhas e foge para uma fresta quando o grupo chega perto.
- **No uso** (props da área): `pos`, `giro` (múltiplo de 90), `lado`, `desloca` [x, z] em metros para
  encostar em canto, `y_m` (ex.: restos em cima da mesa), `escala`. Props só aparecem depois que alguém
  vê a casa deles. Sala grande ganha tochas a mais: `areas.<id>.tochas = [{pos, lado}]`. Toda tocha de
  parede ganha fuligem acima, sozinha.
- **Parte I montada:** cela (catre com cobertor, trapos e palha, balde, tigela, riscos de dias, argolas,
  limo, teia, goteira, rato), vestíbulo (chaveiro, lista de presos, teia, prato com ossos), corredor
  (tocha apagada com fumaça, ninho do goblin, rabiscos, limo, ossos, lajotas quebradas, teia, rato),
  sala 4 (pilha de equipamento, mesa comprida com bancos e restos de jogo, cadeira, barris, brasão,
  suporte de bestas, estandarte, cascalho, rachadura, lajotas, teia, rato, poeira, +2 tochas no sul).
- **Cuidado ao mobiliar:** ver as casas que as cenas usam (`surgir`, `andar`) antes; prop de chão em
  casa onde alguém para fica atravessado (o vestíbulo é todo usado: lá só coisa de parede ou de canto).
