<p align="center"><img src="piraty_avatar.png" width="220" alt="The Pirate Crew"></p>

<p align="center"><a href="README.md">Українська</a> · <b>English</b></p>

# The Pirate Crew: a Ukrainian voice pack for robot vacuums (18+)

Five pirates living in your vacuum. 198 phrases **in Ukrainian**, five different voices, arguments among the crew and strong language where nothing else will do.

> ⚠️ **18+.** Contains swearing. Not for homes with children.

## The crew

- **The Captain** shouts, celebrates and wants food: "The Great Kitchen lies ahead, and something there is sticky!"
- **The Navigator** works with idiots: "Forty square metres. Forty, damn it! How could anyone get lost?"
- **The Cook** is at war with the dust bag: "Take the mops off and wash them! They stink so badly that seagulls drop dead!"
- **The Doctor** panics about everything: "He ate the cat! Oh, no, the cat is right here. Bald and very angry."
- **The Swordsman** fights furniture: "The wall struck first. Everyone saw it."

**[Listen to a sample](piraty_demo.ogg)** · [All phrases (Ukrainian)](frazy.txt) · [Download the pack](piraty.tar.gz)

Prefer no swearing? Meet [Franya](https://github.com/mobile-part/franya-voice), a sarcastic lady with a velvet voice.

## Supported models

Made for the **Xiaomi Robot Vacuum S10+** (`dreame.vacuum.r2211o`).

The format is the same as in other `dreame.vacuum.*` voice packs, so it may work on those models too, but this has not been tested. It does not fit `roborock.*`, `xiaomi.vacuum.*` or `ijai.*` models.

## Pack details

| Field | Value |
|---|---|
| URL | `https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty.tar.gz` |
| Language code | `UK` |
| MD5 | `3552f7537c8cc30c09b827a5a8548cd8` |
| Size | `14188975` |

## Installation

Put the vacuum on its dock and make sure it is connected to Wi-Fi. You only need **one** of these methods.

### Method 1. Home Assistant, Dreame Vacuum integration

1. Install [Dreame Vacuum](https://github.com/Tasshack/dreame-vacuum) through HACS and add your vacuum.
2. Open **Developer tools → Actions** and switch to **YAML mode**.
3. Paste this, replacing `vacuum.your_robot` with your own entity:

```yaml
action: dreame_vacuum.vacuum_install_voice_pack
target:
  entity_id: vacuum.your_robot
data:
  lang_id: UK
  url: https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty.tar.gz
  md5: 3552f7537c8cc30c09b827a5a8548cd8
  size: 14188975
```

4. Click **Perform action**.

### Method 2. Home Assistant, Xiaomi Miot integration

Same place, different code:

```yaml
action: xiaomi_miot.set_miot_property
data:
  entity_id: vacuum.your_robot
  siid: 7
  piid: 4
  value: '{"id":"UK","url":"https://raw.githubusercontent.com/mobile-part/piraty-voice/main/piraty.tar.gz","md5":"3552f7537c8cc30c09b827a5a8548cd8","size":14188975}'
```

### Method 3. A computer, no Home Assistant

You need [Python](https://www.python.org/downloads/), the vacuum's IP address and its token. You can get the token with [Xiaomi Cloud Tokens Extractor](https://github.com/PiotrMachowski/Xiaomi-cloud-tokens-extractor).

1. Download [install.py](install.py).
2. In a terminal, in the folder with the file, run:

```
pip install python-miio
python install.py
```

3. The script's messages are in Ukrainian. It asks for two things: first the IP address, then the token (hidden while you type). It then sends the command and prints the vacuum's reply.

**Keep the token private:** anyone on your network who has it can control the vacuum.

### Method 4. Valetudo

Open the vacuum's web interface: **Robot Settings → Misc Settings → Voice packs**. Enter the URL, language code, MD5 (the Hash field) and size from the table above, then click **Set Voice Pack**.

## Check that it works

Wait a few minutes and start a cleaning. You should hear "Підняти вітрила, сраки ліниві!"

## Troubleshooting

- **Still the old voice.** Wait a few more minutes, put the vacuum on its dock and repeat the installation.
- **No sound.** Check the volume in the Xiaomi Home app.
- **The pack does not download.** The MD5 and size must match the table exactly.

## Restoring the stock voice

Choose any voice language in the Xiaomi Home app.

## Please note

- This is an unofficial project, not affiliated with Xiaomi or Dreame. Install at your own risk.
- The voice is AI-generated (Gemini).
- The characters are fictional.
