# Docker-образ с SAMtools, HTSlib, BCFtools, libdeflate и VCFtools

Репозиторий содержит `Dockerfile` для сборки образа на базе официального `ubuntu:22.04`. Все специализированные программы и библиотеки собираются из официальных релизных архивов и устанавливаются в отдельные подкаталоги `/soft`.

## Версии

| Программа или библиотека | Версия | Дата релиза | Каталог в образе |
|---|---:|---:|---|
| libdeflate | 1.27 | 01.12.2026 | `/soft/libdeflate-1.27` |
| HTSlib | 1.25 | 27.10.2026 | `/soft/htslib-1.25` |
| SAMtools | 1.25 | 27.10.2026 | `/soft/samtools-1.25` |
| BCFtools | 1.25 | 27.10.2026 | `/soft/bcftools-1.25` |
| VCFtools | 0.1.17 | 15.05.2025 | `/soft/vcftools-0.1.17` |

Для каждого исходного архива в `Dockerfile` зафиксирована контрольная сумма SHA-256. HTSlib собирается с внешней libdeflate; SAMtools и BCFtools используют установленную HTSlib 1.25.

Официальные источники:

- [libdeflate](https://github.com/ebiggers/libdeflate/releases/tag/v1.27)
- [HTSlib](https://github.com/samtools/htslib/releases/tag/1.25)
- [SAMtools](https://github.com/samtools/samtools/releases/tag/1.25)
- [BCFtools](https://github.com/samtools/bcftools/releases/tag/1.25)
- [VCFtools](https://github.com/vcftools/vcftools/releases/tag/v0.1.17)

## Требования

Установленный Docker с поддержкой `docker build` и доступом к Docker Hub и GitHub.

## Сборка Docker-образа

Выполните команду из корня репозитория.

Bash:

```bash
docker build --tag fmba-bioinfo:latest .
```

PowerShell:

```powershell
docker build --tag fmba-bioinfo:latest .
```

## Запуск Docker-образа в интерактивном режиме

Запуск с монтированием текущего каталога в `/data` контейнера.

Bash:

```bash
docker run --rm --interactive --tty \
  --volume "${PWD}:/data" \
  fmba-bioinfo:latest bash
```

PowerShell:

```powershell
docker run --rm --interactive --tty `
  --volume "${PWD}:/data" `
  fmba-bioinfo:latest bash
```

После запуска откроется интерактивный Bash; рабочим каталогом будет `/data`. В PowerShell символ продолжения команды на следующей строке — обратный апостроф `` ` ``, а не `\`.

Если монтирование каталога не требуется, в Bash выполните:

```bash
docker run --rm --interactive --tty fmba-bioinfo:latest bash
```

В PowerShell:

```powershell
docker run --rm --interactive --tty fmba-bioinfo:latest bash
```

## Проверка установленных программ

Внутри контейнера:

```bash
samtools --version
bcftools --version
vcftools --help
htsfile --version
bgzip --version
tabix --version
libdeflate-gzip -V
```

Также можно проверить образ без входа в интерактивный режим.

Bash:

```bash
docker run --rm fmba-bioinfo:latest bash -c \
  'samtools --version && bcftools --version && vcftools --help >/dev/null'
```

PowerShell:

```powershell
docker run --rm fmba-bioinfo:latest bash -c `
  'samtools --version && bcftools --version && vcftools --help >/dev/null'
```

## Переменные окружения

Исполняемые файлы доступны через `PATH`. Дополнительно заданы полные пути:

- `SAMTOOLS`, `BCFTOOLS`, `VCFTOOLS`;
- `BGZIP`, `HTSFILE`, `TABIX`;
- `LIBDEFLATEGZIP`, `LIBDEFLATEGUNZIP`.

Переменная `SOFT` имеет значение `/soft`. Пути к специализированным библиотекам добавлены в `LD_LIBRARY_PATH`, а модули VCFtools — в `PERL5LIB`.
