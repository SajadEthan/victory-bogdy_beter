# Rollback — cyberpunk-rdna2 Core

## اگر بسته را در پوشهٔ جدید نصب کرده‌ای

کافی است پوشهٔ جدید را کنار بگذاری و نسخهٔ قبلی `victory-amd.exe` را با `PLAY.cmd` یا `JUGAR.cmd` قبلی اجرا کنی. سیوها، تنظیمات و کش در `%LOCALAPPDATA%\VIctoryBogdy\` هستند و با پاک کردن پوشهٔ بستهٔ جدید از بین نمی‌روند.

## اگر در همان پوشهٔ نصب به‌روزرسانی کرده‌ای

قبل از جایگزینی باید از این چهار مورد بکاپ گرفته باشی:

- `victory-amd.exe`
- `build-info.json`
- `shader-replace\`
- `shader-replace-amd\`

برای برگشت، بکاپ‌ها را سر جای خودشان برگردان. به کش شیدر دست نزن؛ مسیر `%LOCALAPPDATA%\VIctoryBogdy\bogdy-cache` یا مسیر ثبت‌شده در `launcher-cache-dir.txt` تغییر نکرده است.

## خاموش کردن سریع تغییرات Core 2

برای برگشت هر کدام از پیش‌فرض‌های شیشه/درخت فقط برای همان session:

```cmd
set BOGDY_FSR_INPUT_FIT=0
set BOGDY_AMD_FSR_MASKS=on
set BOGDY_LOD_DEPTH_REJECT=0
CALL PLAY.cmd
```

`BOGDY_FSR_INPUT_FIT=0` گارد ورودی FSR 4 را خاموش می‌کند، `BOGDY_AMD_FSR_MASKS=on` ماسک‌های قبلی را برمی‌گرداند و `BOGDY_LOD_DEPTH_REJECT=0` شیدرهای LOD قبلی را انتخاب می‌کند. هیچ‌کدام کش را پاک یا مسیرها را عوض نمی‌کنند.

## خاموش کردن سریع تغییر کرش (بدون برگشت فایل‌ها)

اگر می‌خواهی رفتار قبلی descriptor slotها را تست کنی، یک متغیر محیطی موقت بگذار:

```cmd
set BOGDY_SLOT_HOLD_INFLIGHT=0
CALL PLAY.cmd
```

این کار فقط برای همان session است و به فایل‌ها یا کش دست نمی‌زند. برای برگشت، مقدار را حذف کن یا `1` بگذار.

## اگر کش شیدر مشکلی داشت

طبق قرار قبلی، کش را پاک نکن. اول با `BOGDY_SLOT_HOLD_INFLIGHT=0` تست کن؛ اگر مشکل ادامه داشت، پوشهٔ کش را کنار بگذار (نه حذف) و بازی را یک بار با بستهٔ قبلی اجرا کن. مسیر کش در `%LOCALAPPDATA%\VIctoryBogdy\bogdy-cache` است.
