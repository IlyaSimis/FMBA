#!/usr/bin/env python3
import argparse
import logging
from pathlib import Path
import sys

HEADER = ["#CHROM", "POS", "ID", "allele1", "allele2"]
CHROMS = {str(i) for i in range(1, 23)} | {"X", "Y", "M"}


def read_rows(path):
    rows = []
    with open(path, "r", encoding="utf-8-sig", newline=None) as handle:
        header = handle.readline().rstrip("\r\n")
        if header != "\t".join(HEADER):
            raise ValueError(
                f"Неверный заголовок в {path}. Ожидалось: {chr(9).join(HEADER)}"
            )
        for line_number, line in enumerate(handle, 2):
            line = line.rstrip("\r\n")
            if not line:
                continue
            fields = line.split("\t")
            if len(fields) != 5:
                raise ValueError(
                    f"{path}, строка {line_number}: найдено {len(fields)} столбцов вместо 5"
                )
            chrom, pos, snp_id, allele1, allele2 = fields
            chrom = chrom.upper()
            if chrom not in CHROMS:
                raise ValueError(
                    f"{path}, строка {line_number}: неизвестная хромосома '{chrom}'"
                )
            try:
                pos = int(pos)
                if pos < 1:
                    raise ValueError
            except ValueError:
                raise ValueError(
                    f"{path}, строка {line_number}: POS должна быть положительным целым числом"
                )
            if not snp_id:
                raise ValueError(f"{path}, строка {line_number}: пустой ID")
            allele1 = allele1.upper()
            allele2 = allele2.upper()
            if allele1 not in "ACGT" or allele2 not in "ACGT" or len(allele1) != 1 or len(allele2) != 1:
                raise ValueError(
                    f"{path}, строка {line_number}: аллели должны быть одиночными буквами A, C, G или T"
                )
            if allele1 == allele2:
                raise ValueError(
                    f"{path}, строка {line_number}: allele1 и allele2 совпадают"
                )
            rows.append((line_number, chrom, pos, snp_id, allele1, allele2))
    if not rows:
        raise ValueError(f"В файле {path} нет строк с данными")
    return rows


def load_chromosome(ref_dir, chrom):
    fasta = ref_dir / f"chr{chrom}.fa"
    if not fasta.is_file():
        raise ValueError(f"Не найден файл референса: {fasta}")
    sequence = bytearray()
    with open(fasta, "r", encoding="ascii", newline=None) as handle:
        first = handle.readline().rstrip("\r\n")
        expected = f"chr{chrom}"
        if not first.startswith(">") or not first[1:].split() or first[1:].split()[0] != expected:
            raise ValueError(
                f"Неверный заголовок FASTA в {fasta}: ожидалось '>{expected}'"
            )
        for line in handle:
            if line.startswith(">"):
                raise ValueError(f"В файле {fasta} больше одной последовательности")
            sequence.extend(line.strip().encode("ascii"))
    if not sequence:
        raise ValueError(f"Пустая последовательность в {fasta}")
    return sequence


def convert(args):
    input_path = Path(args.input)
    output_path = Path(args.output)
    ref_dir = Path(args.ref_dir)
    if not input_path.is_file():
        raise ValueError(f"Входной файл не найден: {input_path}")
    if input_path.resolve() == output_path.resolve():
        raise ValueError("Входной и выходной файлы должны быть разными")
    if not ref_dir.is_dir():
        raise ValueError(f"Каталог с референсом не найден: {ref_dir}")

    logging.info("Читаю %s", input_path)
    rows = read_rows(input_path)
    logging.info("Прочитано SNP: %s", len(rows))
    converted = []
    complemented = 0
    current_chrom = None
    sequence = None
    for number, (line_number, chrom, pos, snp_id, allele1, allele2) in enumerate(rows, 1):
        if chrom != current_chrom:
            logging.info("Загружаю референс chr%s", chrom)
            sequence = load_chromosome(ref_dir, chrom)
            current_chrom = chrom
        if pos > len(sequence):
            raise ValueError(
                f"Строка {line_number}: позиция {pos} выходит за границы chr{chrom} ({len(sequence)})"
            )
        ref_base = chr(sequence[pos - 1]).upper()
        if ref_base == allele1:
            ref, alt = allele1, allele2
        elif ref_base == allele2:
            ref, alt = allele2, allele1
        else:
            allele1 = allele1.translate(str.maketrans("ACGT", "TGCA"))
            allele2 = allele2.translate(str.maketrans("ACGT", "TGCA"))
            if ref_base == allele1:
                ref, alt = allele1, allele2
            elif ref_base == allele2:
                ref, alt = allele2, allele1
            else:
                raise ValueError(
                    f"Строка {line_number}, {snp_id} (chr{chrom}:{pos}): "
                    f"референсная база {ref_base}, аллели {allele1}/{allele2} "
                    "не совпадают даже после смены цепи"
                )
            complemented += 1
        converted.append((chrom, str(pos), snp_id, ref, alt))
        if number % 1000 == 0:
            logging.info("Обработано %s из %s", number, len(rows))

    logging.info("Преобразовано аллелей с обратной цепи: %s", complemented)
    with open(output_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("#CHROM\tPOS\tID\tREF\tALT\n")
        for row in converted:
            handle.write("\t".join(row) + "\n")
    logging.info("Записано %s строк в %s", len(converted), output_path)


def make_parser():
    parser = argparse.ArgumentParser(
        description="Определяет REF и ALT для SNP из FP_SNPs.txt по референсному геному GRCh38."
    )
    parser.add_argument("-i", "--input", required=True, help="подготовленный входной TSV-файл")
    parser.add_argument("-o", "--output", required=True, help="выходной TSV-файл с колонками REF и ALT")
    parser.add_argument(
        "-r", "--ref-dir", default="/ref/GRCh38.d1.vd1_mainChr/sepChrs",
        help="каталог с chr[1-22,M,X,Y].fa (по умолчанию: %(default)s)"
    )
    parser.add_argument(
        "-l", "--log", default="FP_SNPs_conversion.log",
        help="файл журнала (по умолчанию: %(default)s)"
    )
    return parser


def main():
    parser = make_parser()
    args = parser.parse_args()
    log_path = Path(args.log)
    try:
        logging.basicConfig(
            level=logging.INFO,
            format="%(asctime)s %(levelname)s %(message)s",
            datefmt="%Y-%m-%d %H:%M:%S",
            handlers=[logging.FileHandler(log_path, mode="w", encoding="utf-8"), logging.StreamHandler()],
            force=True,
        )
    except OSError as error:
        print(f"Не удалось открыть лог-файл {log_path}: {error}", file=sys.stderr)
        return 1
    logging.info("Запуск преобразования")
    try:
        convert(args)
    except (ValueError, OSError, UnicodeError) as error:
        logging.error("%s", error)
        return 1
    except Exception as error:
        logging.exception("Непредвиденная ошибка: %s", error)
        return 1
    logging.info("Работа успешно завершена")
    return 0


if __name__ == "__main__":
    sys.exit(main())
