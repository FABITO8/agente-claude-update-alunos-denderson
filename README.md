# agente-claude-update-alunos-denderson

Atualiza um agente Claude (Claude Code CLI rodando em Tmux + systemd) que já existe na sua VPS pra a versão mais recente da Naia/Avalanche, adicionando 4 skills novas:

- **gerar-proposta-comercial** — agente cria proposta single-page (HTML+tabs+pricing) → repo privado → deploy Vercel → DNS no seu domínio
- **gerar-landing-page** — 10 templates (NYOS, Matrix, VSL, Agência Premium, Evento, Lançamento, SaaS, Consultor, Wedding, Lead Capture). Agente pergunta qual antes de gerar
- **analisar-instagram-bmad** — pipeline 10 etapas, 3 chamadas Gemini, dossiê HTML cinematográfico publicado em `USERNAME.SEUDOMINIO.com`
- **criar-subagente** — agente principal cria novos subagentes sob demanda (SDR especialista, copy de nicho, analista, etc) com config validada

## Como usar (5 min, sem mexer em terminal)

1. Abra o Claude Code no seu PC ([claude.com/code](https://claude.com/code) ou Cursor IDE)
2. Cole o prompt de [prompt-instalador.txt](./prompt-instalador.txt)
3. Responda as perguntas (IP da VPS, usuário, senha, confirmação de backup)
4. O Claude Code do seu PC faz SSH na sua VPS, detecta a versão atual do Claude Code CLI, faz backup completo do `~/.claude/`, baixa as 4 skills, registra em `~/.claude/skills/`, reinicia o agente (tmux/systemd) e valida ponta a ponta
5. Em ~5 minutos seu agente já tá no ar com as 4 skills novas

## Documentação

- [INSTRUCAO-PARA-ALUNO.md](./INSTRUCAO-PARA-ALUNO.md) — passo a passo leigo
- [UPGRADE-AGENTE.md](./UPGRADE-AGENTE.md) — manual técnico do upgrade
- [CHANGELOG.md](./CHANGELOG.md) — o que vem nesse upgrade
- [docs/COMPATIBILIDADE.md](./docs/COMPATIBILIDADE.md) — versões suportadas
- [docs/TROUBLESHOOTING.md](./docs/TROUBLESHOOTING.md) — erros comuns

## Pré-requisito (1 vez)

Pra os deploys das skills (propostas, landing pages, dossiê BMAD) funcionarem, configure no `.env` do agente (default `/opt/naia-agent/.env` ou `~/.naia/.env`):

```
DOMINIO_BASE=meunegocio.com.br        # seu domínio raiz
CLOUDFLARE_DNS_TOKEN=...               # token API Cloudflare zone
CLOUDFLARE_ZONE_ID=...                 # zone ID do seu domínio na Cloudflare
GH_TOKEN=...                           # PAT GitHub (escopo repo)
GH_OWNER=seuuser                       # seu user/org no GitHub
VERCEL_TOKEN=...                       # token Vercel
VERCEL_SCOPE=seuteam                   # scope (team) Vercel
INSTAGRAM_API_KEY=...                  # opcional, pra skill BMAD Instagram (provedor de dados publicos)
GEMINI_API_KEY=...                     # opcional, pra skill BMAD Instagram
```

O upgrade detecta esses valores e avisa se faltar algum.

## Compatibilidade

- **Claude Code CLI 2.x** (testado em 2.1.81 e mais novo) ✅
- **Claude Code CLI 1.x** — possível mas requer atualização manual antes
- VPS Ubuntu 22.04+ ou macOS 13+
- Tmux 3.x

## Idempotente

Pode rodar `update.sh` várias vezes sem quebrar nada. Backup é incremental (com timestamp). Rollback documentado em 5 passos.

## Issues / Suporte

https://github.com/denderson2013-bot/agente-claude-update-alunos-denderson/issues

## Licença

MIT
