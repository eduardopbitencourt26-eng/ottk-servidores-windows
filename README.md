# Executáveis Windows de servidores TFS (downgrades)

Este repositório só compila e publica executáveis para Windows x64 de servidores de código aberto da família
The Forgotten Server que não publicam executáveis próprios. Ele não contém o código dos servidores: cada compilação
baixa o **commit exato** listado em [`alvos.txt`](alvos.txt) e compila com a receita deste repositório.

*English: Windows x64 builds of open-source TFS downgrade servers, compiled by GitHub Actions from the exact upstream
commit listed in `alvos.txt`. Each release links that commit and attaches its source code (GPL-2.0).*

## O que cada release tem

- `<alvo>-<commit>-windows-x64.zip`: o `tfs.exe`, a licença e um LEIA-ME com o link do código-fonte.
- `tfs.exe`: o mesmo executável, avulso.
- `codigo-fonte-<alvo>-<commit>.zip`: o código-fonte completo do commit compilado.
- `SHA256SUMS.txt`: o SHA-256 de cada arquivo.
- Um atestado de procedência do GitHub, que liga cada arquivo à execução do workflow que o gerou. Para conferir:
  `gh attestation verify <arquivo> --repo <este repositório>`.

O executável é estático: não precisa do Visual C++ Redistributable instalado.

## Como é compilado

- [`.github/workflows/compilar.yml`](.github/workflows/compilar.yml): só roda quando o dono do repositório pede; não roda
  em push nem em pull request. Uma release publicada nunca é substituída.
- [`build.ps1`](build.ps1): CMake + Visual Studio 2022, dependências pelo vcpkg com versões fixas em
  [`vcpkg.json`](vcpkg.json) (vcpkg 2026.10.16, com Boost 1.86 e fmt 8.1.1 fixados).
- As ações do GitHub usadas são só as oficiais (`actions/checkout`, `actions/attest-build-provenance`), fixadas pelo
  hash do commit.

## Origem e licença

| Alvo | Projeto | Licença |
|---|---|---|
| nekiro-7.72, nekiro-8.0, nekiro-8.60 | [nekiro/TFS-1.5-Downgrades](https://github.com/nekiro/TFS-1.5-Downgrades) | GPL-2.0 |

Os servidores são distribuídos sob a [GNU GPL versão 2](LICENSE), sem nenhuma garantia. Os scripts deste repositório
também estão sob a GPL-2.0. Este repositório não tem relação oficial com os autores dos servidores.
