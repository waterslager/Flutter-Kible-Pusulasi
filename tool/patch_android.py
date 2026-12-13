#!/usr/bin/env python3
"""`flutter create` sonrası android/ klasörünü uyarlar:
izinler, dikey kilit, uygulama adı."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent
manifest = root / "android/app/src/main/AndroidManifest.xml"
text = manifest.read_text(encoding="utf-8")

perms = [
    "android.permission.VIBRATE",
    "android.permission.ACCESS_FINE_LOCATION",
    "android.permission.ACCESS_COARSE_LOCATION",
]
add = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in text)
if add:
    text = text.replace("<application", add + "    <application", 1)

text = re.sub(r'android:label="[^"]*"', 'android:label="Kıble Pusulası"', text, count=1)
if "android:screenOrientation" not in text:
    text = text.replace("<activity", '<activity android:screenOrientation="portrait"', 1)
manifest.write_text(text, encoding="utf-8")

print("Android projesi uyarlandı.")
