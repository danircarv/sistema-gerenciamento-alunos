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

CPF único: como a cifra usa nonce aleatório, o mesmo CPF nunca gera o mesmo texto cifrado. Por isso cada aluno também guarda em `cpf_hash` um HMAC-SHA256 do CPF sem pontuação, com uma subchave derivada da mesma chave, e o banco tem `UNIQUE` nessa coluna. Na subida, o servidor indexa CPFs gravados antes da coluna existir e avisa no log os alunos com CPF repetido.

## Usuários de teste (ambiente de desenvolvimento)

Criados por `Application/Fixtures.sql`. São só para desenvolvimento local; não use em produção.

| Papel | E-mail | Senha | Pode |
|---|---|---|---|
| Administrador | `admin@escola.com` | `admin123` | Tudo |
| Professor | `professor@escola.com` | `professor123` | Consultar tudo e lançar/editar notas |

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

## LGPD

- **Aviso de privacidade** em `/Privacidade`, aberto sem login e com link no rodapé de todas as páginas: o que é guardado, para quê, quem vê, a base legal (art. 7º, II e V), o prazo de guarda e os direitos do titular.
- **Cópia dos dados** (art. 18, II e V): na página do aluno, o administrador baixa um JSON com o cadastro, o CPF, as matrículas, as notas, a finalidade e a base legal.
- **Anonimização** (art. 16 e 18): nome, e-mail, RA e CPF são substituídos numa transação; matrículas e notas continuam no histórico. A constraint `students_anonymized_without_cpf` impede que um aluno anonimizado volte a ter CPF.
- **Auditoria** em `/Auditoria`, só para o administrador: quem viu o CPF completo, cadastrou, editou, exportou, anonimizou ou excluiu um aluno, e quando. A tabela `audit_events` guarda só ids e não tem chave estrangeira, para o registro sobreviver à exclusão.
- O que depende da escola, e não do sistema: nomear o encarregado (art. 41), manter o registro das operações de tratamento (art. 37), ter um plano de resposta a incidentes (art. 48) e um contrato com quem hospeda o sistema.
