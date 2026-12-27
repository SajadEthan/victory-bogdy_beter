# Rollback — cyberpunk-rdna2 Core

## برگشت تغییرات Core 12 (سایه‌های اولترا، RT قابل‌مشاهده، حافظهٔ کمتر و کاهش ghosting FG)

- **خاموش‌کردن کل پروفایل Core 12:** `set VICTORY_FORCE_RDNA2_QUALITY=off` و سپس `CALL PLAY.cmd`؛ یا در `settings.ini` مقدار `rdna2_quality = off`. این کار سایه‌های اولترا، نورپردازی/چهره/تکسچرهای بالاتر، `motion_blur = off`/`vrs_enabled = off` و هدف حافظهٔ ۸۵٪ را در زمان اجرا به مقادیر خود بازی/فایل برمی‌گرداند (کش/سیو/نصب دست‌نخورده).
- **برگرداندن یک ردیف خاص:** هر ردیف را می‌توانی در `settings.ini` با مقدار دلخواه بنویسی (مقدار فایل بر پروفایل اولویت دارد)؛ مثلاً `motion_blur = on`، `vrs_enabled = on`، `vram_target = 88%`، `directional_shadow_quality = high`، `lighting_quality = high`، `ped_max_texture_quality = high`، `reflection_quality = medium` (چون `reflection_quality` در شروع اعمال می‌شود، از F10 حین بازی تغییرش نده).
- **پریست‌های RT:** برای برگشت به مقادیر قدیمی سایه‌های RT/استخر حافظه، مقدار `rt_directional_shadows`/`rt_local_shadows` را در `settings.ini` بنویس یا `ray_tracing = full` را انتخاب کن. `BOGDY_RT_BUILD_STAGE_BARRIER=0` باریِر پیش‌فرض Core 12 را خاموش می‌کند و `BOGDY_RT_POSITIONS_MB=512`/`1024` و `BOGDY_VRAM_TARGET_PCT=88` تیونینگ حافظه را برمی‌گردانند.
- **غیرفعال‌کردن کاهش ghosting تنظیمات:** `motion_blur = on` یا `vrs_enabled = on` در `settings.ini` (یا حذف پروفایل)؛ اگر باز هم ghosting بود `frame_generation = off` یا `BOGDY_FSR_HUDLESS=0` (رفتار قدیمی HUD) را A/B کن.
- **برگشت کامل به Core 11:** فایل‌های نسخه را از بستهٔ `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core11.zip` (یا از `recovery\pre-update-*`/healthy snapshot) دوباره در همان پوشه استخراج کن؛ سیوها، `settings.ini` (ردیف‌های جدید نادیده گرفته می‌شوند)، کش شیدر و `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\` دست‌نخورده می‌مانند.
- **انتشار لانچر مستقل:** تگ `cyberpunk-rdna2-launcher-standalone` حالا `cyberpunk-rdna2-launcher-standalone-core12.zip` (لانچر نسخهٔ 12.0.0.0) را دارد و روی تگ‌های `core-N` یا سیو/کش اثری ندارد.

## برگشت تغییرات Core 11 (لانچر کامل تنظیمات، دانلود فایل‌ها و لانچر مستقل)

- **فایل‌های دانلودشده در لانچر:** بسته/سورس/لانچر مستقل/`SHA256SUMS.txt` در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\updates\` ذخیره می‌شوند؛ پاک‌کردن یا نگه‌داشتن آن‌ها به سیو، تنظیمات، کش شیدر یا نصب بازی کاری ندارد. نصب بسته فقط با دکمهٔ **Install update** انجام می‌شود.
- **برگشت نصب روی لانچر خالی (bootstrap):** وقتی بسته روی پوشه‌ای نصب شده که فقط لانچر داشته، `recovery\pre-update-<زمان>` (ممکن است خالی باشد) ساخته شده و نسخهٔ سالم قبلی ثبت نشده است. برای برگشت، فایل‌های نسخهٔ Core 10 را از بستهٔ `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core10.zip` دوباره در همان پوشه استخراج کن (یا فقط فایل‌های لانچر/موتور را جایگزین کن)؛ سیوها، `settings.ini` و کش شیدر دست‌نخورده می‌مانند. بعد از اولین نصب کامل، **Save healthy snapshot**/رول‌بک تب Recovery مثل قبل کار می‌کند.
- **برگشت به لانچر مستقل:** فایل‌های موتور و بازی جدا از لانچر هستند؛ می‌توانی فقط `cyberpunk-rdna2-launcher-standalone-core11.zip` را دوباره در پوشهٔ دلخواه استخراج کنی. فایل‌های `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\` (`config.json`، بکاپ‌ها، `updates`، `recovery`، `healthy`، `benchmarks`) در هر دو حالت حفظ می‌شوند و می‌توان آن‌ها را جداگانه پاک کرد.
- **ردیف‌های جدید لانچر:** ردیف‌های `rdna2_quality` و تمام ردیف‌های پروفایل RDNA 2 و تنظیمات ویدیویی فقط ردیف‌های واقعی `settings.ini` هستند که موتور Core 10 هم آن‌ها را می‌شناسد؛ حذف/تغییر مقدار هر کدام مثل قبل از طریق `settings.ini` یا بکاپ‌های `backups\settings-*.ini` ممکن است. `resolution`/`display_mode`/`hdr`/`vsync`/`frame_rate` و ردیف‌های `default` را می‌توان به `default` برگرداند تا مقدار خود بازی بماند.
- **انتشار لانچر مستقل:** تگ `cyberpunk-rdna2-launcher-standalone` فقط `cyberpunk-rdna2-launcher-standalone-core11.zip` را دارد و روی تگ‌های `core-N` یا تشخیص نسخه در لانچر اثری ندارد (تگ بدون شمارهٔ `core-N` است).

## برگشت تغییرات Core 10 (پروفایل کیفیت RDNA 2 و بازبینی FSR/FG)

- **خاموش‌کردن پروفایل فقط برای یک اجرا:** `set VICTORY_FORCE_RDNA2_QUALITY=off` و سپس `CALL PLAY.cmd`؛ یا در `settings.ini` مقدار `rdna2_quality = off` را بگذار. پروفایل هیچ فایلی از کش/سیو/نصب را عوض نمی‌کند و فقط در زمان اجرا فیلدهای تنظیمات بلوک عنوان را پر می‌کند؛ پس خاموش‌کردن آن فوراً مقادیر خود بازی/فایل را برمی‌گرداند.
- **برگرداندن یک ردیف خاص:** هر ردیفی را که پروفایل بالا برده (مثل `shadow_alpha_shadow_quality`، `ped_max_texture_quality`، `water_reflection_ssr`، `tex_lod_scale_buildings`) می‌توانی در `settings.ini` با مقدار دلخواه (مثلاً `high` یا `off` یا `1`) بنویسی؛ مقدار نوشته‌شدهٔ فایل همیشه بر پروفایل اولویت دارد.
- **برگشت کامل به Core 9:** فایل‌های نسخه را طبق بخش «اگر در همان پوشهٔ نصب به‌روزرسانی کرده‌ای» جایگزین کن یا از دکمهٔ **Rollback to healthy snapshot** تب Recovery استفاده کن؛ سیوها، `settings.ini` (فقط ردیف جدید `rdna2_quality` ممکن است نادیده گرفته شود) و کش شیدر دست‌نخورده می‌مانند. Core 9 ردیف ناشناس `rdna2_quality` را فقط با هشدار نادیده می‌گیرد و بازی را متوقف نمی‌کند (`RETIRED` نیست، unknown key).
- **توضیح کامل فیلدها، ایده‌های گرفته‌شده از Cyberpunk 2077/Modern Warfare و محدودیت‌ها:** [QUALITY-RDNA2.md](QUALITY-RDNA2.md).

## برگشت تغییرات Core 9 (بکاپ خودکار زمان‌بندی‌شده)

- **خاموش‌کردن/تغییر بکاپ خودکار:** در تب Recovery بخش Automatic backup انتخاب‌گر بازه را بین ۱، ۳ یا ۷ روز تغییر بده؛ مقدار در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\config.json` با کلید `autoBackupDays` ذخیره می‌شود. برای برگشت به رفتار Core 8 کافی است فایل‌های نسخهٔ Core 8 را برگردانی؛ بکاپ‌های خودکار موجود در `recovery\backups` دست‌نخورده می‌مانند.
- **حذف بکاپ‌های خودکار:** بکاپ‌های خودکار با نام `recovery-auto-<زمان>.zip` در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\recovery\backups\` هستند و فقط ۵ مورد آخر نگه داشته می‌شود. حذف دستی آن‌ها یا پاک‌کردن کل پوشه به سیوها/تنظیمات/کش کاری ندارد؛ بکاپ‌های دستی (`recovery-<زمان>.zip`) با نام متفاوت‌اند و هرگز توسط نگهداری خودکار حذف نمی‌شوند.
- **بازگردانی یک بکاپ خودکار:** مثل بکاپ دستی از فهرست بکاپ‌های تب Recovery انتخاب و **Restore selected backup** را بزن؛ پوشه‌های فعلی `data` و `cache` به `.before-restore-<زمان>` تغییر نام می‌دهند و قابل برگشت‌اند.
- **تغییر زمان آخرین بکاپ خودکار:** اگر بخواهی بکاپ خودکار بعدی زودتر/دیرتر اجرا شود بازه را عوض کن یا بکاپ‌های `recovery-auto-*` را پاک کن؛ با نبود بکاپ خودکار، در شروع بعدی لانچر یا پایان اجرای بازی یک بکاپ خودکار تازه ساخته می‌شود.

## برگشت تغییرات Core 8 (نصب خودکار به‌روزرسانی)

- **بازگشت خودکار هنگام خطای نصب:** اگر نصب به‌روزرسانی در مرحلهٔ کپی یا تأیید فایل خطا بدهد، لانچر خودکار همهٔ موارد جایگزین‌شده را از `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\recovery\pre-update-<زمان>` برمی‌گرداند و فایل‌های نسخهٔ تازه‌ای را که قبلاً وجود نداشتند حذف می‌کند؛ خطا در تب Updates نمایش داده می‌شود. پوشهٔ staging در `updates\staging` پاک می‌شود.
- **بازگشت دستی پس از نصب موفق:** پیش از جایگزینی، نسخهٔ سالم فعلی در `healthy` به‌روز شده است (نسخهٔ سالم قبلی در `recovery\healthy-old-<زمان>` مانده است)؛ بنابراین دکمهٔ **Rollback to healthy snapshot** در تب Recovery نسخهٔ قبل از به‌روزرسانی را برمی‌گرداند و همان‌جا هم کپی `recovery\pre-rollback-<زمان>` گرفته می‌شود. کپی `recovery\pre-update-<زمان>` هم دست‌نخورده می‌ماند و می‌توان فایل‌های نسخه را دستی از آن برگرداند.
- **اگر لانچر پس از نصب دوباره اجرا نشد:** فایل‌های نسخه نصب شده‌اند؛ کافی است پنجرهٔ لانچر را ببند و `cyberpunk-rdna2-launcher.exe` (یا `CYBERPUNK-RDNA2-LAUNCHER.cmd`) را دوباره اجرا کن. اگر نسخهٔ جدید مشکل داشت، از تب Recovery رول‌بک کن یا بکاپ `pre-update` را برگردان.
- **سیو/تنظیمات/کش:** نصب فقط فایل‌های نسخه را جایگزین می‌کند؛ سیوها، `settings.ini`، کش شیدر و مادهای نامرتبط در `mods` دست نمی‌خورند. پوشه‌های `recovery\pre-update-*` و `recovery\healthy-old-*` فقط نسخهٔ فایل‌های نسخه‌اند و می‌توان بعد از اطمینان از سلامت نسخهٔ جدید آن‌ها را پاک کرد.

## برگشت تغییرات Core 7 (برچسب صحنه و بنچمارک چند اجرایی)

- **نتیجه‌های بنچمارک:** `benchmarks\results.json` در Core 7 ساختار ۲ دارد (`results` با فیلدهای اضافهٔ `scene`، `batch_id`، `run_index`، `run_total` و فهرست `batches` برای خلاصه‌های چند اجرا). Core 6 فیلدهای اضافهٔ نتیجه‌ها را نادیده می‌گیرد؛ اگر لازم است کاملاً به Core 6 برگردی، قبل از اجرای آن از پوشهٔ `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\benchmarks\` کپی بگیر چون ذخیرهٔ نتیجهٔ جدید در Core 6 فهرست `batches` را حذف می‌کند. برای پاک‌کردن نتیجه‌ها و خلاصه‌ها همان پوشه را پاک کن؛ به سیو/تنظیمات/کش کاری ندارد.
- **اجرای ۳ بار خودکار:** در حالت «۳ اجرای خودکار»، لانچر بین اجراها بازی را می‌بندد (درخواست بستن پنجره و در صورت نیاز بستن پروسه) و دوباره اجرا می‌کند؛ این رفتار فقط در اجرای بنچمارک چندتایی است. برای برگشت به رفتار تک‌اجرایی کافی است انتخابگر حالت اجرا را روی «یک اجرا» بگذاری یا فایل‌های نسخهٔ Core 6 را برگردانی (رول‌بک نسخهٔ سالم یا جایگزینی لانچر).
- **برچسب صحنه:** نتیجه‌های بدون فیلد صحنه (Core 6 و قبل‌تر) «بدون برچسب» نمایش داده می‌شوند؛ حذف برچسب نیاز به تغییر فایل ندارد.

## برگشت تغییرات Core 6 (بنچمارک، بازیابی، به‌روزرسانی)

- **بازگشت به نسخهٔ سالم با یک کلیک:** در لانچر تب **Recovery** → بخش Healthy version snapshot → دکمهٔ **Rollback to healthy snapshot**. لانچر ابتدا از فایل‌های فعلی کپی `recovery\pre-rollback-<زمان>` می‌گیرد و سپس فایل‌های نسخه (موتور، `build-info.json`/`release-info.json`، `shader-replace*`، `scripts`، لانچر و تم F10) را از `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\healthy\files` برمی‌گرداند. سیوها، `settings.ini` و کش شیدر دست نمی‌خورند. اگر نسخهٔ سالم از Core 5 مانده باشد، این کار همان Core 5 را برمی‌گرداند.
- **بازگردانی سیو/تنظیمات/کش:** در تب **Recovery** → بخش Full backup and restore، بکاپ ZIP موردنظر (`recovery-*.zip` در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\recovery\backups\`) را انتخاب و **Restore selected backup** را بزن. پوشه‌های فعلی `data` و `cache` به `.before-restore-<زمان>` تغییر نام می‌دهند و محتویات بکاپ extract می‌شود؛ پس برگشت از خود بازگردانی هم با همان پوشه‌های `.before-restore-*` ممکن است (بازی را قبل از بازگردانی ببند). بکاپ کامل شامل `%LOCALAPPDATA%\VIctoryBogdy\data` (سیوها و `settings.ini`) و کش شیدر (`bogdy-cache` یا مسیر `launcher-cache-dir.txt`) است.
- **گزارش کرش/DRED:** اگر بازی کرش کرد، گزارش خودکار در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\recovery\reports\crash-*.txt` و `.json` ساخته می‌شود. این گزارش‌ها فقط اطلاعات تشخیصی‌اند و روی بازی اثری ندارند؛ برای پاک‌کردنشان همان پوشه را می‌توان خالی کرد.
- **به‌روزرسانی/دانلود:** فایل‌های دانلودشده در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\updates\` هستند و نصب خودکار انجام نمی‌شود؛ برای برگشت کافی است بستهٔ Core 5 یا نسخهٔ قبلی را دوباره در پوشهٔ نصب extract کنی (یا از رول‌بک نسخهٔ سالم استفاده کنی). برای حذف کامل قابلیت‌های جدید، `BENCHMARK-RECOVERY-UPDATES.md` را نادیده بگیر و فایل‌های Core 5 را جایگزین کن؛ پوشهٔ `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\` را هم می‌توان پاک کرد (به سیو/کش/نصب کاری ندارد).
- **بنچمارک:** نتیجه‌های بنچمارک در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\benchmarks\` (`results.json` و فایل‌های `bench-*.frames.csv`) ذخیره می‌شوند و روی بازی یا تنظیماتش اثری ندارند؛ `BOGDY_FRAME_CSV` فقط به پروسهٔ همان اجرا داده می‌شود و پس از شروع بازی متغیر به حالت قبل برمی‌گردد. برای حذف نتیجه‌ها همان پوشه را پاک کن.
- **پریست پیشنهادی:** دکمهٔ Apply recommended preset فقط `settings.ini` را مثل پریست‌های Core 5 با بکاپ در `backups\` تغییر می‌دهد؛ برای برگشت از بکاپ `settings-*.ini` یا پریست دلخواه در تب Controls استفاده کن.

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
