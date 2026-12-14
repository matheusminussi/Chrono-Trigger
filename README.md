# Snes9x Sync

Um launcher para o **Snes9x 1.60 (Windows)** que:

- **sincroniza seus saves entre computadores** usando um repositório privado seu no GitHub;
- **cria save states automáticos** a cada poucos minutos (protege contra queda de energia, travamento do PC, etc.), com confirmação de que o arquivo realmente foi gravado;
- **envia tudo para o GitHub** em segundo plano enquanto você joga e ao fechar o emulador.

São só dois arquivos, sem instalar nada além do Git:

| Arquivo | Para que serve |
|---|---|
| `Jogar Snes9x.bat` | Atalho que você abre para jogar (chama o script abaixo) |
| `sync-snes9x.ps1` | O script que faz o sync e o autosave |

> **Este repositório não contém ROMs nem saves.** Cada pessoa usa o **seu próprio** repositório privado para os saves e a **sua própria** ROM.

---

## O que você precisa

- Windows 10 ou 11 (usa o PowerShell que já vem no Windows)
- [Snes9x 1.60](https://www.snes9x.com/) para Windows (versão x64 ou x86)
- [Git para Windows](https://git-scm.com/download/win) (instale deixando tudo no padrão)
- Uma conta no [GitHub](https://github.com)
- Sua ROM (não fornecida aqui)

---

## Instalação (uma vez por computador)

### 1. Instale o Git e configure seu nome

Depois de instalar o Git, abra o PowerShell ou o Prompt de Comando e rode (com os **seus** dados):

```
git config --global user.name "Seu Nome"
git config --global user.email "seu@email.com"
```

### 2. Crie um repositório privado para os seus saves

No GitHub, crie um repositório novo, por exemplo `snes9x-saves`:

- Visibilidade: **Private** (privado)
- **Sem** README, sem .gitignore, sem licença (precisa estar vazio)

### 3. Prepare a pasta do Snes9x

Extraia o Snes9x em uma pasta, por exemplo `C:\Jogos\snes9x`. Abra o emulador uma vez e feche, para ele criar o `snes9x.conf`.

Depois abra o Snes9x, vá em **Config > Settings** (a tela com o menu "Directory") e deixe estes dois diretórios apontando para uma pasta `Saves` dentro da pasta do emulador:

- **SRAM** → `.\Saves`
- **Savestates** → `.\Saves`

(Na prática, no `snes9x.conf` ficam as linhas `Dir:SRAM = .\Saves` e `Dir:Savestates = .\Saves`.)

Por fim, confira em **Input > Hotkeys** (ou equivalente) se os atalhos padrão de salvar estado estão assim, porque o autosave usa eles:

- Salvar slot 3 = **Shift+F4**
- Salvar slot 4 = **Shift+F5**
- Salvar slot 5 = **Shift+F6**

### 4. Ligue a pasta `Saves` ao seu repositório

**Primeiro computador** (o que tem os saves, ou que vai criá-los). Abra o terminal, entre na pasta `Saves` (crie se não existir) e rode, trocando pela URL do **seu** repositório:

```
cd "C:\Jogos\snes9x\Saves"
git init -b main
git add -A
git commit -m "Saves iniciais"
git remote add origin https://github.com/SEU_USUARIO/snes9x-saves.git
git push -u origin main
```

(Se a pasta estiver vazia, o `git commit` não vai funcionar. Jogue e salve uma vez antes, ou crie um arquivo qualquer.)

Na primeira vez, o Git abre o navegador para você entrar no GitHub.

**Outros computadores.** Dentro da pasta do Snes9x (a `Saves` **não** pode existir ainda):

```
cd "C:\Jogos\snes9x"
git clone https://github.com/SEU_USUARIO/snes9x-saves.git Saves
```

### 5. Coloque o launcher e a ROM

1. Copie `sync-snes9x.ps1` e `Jogar Snes9x.bat` para a **pasta do Snes9x**, ao lado de `snes9x-x64.exe` e da pasta `Saves`.
2. Coloque a sua ROM em qualquer lugar e abra-a normalmente. **O nome do arquivo da ROM precisa ser idêntico em todos os computadores**, porque o save usa esse nome.
3. Se o Windows reclamar dos arquivos baixados ("Windows protegeu seu PC"), clique em **Mais informações > Executar assim mesmo**. Se preferir, clique com o botão direito no arquivo, **Propriedades**, e marque **Desbloquear**. Vale ler o script antes de rodar, ele é curto.

Estrutura final:

```
snes9x\
├── snes9x-x64.exe
├── snes9x.conf
├── sync-snes9x.ps1
├── Jogar Snes9x.bat
└── Saves\            <- repositório Git dos seus saves
```

---

## Como usar

1. **Abra sempre pelo `Jogar Snes9x.bat`** (não pelo `snes9x-x64.exe`). Se abrir direto, não há sync nem autosave.
2. Uma janela preta abre, baixa os saves mais novos do GitHub e abre o emulador. **Deixe essa janela aberta** enquanto joga.
3. Jogue normalmente. Enquanto isso:
   - o jogo grava o save dele (SRAM) sozinho (o Snes9x faz isso, configurável em *Auto-Save S-RAM*);
   - a cada **2 minutos** o script salva um **save state** (Shift+F4, F5 e F6, revezando) e confirma que o arquivo foi gravado;
   - a cada **5 minutos** ele envia as mudanças para o GitHub.
4. Quando terminar, **feche o emulador** e espere a janela preta mostrar **"Pronto"**. Só então vá para outro computador.

### Recuperar depois de uma queda de energia

Abra pelo `Jogar Snes9x.bat`, carregue o jogo e aperte **F4, F5 ou F6** para carregar o save state mais recente (veja a data dos arquivos `.003`, `.004` e `.005` na pasta `Saves`).

---

## Regras para não perder progresso

- **Nunca jogue nos dois computadores ao mesmo tempo.** Os saves são arquivos binários e o Git não consegue mesclá-los: um sobrescreveria o outro.
- Ao trocar de PC, feche o emulador no primeiro e espere o **"Pronto"** antes de abrir no segundo.
- Se ao abrir aparecer um aviso de **conflito** ou de falha ao baixar, não escolha "abrir mesmo assim" sem entender o motivo.
- O autosave só roda com a **janela do Snes9x em foco**. Fora de foco o jogo já fica pausado (opção "Pause When Inactive").

---

## Configurações do script

No topo de `sync-snes9x.ps1`:

```powershell
$IntervaloStateMin = 2     # minutos entre save states automáticos
$IntervaloGitMin   = 5     # minutos entre envios ao GitHub
```

Os slots usados pelo autosave (3, 4 e 5) foram escolhidos para não sobrescrever os save states manuais dos slots 0 a 2.

---

## Problemas comuns

| Mensagem ou sintoma | O que fazer |
|---|---|
| `Nao achei o executavel do Snes9x` | Os dois arquivos precisam estar **dentro** da pasta do Snes9x, ao lado do `.exe`. |
| `A pasta Saves ainda nao e um repositorio Git` | Faça o passo 4 (git init ou git clone dentro de `Saves`). |
| `push falhou` | Sem internet, ou o GitHub está bloqueado na sua rede. Ele tenta de novo depois, e o autosave local continua. |
| `[FALHOU] O save state nao foi gravado` | Confira os atalhos Shift+F4/F5/F6 no Snes9x e se a janela do jogo está em foco. |
| Erro de certificado em rede de empresa ou escola | Use outra conexão (como o roteador do celular). Não desative a verificação de certificado do Git. |
| Progresso não aparece no segundo PC | Confira se o nome da ROM é idêntico e se SRAM e Savestates apontam para `.\Saves`. |

O script grava um log em `sync-log.txt` (na pasta do Snes9x). Ele ajuda a entender o que deu errado.

---

## Limitações

- Funciona com o **Snes9x 1.60 para Windows**. Outras versões ou emuladores podem ter outros atalhos e pastas.
- O autosave "aperta" as teclas Shift+F4/F5/F6 por você. Em raras ocasiões isso pode coincidir com outra tecla que você esteja apertando.
- Save states dependem da versão do emulador e da ROM. Use a mesma versão do Snes9x e a mesma ROM nos dois computadores.
- Não é garantia contra todo tipo de perda: se o computador desligar no meio de uma gravação, o arquivo pode corromper. Por isso o autosave reveza três slots.

---

## Aviso sobre ROMs

Este projeto não inclui ROMs, nem incentiva obter jogos de forma ilegal. Use apenas ROMs de jogos que você possui.
