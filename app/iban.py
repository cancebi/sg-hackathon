import re

IBAN_FORMATS = {
    "FR": r"FR[0-9]{12}[A-Z0-9]{11}[0-9]{2}",
    "DE": r"DE[0-9]{20}",
    "GB": r"GB[0-9]{2}[A-Z]{4}[0-9]{14}",
}


def validate_iban(iban: str) -> bool:
    iban = iban.replace(" ", "")

    if not iban.isascii():
        return False

    iban = iban.upper()

    pattern = IBAN_FORMATS.get(iban[:2])

    if not pattern or not re.fullmatch(pattern, iban):
        return False

    if not 2 <= int(iban[2:4]) <= 98:
        return False

    rearranged = iban[4:] + iban[:4]
    numeric = ""

    for char in rearranged:
        if char.isdigit():
            numeric += char
        else:
            numeric += str(ord(char) - 55)

    return int(numeric) % 97 == 1