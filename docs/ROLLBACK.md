# Rollback — cyberpunk-rdna2 Core

## برگشت تغییرات Core 5 (لانچر و تم F10)

- **اجرای بازی بدون لانچر:** کافی است `PLAY.cmd` یا `RUN-CYBERPUNK-RDNA2.cmd` را مثل قبل اجرا کنی؛ لانچر هیچ فایلی از موتور/کش را عوض نمی‌کند و اجرای مستقیم بازی همیشه ممکن است. برای حذف لانچر فقط `cyberpunk-rdna2-launcher.exe`، `cyberpunk-rdna2-launcher.ps1`، `CYBERPUNK-RDNA2-LAUNCHER.cmd` و پوشهٔ `launcher\` را کنار بگذار.
- **برگرداندن تم پیش‌فرض F10:** در بازی `F10` → `Settings` → `Appearance` → `Theme` تم `Neon Rosa Dark` (`bogdy_neon_rosa.ini`) یا `victory_deluxe.ini` را انتخاب کن؛ یا در `mods\BogdyMenu\settings.ini` مقدار `theme_file=cyberpunk-rdna2.ini` را به `theme_file=bogdy_neon_rosa.ini` برگردان. اگر لانچر تم را پیش‌فرض کرده باشد، نسخهٔ قبلی در `mods\BogdyMenu\settings.ini.bak-cyberpunk-rdna2` هست. فایل `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` و پوشهٔ `cyberpunk-rdna2\` را می‌توان نگه داشت یا حذف کرد.
- **برگرداندن تنظیمات بازی:** لانچر قبل از هر تغییر بکاپ گرفته؛ از دکمهٔ **Restore** در لانچر یا از پوشهٔ `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\backups\` آخرین `settings-*.ini` را روی `%LOCALAPPDATA%\VIctoryBogdy\data\7952987A\settings.ini` کپی کن. بکاپ‌های دستی خودت هم دست‌نخورده مانده‌اند.
- **حذف تنظیمات لانچر:** پوشهٔ `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\` (شامل `config.json`، بکاپ‌ها و لاگ‌ها) را می‌توان پاک کرد؛ به سیو، کش شیدر یا مسیر نصب کاری ندارد.
- اگر تم/لانچر مشکل داشت، نسخهٔ قبلی `cyberpunk-rdna2-launcher.exe`/`launcher\` را طبق بکاپ خودت برگردان؛ کش شیدر و سیوها نیازی به تغییر ندارند.

## خاموش کردن سریع تغییرات Core 4 (FSR / Frame Generation)

برای برگشت هر کدام از پیش‌فرض‌های FSR/FG فقط برای همان session:

```cmd
set BOGDY_FSR_HUDLESS=0
set BOGDY_UPSCALER_PAUSE_RESET=0
set BOGDY_FG_POOL_TRIM=0
CALL PLAY.cmd
```

- `BOGDY_FSR_HUDLESS=0` کپچر بدون HUD را خاموش می‌کند (رفتار قبلی؛ ممکن است HUD در فریم‌های تولیدشده ghost شود). `fsr_hudless = off` در `settings.ini` هم همین کار را می‌کند.
- `BOGDY_UPSCALER_PAUSE_RESET=0` reset تاریخچهٔ FSR بعد از توقف بیش از ۱ ثانیه را خاموش می‌کند.
- `BOGDY_FG_POOL_TRIM=0` آزادسازی کپی‌های idle و رینگ HUDless را خاموش می‌کند (VRAM بیشتر نگه داشته می‌شود).
- برای A/B مسیر Frame Generation روی RX 6800 XT: `BOGDY_FSR_FG_PROXY=1` مسیر swap-chain AMD را امتحان می‌کند (پیش‌فرض `0` یعنی pacer داخلی لایه)؛ `BOGDY_FSR_VERSION=3.1` هم آپ‌اسکیل را موقتاً روی FSR 3.1 می‌برد.
- برای برگشت گاردهای Core 2: `BOGDY_FSR_INPUT_FIT=0` و `BOGDY_AMD_FSR_MASKS=on`.

هیچ‌کدام از این متغیرها به سیو، `settings.ini`، مسیر نصب یا کش شیدر دست نمی‌زنند.

## خاموش کردن سریع تغییرات Core 3 (پریست‌های RT)

پریست‌های RT فقط با انتخاب `series-s`، `ps5` یا `ps5-pro` در ردیف `ray_tracing` فعال می‌شوند. برای برگشت به رفتار Core 2 کافی است در `settings.ini` بنویسی:

```ini
[picture]
ray_tracing = full
```

یا فقط برای یک اجرا:

```cmd
set VICTORY_FORCE_RAY_TRACING=full
CALL PLAY.cmd
```

اگر فقط می‌خواهی بخشی از تیونینگ میزبان را برگردانی:

```cmd
set BOGDY_RT_REFIT_EVERY=1
set BOGDY_RT_POSITIONS_MB=512
set BOGDY_RT_SERIAL_BUILDS=0
set BOGDY_TITLE_DENOISERS=on
CALL PLAY.cmd
```

این متغیرها بر پریست اولویت دارند و به کش، سیو یا فایل‌های نصب دست نمی‌زنند.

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
