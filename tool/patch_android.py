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

# --- Koyu pencere zemini + koyu gezinme çubuğu (beyaz çubuğu önler) ---
res = root / "android/app/src/main/res"
(res / "values").mkdir(parents=True, exist_ok=True)
(res / "values/colors.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="kible_bg">#101C18</color>\n</resources>\n',
    encoding="utf-8")
extra = (
    '        <item name="android:navigationBarColor">@color/kible_bg</item>\n'
    '        <item name="android:statusBarColor">@color/kible_bg</item>\n'
    '        <item name="android:enforceNavigationBarContrast">false</item>\n'
)
for styles in res.glob("values*/styles.xml"):
    t = styles.read_text(encoding="utf-8")
    t = t.replace("?android:colorBackground", "@color/kible_bg")
    t = re.sub(r'(<style name="(?:LaunchTheme|NormalTheme)"[^>]*>\n)', lambda m: m.group(1) + extra, t)
    styles.write_text(t, encoding="utf-8")
for lb in res.glob("drawable*/launch_background.xml"):
    t = lb.read_text(encoding="utf-8")
    t = t.replace("@android:color/white", "@color/kible_bg")
    lb.write_text(t, encoding="utf-8")
print("Koyu tema uygulandı.")
