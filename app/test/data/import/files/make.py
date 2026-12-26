"""Makes the lists that the tests load. All numbers in them are invented.

    python3 make.py    # needs openpyxl, xlsxwriter and LibreOffice

Each file is written by another program, because every one of them writes the
same table in its own way.
"""

import datetime
import subprocess
import tempfile
from pathlib import Path

import openpyxl
import xlsxwriter

here = Path(__file__).parent
day = datetime.date


def extract():
    """Looks like an official extract: a title, numbers of the columns under
    their names, more columns than the app needs, a signature at the end."""
    book = openpyxl.Workbook()
    cover = book.active
    cover.title = "Служебный"
    cover["A1"] = "не для печати"
    cover.sheet_state = "hidden"
    sheet = book.create_sheet("Выписка")
    sheet["A1"] = "Сведения о животных хозяйства"
    sheet["A2"] = "по состоянию на 20.12.2026"
    rows = [
        [
            "№ п/п", "Индивидуальный номер животного (ИНЖ)", "Вид животного",
            "Порода", "Масть", "Пол", "Дата\nрождения", "ИНЖ матери",
            "ИНЖ отца", "Дата регистрации",
        ],
        [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
        # The mother stands lower than her calf.
        [1, "KZL110000003", "Крупный рогатый скот", "Казахская белоголовая", "красная", "самец", day(2026, 3, 10), "KZL110000001", "KZL110000002", day(2026, 3, 25)],
        [2, "KZL110000001", "Крупный рогатый скот", "Казахская белоголовая", "красная", "самка", day(2020, 4, 1), None, None, day(2020, 4, 20)],
        [3, "KZL110000002", "Крупный рогатый скот", "Казахская белоголовая", "красная", "самец", day(2019, 2, 15), "KZL110000099", None, day(2019, 3, 1)],
        [],
        [4, "KZL210000004", "Мелкий рогатый скот", "Едилбайская", "бурая", "самка", day(2024, 4, 5), "-", "-", day(2024, 4, 30)],
    ]
    for row in rows:
        # openpyxl does not write empty rows.
        sheet.append(row or [None])
    sheet.append([None])
    sheet.append(["Ветеринарный врач ____________"])
    book.save(here / "extract.xlsx")


def two_sheets():
    """Kazakh, cattle and sheep apart, saved by LibreOffice."""
    book = openpyxl.Workbook()
    cattle = book.active
    cattle.title = "Сиырлар"
    for row in [
        ["Сырға нөмірі", "Жынысы", "Туған күні", "Енесі"],
        ["0412", "Ұрғашы", "15.04.2021", None],
        ["0413", "еркек", "2026-03-02", "0412"],
    ]:
        cattle.append(row)
    sheep = book.create_sheet("Қойлар")
    for row in [["Сырға", "Жынысы"], ["77", "қошқар"], ["78", "саулық"]]:
        sheep.append(row)
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "two_sheets.ods"
        book.save(source.with_suffix(".tmp.xlsx"))
        for target, path in [
            ("ods", source.with_suffix(".tmp.xlsx")),
            ("xlsx", source.with_suffix(".tmp.ods")),
        ]:
            subprocess.run(
                ["soffice", "--headless", "--convert-to", target, "--outdir", folder, path],
                check=True,
            )
        (here / "two_sheets.xlsx").write_bytes(
            source.with_suffix(".tmp.xlsx").read_bytes()
        )


def weights_first():
    """The herd is not on the first sheet, and the sheep have no species."""
    book = openpyxl.Workbook()
    weights = book.active
    weights.title = "Взвешивания"
    for row in [["Бирка", "Вес, кг"], ["0412", 480], ["0413", 390]]:
        weights.append(row)
    cattle = book.create_sheet("Коровы")
    for row in [["Бирка", "Пол", "Вид"], ["0412", "корова", "КРС"]]:
        cattle.append(row)
    sheep = book.create_sheet("Овцы")
    for row in [["Бирка", "Пол"], ["77", "баран"], ["78", "матка"]]:
        sheep.append(row)
    book.save(here / "weights_first.xlsx")


def numbers():
    """Typed in Excel: tags are numbers, some with a format that shows zeros,
    and the calendar begins in 1904 like in the old Excel for Mac."""
    book = xlsxwriter.Workbook(here / "numbers.xlsx", {"date_1904": True})
    sheet = book.add_worksheet("Лист1")
    zeros = book.add_format({"num_format": "0000"})
    date = book.add_format({"num_format": "[$-419]d mmm yyyy;@"})
    sheet.write_row(0, 0, ["Бирка", "Пол", "Вид", "Дата рождения", "Штрих-код"])
    sheet.write_number(1, 0, 412, zeros)
    sheet.write_row(1, 1, ["ж", "КРС"])
    sheet.write_datetime(1, 3, day(2021, 4, 15), date)
    sheet.write_number(1, 4, 39807110000005)
    sheet.write_number(2, 0, 1200)
    sheet.write_rich_string(2, 1, book.add_format({"bold": True}), "самец", " (бык)")
    sheet.write_formula(2, 2, '="К"&"РС"', None, "КРС")
    sheet.write_formula(2, 3, "=1/0", None, "#DIV/0!")
    book.close()


def windows():
    """CSV as Excel saves it on a Russian and on a Kazakh Windows. That encoding
    has no Kazakh letters, Excel writes question marks instead."""
    russian = "\r\n".join([
        "№;Бирка;Вид;Пол;Дата рождения;Отец;Примечание",
        '1;0412;КРС;самка;15.04.2021;"Батыр ""Второй""";"спокойная; дойная"',
        "2;0413;КРС;самец;02.03.2026;;",
        "",
    ])
    (here / "windows.csv").write_bytes(russian.encode("cp1251"))
    kazakh = "\r\n".join([
        "Жеке нөмірі;Түрі;Жынысы;Туған күні;Енесі",
        "KZL110000001;ІҚМ;Ұрғашы;01.04.2020;",
        "KZL210000004;Қой;Еркек;05.04.2024;",
        "",
    ])
    (here / "windows_kazakh.csv").write_bytes(kazakh.encode("cp1251", "replace"))


extract()
two_sheets()
weights_first()
numbers()
windows()
