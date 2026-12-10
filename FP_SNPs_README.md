# Преобразование FP_SNPs.txt в формат REF/ALT

`convert_fp_snps.py` преобразует подготовленный файл

```text
#CHROM	POS	ID	allele1	allele2
```

в файл

```text
#CHROM	POS	ID	REF	ALT
```

Для каждой строки скрипт берёт базу из референсного генома GRCh38.d1.vd1 в указанной позиции. Если она совпадает с `allele1`, то `REF=allele1`, `ALT=allele2`; если с `allele2`, аллели меняются местами. Если прямого совпадения нет, скрипт заменяет обе аллели на комплементарные (`A↔T`, `C↔G`) и повторяет сравнение: часть записей GRAF относится к обратной цепи. Поэтому в выходном файле все аллели представлены на прямой цепи генома. Если совпадения нет и после этого, преобразование останавливается с ошибкой.

## Файлы

- `FP_SNPs.txt` — исходный файл из архива GRAF 2.4;
- `FP_SNPs_prepared.txt` — пятиколоночный файл после предобработки;
- `FP_SNPs_ref_alt.txt` — результат преобразования;
- `FP_SNPs_conversion.log` — журнал запуска с временными метками;
- `convert_fp_snps.py` — сам скрипт.

## Получение и подготовка FP_SNPs.txt

В исходном файле шесть столбцов: `rs#`, `chromosome`, `GB37_position`, `GB38_position`, `allele1`, `allele2`. При предобработке оставляются координаты сборки GRCh38, добавляется префикс `rs` к числовому идентификатору и заменяется принятое в GRAF обозначение X-хромосомы `23` на `X`.

### Bash

Скачать архив GRAF 2.4 с официальной страницы NCBI:

```bash
curl -fL 'https://www.ncbi.nlm.nih.gov/projects/gap/cgi-bin/GetZip.cgi?zip_name=GRAF_files.zip' -o GRAF_files.zip
```

Несмотря на имя `GRAF_files.zip`, загружается архив tar gzip. Извлечь из него только нужный файл:

```bash
tar -xOzf GRAF_files.zip data/FP_SNPs.txt > FP_SNPs.txt
```

Создать пятиколоночный файл:

```bash
awk 'BEGIN { OFS="\t" } { sub(/\r$/, "") } NR == 1 { print "#CHROM", "POS", "ID", "allele1", "allele2"; next } { chrom=$2; if (chrom == 23) chrom="X"; print chrom, $4, "rs" $1, $5, $6 }' FP_SNPs.txt > FP_SNPs_prepared.txt
```

Здесь `OFS="\t"` задаёт табуляцию между выходными полями, `sub(/\r$/, "")` убирает возможный символ CR в конце строк, `NR == 1` заменяет заголовок, `$2` и `$4` выбирают хромосому и позицию GRCh38, а `$5` и `$6` — две аллели.

Проверить число строк и столбцов:

```bash
wc -l FP_SNPs_prepared.txt
awk -F '\t' 'NF != 5 { print NR ": ожидалось 5 столбцов"; bad=1 } END { exit bad }' FP_SNPs_prepared.txt
```

### PowerShell

Скачать архив GRAF 2.4:

```powershell
Invoke-WebRequest -Uri 'https://www.ncbi.nlm.nih.gov/projects/gap/cgi-bin/GetZip.cgi?zip_name=GRAF_files.zip' -OutFile 'GRAF_files.zip'
```

Извлечь исходный файл. Здесь не используется конструкция `tar ... > FP_SNPs.txt`, потому что Windows PowerShell 5.1 может записать перенаправленный текст в UTF-16:

```powershell
tar -xzf GRAF_files.zip data/FP_SNPs.txt
Move-Item -Path 'data/FP_SNPs.txt' -Destination 'FP_SNPs.txt' -Force
Remove-Item -LiteralPath 'data'
```

Создать пятиколоночный файл без дополнительных программ:

```powershell
$reader = [System.IO.File]::OpenText((Join-Path $PWD 'FP_SNPs.txt'))
$writer = [System.IO.StreamWriter]::new((Join-Path $PWD 'FP_SNPs_prepared.txt'), $false, [System.Text.Encoding]::ASCII)
try {
    $null = $reader.ReadLine()
    $writer.WriteLine("#CHROM`tPOS`tID`tallele1`tallele2")
    while (($line = $reader.ReadLine()) -ne $null) {
        if ($line.Length -eq 0) { continue }
        $fields = $line -split "`t"
        if ($fields.Count -ne 6) { throw "Ожидалось 6 столбцов: $line" }
        $chrom = $fields[1]
        if ($chrom -eq '23') { $chrom = 'X' }
        $writer.WriteLine(($chrom, $fields[3], "rs$($fields[0])", $fields[4], $fields[5]) -join "`t")
    }
} finally {
    $reader.Close()
    $writer.Close()
}
```

Проверить число строк и столбцов:

```powershell
(Get-Content -LiteralPath 'FP_SNPs_prepared.txt').Count
$lineNumber = 0
Get-Content -LiteralPath 'FP_SNPs_prepared.txt' | ForEach-Object {
    $lineNumber++
    if (($_.Split("`t")).Count -ne 5) {
        throw "Строка ${lineNumber}: ожидалось 5 столбцов"
    }
}
```

В файле должно быть 11 001 строка: заголовок и 11 000 SNP.

## Локальный запуск

Нужен Python 3.8 или новее. Используются только модули стандартной библиотеки.

### Bash

```bash
python3 convert_fp_snps.py \
  --input FP_SNPs_prepared.txt \
  --output FP_SNPs_ref_alt.txt \
  --ref-dir /mnt/data/ref/GRCh38.d1.vd1_mainChr/sepChrs \
  --log FP_SNPs_conversion.log
