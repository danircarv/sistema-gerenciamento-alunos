# IHP Project

This is an IHP (Integrated Haskell Platform) project with a GitHub Actions workflow for continuous integration. For more information about IHP, see the [IHP Documentation](https://ihp.digitallyinduced.com/Guide/).

## Rodando em outra máquina

Pré-requisitos: Nix (multi-usuário, com flakes) e direnv. No Windows, use o WSL (Ubuntu); o Nix não roda nativamente no Windows.

1. **Use um usuário comum, nunca o root.** O PostgreSQL se recusa a rodar como root (`initdb: cannot be run as root`), então o `devenv up` falha. Não rode com `sudo`. No WSL, se o Ubuntu abre direto como root:
   ```bash
   adduser seu-usuario && usermod -aG sudo seu-usuario
   printf '[user]\ndefault=seu-usuario\n' | sudo tee -a /etc/wsl.conf
   ```
   Depois, no PowerShell: `wsl --terminate Ubuntu` e abra o Ubuntu de novo.
2. **Clone dentro do Linux** (`~/`), não em `/mnt/c/...`. Nas pastas do Windows o Postgres não consegue criar o banco (permissões e sockets) e tudo fica lento. Se o clone foi feito com `sudo`, corrija o dono: `sudo chown -R "$USER" ~/sistema-gerenciamento-alunos`.
3. **Libere o cache do IHP** (senão o Nix compila tudo do zero, o que pode levar horas). Em `/etc/nix/nix.conf`, adicione seu usuário em `trusted-users = root seu-usuario` e reinicie o daemon: `sudo systemctl restart nix-daemon`.
4. **Ative o direnv** no seu shell (`eval "$(direnv hook bash)"` no `~/.bashrc` ou `eval "$(direnv hook zsh)"` no `~/.zshrc`) e, na pasta do projeto, rode uma vez:
   ```bash
   direnv allow
   ```
   Sem isso aparece `devenv: command not found`.
5. **Suba o app:** `devenv up` e acesse http://localhost:8000. As portas 8000, 8001 e 8002 precisam estar livres.

Banco de dados num clone novo: o primeiro `devenv up` cria o banco a partir de `Application/Schema.sql` e `Application/Fixtures.sql`, que já contêm todas as migrations. **Não rode `migrate` num clone novo**: ele tentaria aplicar de novo o que já existe e falharia (ex.: `column "weight" already exists`). Use `migrate` só num banco já existente, depois de puxar migrations novas (`git pull`).

Chave de criptografia: o CPF dos alunos é gravado cifrado (AES-256-GCM). Em desenvolvimento o app usa a chave fixa de `Config/Config.hs`. Em produção, defina `APP_CHAVE_CRIPTOGRAFIA` com 32 bytes em base64 (`head -c 32 /dev/urandom | base64`); sem ela o app não sobe. Trocar a chave deixa ilegíveis os CPFs já gravados.

## Usuários de teste (ambiente de desenvolvimento)

Criados por `Application/Fixtures.sql`. São só para desenvolvimento local; não use em produção.

| Papel | E-mail | Senha | Pode |
|---|---|---|---|
| Administrador | `admin@escola.com` | `admin123` | Tudo |
| Professor | `professor@escola.com` | `professor123` | Consultar tudo e lançar/editar notas |

## Documentação

| Documento | Conteúdo |
|---|---|
| [docs/ARQUITETURA.md](docs/ARQUITETURA.md) | Camadas, módulos, tratamento de erros, segurança |
| [docs/adr/](docs/adr/README.md) | Decisões de arquitetura, uma por arquivo |
| [docs/TESTES.md](docs/TESTES.md) | Testes unitários e de integração |
| [docs/TESTE-DE-STRESS.md](docs/TESTE-DE-STRESS.md) | Como rodar e ler o teste de stress |
| [docs/SPRINT-5.md](docs/SPRINT-5.md) | Onde está cada requisito da Sprint 5 |

## Testes

```bash
nix flake check --impure     # testes unitários, de integração e build (o mesmo do CI)
./Stress/rodar.sh            # teste de stress, com o app no ar (devenv up)
```

Verificação de saúde, sem login: `curl http://localhost:8000/Saude` responde `{"status":"ok"}`
(ou 503 se o banco estiver fora do ar).

## GitHub Actions Workflow

This project includes a GitHub Actions workflow that builds the project and runs its test suite via `nix flake check`. The workflow is defined in [`.github/workflows/nix-flake-check.yml`](.github/workflows/nix-flake-check.yml).

### Workflow Triggers

The `Test` workflow runs on:
- Push to the `master` (or `main`) branch
- Pull requests targeting the `master` (or `main`) branch

Both branch names are listed so the workflow works whether the default branch is `master` (as in this repository) or `main` (the default for new repositories created from this boilerplate).

### What the workflow does

The `test` job runs on `ubuntu-latest` and performs the following steps:
1. Checks out the code
2. Frees up disk space for large Nix builds ([nothing-but-nix](https://github.com/wimpysworld/nothing-but-nix))
3. Installs Nix using the [Determinate Nix installer](https://github.com/DeterminateSystems/nix-installer-action) with lazy trees enabled
4. Configures the [`digitallyinduced` Cachix cache](https://app.cachix.org/cache/digitallyinduced) for faster builds (pull only — `skipPush: true`)
5. Enables the [Magic Nix Cache](https://github.com/DeterminateSystems/magic-nix-cache-action)
6. Runs `nix flake check --impure -L`, which builds the project and runs the test suite

## Running the checks locally

You can run the same checks that CI runs:

```bash
nix flake check --impure
```

## Deployment

This boilerplate does not include an automated deployment job. To deploy your project, follow the [IHP Deployment Guide](https://ihp.digitallyinduced.com/Guide/deployment.html#deploying-with-deploytonixos) to set up a NixOS server.

## Support

For issues related to IHP or this project's setup, please refer to the [IHP documentation](https://ihp.digitallyinduced.com/Guide/) or seek help on the [IHP Forum](https://ihp.digitallyinduced.com/community/).

For project-specific issues, please open an issue in this repository.
