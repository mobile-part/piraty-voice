#!/usr/bin/env python3
"""Встановлення озвучки «Піратська команда» без Home Assistant.

  pip install python-miio
  python install.py

Комп'ютер і пилосос мають бути в одній домашній мережі.
"""
import getpass
import hashlib
import json
import re
import sys
import time
import urllib.request
import warnings

warnings.filterwarnings("ignore")

URL = "https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty.tar.gz"
VOICE_ID = "UK"


def main():
    try:
        from miio import Device, DeviceException
    except ImportError:
        sys.exit("Немає python-miio. Виконай: pip install python-miio")

    print("Перевіряю файл озвучки...")
    try:
        with urllib.request.urlopen(URL, timeout=120) as r:
            pack = r.read()
    except OSError as e:
        sys.exit(f"Файл не завантажується: {e}\n{URL}")
    if pack[:2] != b"\x1f\x8b":
        sys.exit("За посиланням не архів tar.gz.")
    md5 = hashlib.md5(pack).hexdigest()
    print(f"  {len(pack)} байтів, md5 {md5}")

    ip = input("IP пилососа: ").strip()
    token = getpass.getpass("Токен (32 символи, на екрані не видно): ").strip()
    if not re.fullmatch(r"[0-9a-fA-F]{32}", token):
        sys.exit("Токен має складатися з 32 символів 0-9 та a-f.")

    robot = Device(ip, token)

    def status():
        answer = robot.send("get_properties", [
            {"did": "voice_id", "siid": 7, "piid": 2},
            {"did": "status", "siid": 7, "piid": 3},
        ])
        return {p["did"]: p.get("value", f"помилка {p.get('code')}") for p in answer}

    try:
        info = robot.info()
        print(f"Знайдено: {info.model}, прошивка {info.firmware_version}")
        if not str(info.model).startswith("dreame.vacuum."):
            sys.exit("Це не модель dreame.vacuum, пакет не підійде.")
        print(f"Зараз: {status()}")
        value = json.dumps({"id": VOICE_ID, "url": URL, "md5": md5, "size": len(pack)},
                           separators=(",", ":"))
        answer = robot.send("set_properties", [{"did": "voice", "siid": 7, "piid": 4, "value": value}])
        print(f"Відповідь пилососа: {answer}")
        if not answer or answer[0].get("code") not in (0, 1):
            sys.exit("Пилосос відхилив команду.")
        print("Команду прийнято. Стежу за завантаженням (Ctrl+C, щоб вийти):")
        last = None
        for _ in range(36):
            now = status()
            if now != last:
                print(f"  {now}")
                last = now
            time.sleep(5)
    except DeviceException as e:
        sys.exit(f"Пилосос не відповідає: {e}\nПеревір IP, токен і чи ви в одній мережі.")
    except KeyboardInterrupt:
        pass
    print("Запусти прибирання й послухай, хто тепер у хаті головний.")


if __name__ == "__main__":
    main()