```

Справка по скрипту и всем аргументам:

```bash
python3 convert_fp_snps.py --help
```

### PowerShell

Замените значение `$RefDir` на фактический путь к каталогу с файлами `chr*.fa` на вашем компьютере:

```powershell
$RefDir = 'C:\path\to\GRCh38.d1.vd1_mainChr\sepChrs'
py -3 .\convert_fp_snps.py `
  --input FP_SNPs_prepared.txt `
  --output FP_SNPs_ref_alt.txt `
  --ref-dir $RefDir `
  --log FP_SNPs_conversion.log
```

Если Python 3 доступен через команду `python`, можно использовать её вместо `py -3`. Справка:

```powershell
py -3 .\convert_fp_snps.py --help
```

В PowerShell многострочная команда продолжается обратным апострофом `` ` ``, а не символом `\`. После обратного апострофа не должно быть пробелов.

Аргументы скрипта:

- `-i`, `--input` — обязательный путь к подготовленному TSV;
- `-o`, `--output` — обязательный путь к результирующему TSV;
- `-r`, `--ref-dir` — каталог с файлами `chr1.fa`, …, `chr22.fa`, `chrX.fa`, `chrY.fa`, `chrM.fa`; значение по умолчанию — `/ref/GRCh38.d1.vd1_mainChr/sepChrs`;
- `-l`, `--log` — путь к журналу, по умолчанию `FP_SNPs_conversion.log` в текущем каталоге.

Файлы `.fa.fai` могут находиться рядом с FASTA, но скрипт их не требует: он последовательно читает FASTA и держит в памяти только текущую хромосому. Для исходного упорядоченного `FP_SNPs_prepared.txt` каждая хромосома загружается один раз.

Скрипт понимает LF, CRLF и CR во входном файле, проверяет точный заголовок, число столбцов, названия хромосом, координаты и аллели. Сообщения о начале работы, загрузке хромосом, каждой обработанной тысяче SNP, ошибках и завершении выводятся в терминал и записываются в лог с временными метками. Код возврата при ошибке отличен от нуля.

## Запуск в Docker

### Сборка образа

Bash:

```bash
docker build --tag fmba-bioinfo:latest .
```

PowerShell:

```powershell
docker build --tag fmba-bioinfo:latest .
```

### Запуск контейнера

При запуске монтируются каталог репозитория в `/data` и каталог референса в путь по умолчанию `/ref/GRCh38.d1.vd1_mainChr/sepChrs`, поэтому `--ref-dir` можно не указывать.

Bash:

```bash
docker run --rm \
  --volume "${PWD}:/data" \
  --volume "/mnt/data/ref/GRCh38.d1.vd1_mainChr/sepChrs:/ref/GRCh38.d1.vd1_mainChr/sepChrs:ro" \
  fmba-bioinfo:latest \
  convert_fp_snps.py \
    --input FP_SNPs_prepared.txt \
    --output FP_SNPs_ref_alt.txt \
    --log FP_SNPs_conversion.log
```

PowerShell в Windows. Замените `$RefDir` на фактический путь к референсу:

```powershell
$RefDir = 'C:\path\to\GRCh38.d1.vd1_mainChr\sepChrs'
docker run --rm `
  --volume "${PWD}:/data" `
  --mount "type=bind,source=$RefDir,target=/ref/GRCh38.d1.vd1_mainChr/sepChrs,readonly" `
  fmba-bioinfo:latest `
  convert_fp_snps.py `
    --input FP_SNPs_prepared.txt `
    --output FP_SNPs_ref_alt.txt `
    --log FP_SNPs_conversion.log
```

Python 3 и сам скрипт устанавливаются в образ через `Dockerfile`; референсный геном в образ и репозиторий не включается.

## Проверка результата

### Bash

```bash
wc -l FP_SNPs_ref_alt.txt
awk -F '\t' 'NR == 1 { if ($0 != "#CHROM\tPOS\tID\tREF\tALT") exit 1; next } NF != 5 || $4 !~ /^[ACGT]$/ || $5 !~ /^[ACGT]$/ { exit 1 }' FP_SNPs_ref_alt.txt
```

### PowerShell

```powershell
(Get-Content -LiteralPath 'FP_SNPs_ref_alt.txt').Count
$lineNumber = 0
Get-Content -LiteralPath 'FP_SNPs_ref_alt.txt' | ForEach-Object {
    $lineNumber++
    $fields = $_.Split("`t")
    if ($lineNumber -eq 1) {
        if ($_ -ne "#CHROM`tPOS`tID`tREF`tALT") {
            throw 'Неверный заголовок'
        }
    } elseif ($fields.Count -ne 5 -or $fields[3] -notmatch '^[ACGT]$' -or $fields[4] -notmatch '^[ACGT]$') {
        throw "Ошибка в строке $lineNumber"
    }
}
```

Ожидается 11 001 строка. В приложенном результате сохранён порядок SNP из `FP_SNPs_prepared.txt`, координаты соответствуют GRCh38, а значения `REF` проверены по основным хромосомам официального референса GDC GRCh38.d1.vd1. Для 10 506 SNP хватило прямого сравнения аллелей, для остальных 494 потребовалось комплементарное преобразование.
