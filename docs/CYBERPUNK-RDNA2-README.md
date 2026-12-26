# cyberpunk-rdna2 — Core 6: مرکز بنچمارک، بازیابی و به‌روزرسانی (بر پایهٔ VIctory Bogdy 3.1.1 Deluxe)

این بیلد هستهٔ پایدار RDNA 2، اصلاحات شیشه/درختان، سه پریست Ray Tracing برای **RX 6800 XT**، اصلاحات/بهینه‌سازی FSR 4.1.2 و Frame Generation، تم و برند cyberpunk-rdna2، لانچر دسکتاپ ویندوزی با تم کامل و پیش‌فرض منوی F10 و **مرکز بنچمارک، بازیابی و به‌روزرسانی** را ارائه می‌دهد.

## تغییرات این بیلد (Core 6)

- **مرکز بنچمارک در لانچر:** بنچمارک کوتاه ۳۰/۶۰/۹۰ ثانیه‌ای با `BOGDY_FRAME_CSV` (فقط برای پروسهٔ بازی) از اولین فریم `in_world=1`؛ نمایش **میانگین FPS، ۱٪ لاو، کمینهٔ FPS، P99، VRAM، دما و مصرف برق** (سنسورها بهترین‌تلاش‌اند و در نبود سنسور `N/A` با ذکر منبع نمایش داده می‌شود)، **پیشنهاد خودکار یکی از سه پریست RX 6800 XT** با دکمهٔ اعمال، ذخیرهٔ خودکار نتیجه‌ها در `benchmarks\results.json` و **مقایسهٔ نتایج A/B**.
- **تشخیص کرش DXGI/DRED و گزارش خودکار:** بررسی لاگ‌های `amd-preload-v1\logs` (`*-runtime.log`، `*.exit.json`) برای `DXGI_ERROR_DEVICE_REMOVED/HUNG`، `0x887A0005/0006`، DRED/PageFault و خروج غیرصفر؛ ساخت خودکار گزارش `.txt` و `.json` در `recovery\reports` پس از خروج بازی و در شروع/اسکن دستی.
- **بکاپ و بازگردانی کامل:** بکاپ ZIP از پوشهٔ `data` (سیوها و `settings.ini`) و کش شیدر (`bogdy-cache` یا مسیر ثبت‌شده) در `recovery\backups`، با بازگردانی ایمن و نگه‌داشتن پوشه‌های قبلی به‌صورت `.before-restore-<زمان>`.
- **نسخهٔ سالم و بازگشت یک‌کلیکی:** ذخیرهٔ نسخهٔ سالم در `healthy` (خودکار در اولین اجرا و دستی) و بازگشت فایل‌های نسخه (موتور، build/release-info، شیدرها، اسکریپت‌ها، لانچر و تم F10) با نگه‌داشتن نسخهٔ قبل در `recovery\pre-rollback-<زمان>`؛ سیوها، تنظیمات، کش و مادهای نامرتبط دست نمی‌خورند.
- **مرکز به‌روزرسانی GitHub Releases:** اتصال به مخزن عمومی `SajadEthan/victory-bogdy_beter`، مقایسهٔ نسخه با تگ‌های `core-N`، نمایش جزئیات آخرین انتشار، باز کردن صفحهٔ انتشار و دانلود پس‌زمینهٔ ZIP بسته با بررسی SHA-256 (digest دارایی یا `SHA256SUMS.txt`).
- **انتشار کامل:** بستهٔ نصب Core 6 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core6.zip`)، `SHA256SUMS.txt` و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. راهنمای کامل بخش‌های جدید در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است.

## تغییرات Core 5 (لانچر و تم F10 — حفظ‌شده)

- **لانچر دسکتاپ `cyberpunk-rdna2`:** فایل `cyberpunk-rdna2-launcher.exe` (و جایگزین `CYBERPUNK-RDNA2-LAUNCHER.cmd`) با نام، عنوان پنجره، آیکون و لوگوی یکسان `cyberpunk-rdna2`، ظاهر سایبرپانک با پالت مشکی/سرخابی-بنفش نئونی/صورتی گرم، پس‌زمینهٔ متحرک شهر نئونی، انیمیشن‌ها و کنترل‌های دیجیتال. رابط کامل **فارسی و انگلیسی** (راست‌به‌چپ در فارسی) دارد.
- **امکانات لانچر:** تشخیص پوشهٔ بازی (از تنظیمات قبلی، `game-folder.txt`، `VICTORY_GAME_DIR`، لانچر رسمی و مسیرهای رایج + انتخاب دستی)، سه پریست **Xbox Series S / PS5 / PS5 Pro**، انتخاب **FSR/XeSS** و **Frame Generation** (`2x`/تولیدکننده، HUDless)، تنظیمات **RT و کیفیت** (`ray_tracing`, `image_preset`, `texture_detail`, `motion_blur`, `anisotropy`, `upscaler_mode`, `upscaler_sharpening`)، **بکاپ و بازگردانی `settings.ini`**، **آماده‌سازی ایمن کش شیدر** (بدون پاک‌کردن کش قبلی) و **اجرای بازی**.
- **تم کامل و پیش‌فرض منوی F10 با نام `cyberpunk-rdna2`:** پالت مشکی/بنفش با نئون سرخابی/صورتی/فیروزه‌ای، پنل‌های شیشه‌ای، قاب و glow نئونی، پلاک انتخاب شیشه‌ای، لوگوی V نئونی با نخل و خط آسمان شهر، بنر شهر نئونی، باران نئونی و انیمیشن‌ها؛ همهٔ گزینه‌های Bogdy Menu با این تم نمایش داده می‌شوند. تم در `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` است و برای نصب‌های جدید پیش‌فرض می‌شود؛ اگر تم دیگری انتخاب کرده باشی، دست‌نخورده می‌ماند. جزئیات کامل در [LAUNCHER.md](LAUNCHER.md).
- **حفظ مسیرها و لایسنس:** لانچر مسیر نصب، سیوها، کش شیدر و `DataDirectory`/`CacheDirectory` را تغییر نمی‌دهد، قبل از هر تغییر در `settings.ini` بکاپ می‌گیرد و شناسه‌های `BOGDY_*`، نام `victory-amd.exe` و لایسنس‌ها دست‌نخورده‌اند.

## تغییرات Core 4 (حفظ‌شده)

- **رفع ghosting و مشکلات HUD در Frame Generation:** روی AMD (از جمله RX 6800 XT) کپچر رنگِ بدون HUD (`BOGDY_FSR_HUDLESS`) وقتی سوییچ تنظیم نشده باشد **پیش‌فرض روشن** است؛ پس HUD و متن‌ها در فریم‌های تولیدشده دوباره‌سازی/ghost نمی‌شوند. برای برگشت: `BOGDY_FSR_HUDLESS=0` (یا در `settings.ini`: `fsr_hudless = off`).
- **رفع ghosting تاریخچهٔ زمانی:** reset تاریخچهٔ FSR بعد از توقف بیش از ۱ ثانیه (منو، لودینگ، نقشه) روی AMD **پیش‌فرض روشن** است (`BOGDY_UPSCALER_PAUSE_RESET`؛ برای برگشت `=0`). علاوه بر این، وقتی context فریم‌جنریشن به‌خاطر تغییر رزولوشن/فلگ‌ها تازه ساخته می‌شود، فریم اول با `reset=true` می‌رود تا تاریخچهٔ قبلی وارد context تازه نشود.
- **رفع خرابی تصویر و عدم تطابق motion vector هنگام Frame Generation:** کپی‌های depth/motion-vector دیگر در اندازهٔ کامل تکسچر عنوان ساخته نمی‌شوند؛ motion vector فقط از ناحیهٔ مصرفی (`render` یا `upscale` برای MVهای display-resolution) کپی می‌شود و description ورودی‌ها به runtime با اندازهٔ `renderSize`/ناحیهٔ مصرفی fit می‌شود (همان محافظ FSR 4.1.2 / FidelityFX-SDK #218 که به Frame Generation هم تعمیم داده شد). تکسچر کوچک‌تر از ناحیهٔ مصرفی هم قبل از dispatch رد می‌شود.
- **بهینه‌سازی و VRAM:** کپی‌های idle و رینگ HUDless با `BOGDY_FG_POOL_TRIM` روی AMD پیش‌فرض آزاد می‌شوند (رینگ از ۲ تکسچر شروع می‌کند، حداکثر ۶، و بی‌استفاده آزاد می‌شود؛ کپی‌های FG بعد از خاموش‌شدن FG آزاد می‌شوند). تخصیص‌های `Vec` در هر dispatch مسیر FSR حذف شدند و روی stack رفتند. هیچ کاهشی در رزولوشن رندر، پریست کیفیت FSR یا شدت شارپنینگ داده نشده است.
- **مسیر پایدار FSR Frame Generation روی RX 6800 XT:** FSR 4 Frame Generation بومی فقط روی RX 9000 (RDNA 4) موجود است؛ روی RX 6800 XT رانتایم AMD نسخهٔ **FSR 3.1 frame interpolation** را ارائه می‌دهد و مسیر پایدار همین است (pacer داخلی لایه با `BOGDY_FSR_FG_PROXY=0` که اسکریپت Radeonهای قدیمی‌تر ست می‌کند). لاگ هنگام ساخت context صریحاً `provider` و `path` را نشان می‌دهد. کیفیت، محدودیت artifactها (حرکت سریع دوربین/شفافیت/ذرات) و تأخیر تخمینی (حدود یک بازهٔ نمایش تا چند میلی‌ثانیه) در [FSR-FG-RDNA2.md](FSR-FG-RDNA2.md) مستند شده است.
- **بهینه‌سازی FSR 4.1.2:** محافظ‌های Core 2 فعال می‌مانند (`BOGDY_FSR_INPUT_FIT` پیش‌فرض روشن با FSR 4، `BOGDY_AMD_FSR_MASKS=off` پیش‌فرض با FSR 4) و مسیر dispatch بدون تخصیص حافظهٔ اضافی است. جزئیات کامل، جدول برآورد FPS/VRAM و روش اندازه‌گیری در [FSR-FG-RDNA2.md](FSR-FG-RDNA2.md) آمده است.
- **سه پریست RT برای RX 6800 XT:** در ردیف `ray_tracing` مقادیر `series-s` (Xbox Series S)، `ps5` (PS5) و `ps5-pro` (PS5 Pro) باقی مانده‌اند. جزئیات در [RT-PRESETS.md](RT-PRESETS.md) است و از F10، `settings.ini` و اسکریپت‌های `PLAY-RT-*.cmd` انتخاب می‌شوند.
- **رفع علت شناخته‌شدهٔ کرش `DXGI_ERROR_DEVICE_REMOVED` / `0x887A0005` در تغییر کاراکتر:** `BOGDY_SLOT_HOLD_INFLIGHT` روی AMD پیش‌فرض روشن است (برای A/B: `BOGDY_SLOT_HOLD_INFLIGHT=0`).
- **رفع پرش/ناپدید شدن درختان دوردست:** روی RDNA 2 شیدرهای LOD depth-reject پیش‌فرض فعال‌اند (`BOGDY_LOD_DEPTH_REJECT`؛ برگشت با `=0`).
- **تم سایبرپانک و برند cyberpunk-rdna2:** صفحهٔ شروع، هدر F9/F10، عنوان پنجره و آیکون برنامه با نام و نشان cyberpunk-rdna2؛ پالت F9/لودینگ نئونی. رفتار شمارش شیدرها و اطلاعات F9 دست‌نخورده است.
- **حفظ نصب، سیو، تنظیمات و کش:** مسیر داده‌ها، سیوها، تنظیمات، کش شیدر و نام فایل‌های موتور (`victory-amd.exe`) تغییر نکرده‌اند.

## نصب

### روش ۱: نصب در پوشهٔ جدید (پیشنهادی)

1. فایل `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core6.zip` را در یک پوشهٔ جدید استخراج کن.
2. `cyberpunk-rdna2-launcher.exe` (یا `CYBERPUNK-RDNA2-LAUNCHER.cmd`) را اجرا کن؛ از داخل لانچر می‌توانی پوشهٔ بازی را تشخیص بدهی، پریست/تنظیمات را ذخیره کنی، کش شیدر را آماده کنی، بازی را اجرا کنی، در تب **Benchmark** بنچمارک بگیری و پریست پیشنهادی را اعمال کنی، در تب **Recovery** بکاپ کامل/نسخهٔ سالم بگیر یا کرش را بررسی کنی و در تب **Updates** به‌روزرسانی را از GitHub Releases بررسی/دانلود کنی. اجرای مستقیم با `RUN-CYBERPUNK-RDNA2.cmd`، `PLAY.cmd` یا `PLAY-RT-*.cmd` هم مثل قبل کار می‌کند.
3. بازی و سیوها از مسیرهای قبلی `%LOCALAPPDATA%\VIctoryBogdy\data\7952987A\` خوانده می‌شوند و کش قبلی دست‌نخورده می‌ماند. اگر مسیر بازی را قبلاً در launcher ثبت کرده‌ای، همان استفاده می‌شود.

### روش ۲: به‌روزرسانی در همان پوشهٔ نصب

برای به‌روزرسانی Core 5 به Core 6، بستهٔ جدید را در همان پوشه استخراج کن (یا فایل‌های زیر را جایگزین کن):

- `victory-amd.exe`
- `build-info.json`
- `release-info.json` (جدید؛ برای تشخیص نسخه در مرکز به‌روزرسانی)
- پوشه‌های `shader-replace` و `shader-replace-amd`
- `cyberpunk-rdna2-launcher.exe`، `cyberpunk-rdna2-launcher.ps1`، `CYBERPUNK-RDNA2-LAUNCHER.cmd` و پوشهٔ `launcher\`
- `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` و پوشهٔ `mods\BogdyMenu\themes\cyberpunk-rdna2\`
- مستندات جدید از جمله `BENCHMARK-RECOVERY-UPDATES.md`

قبل از جایگزینی از موارد بالا نسخهٔ قبلی را کنار بگذار (یا از دکمهٔ **Save healthy snapshot** در تب Recovery لانچر Core 6 استفاده کن). پوشه‌های `mods` (جز تم جدید؛ `settings.ini` و تم انتخاب‌شدهٔ قبلی دست‌نخورده می‌مانند)، `fsr`، `xess`، `D3D12`، `scripts`، `licenses`، سیوها و کش شیدر نیازی به تغییر ندارند.

> اولین اجرا ممکن است چند شیدر را دوباره آماده کند؛ این کار کش قبلی را پاک نمی‌کند و فقط ورودی‌های جدید را کنار آن می‌سازد. برای برگشت به فایل `ROLLBACK.md` داخل بسته مراجعه کن.

## سوییچ‌های مربوط به این بیلد

| سوییچ | پیش‌فرض | کار |
|---|---|---|
| `BOGDY_FSR_HUDLESS` | `on` روی AMD | کپی رنگ بدون HUD برای FSR FG (رفع ghosting HUD)؛ `0`/`off` خاموش. ردیف `fsr_hudless` در `settings.ini` هم همین را کنترل می‌کند. |
| `BOGDY_UPSCALER_PAUSE_RESET` | `on` روی AMD | reset تاریخچهٔ FSR بعد از توقف بیش از ۱ ثانیه؛ `0`/`off` خاموش. |
| `BOGDY_FG_POOL_TRIM` | `on` روی AMD | آزادسازی کپی‌های idle و رینگ HUDless (کاهش VRAM)؛ `0`/`off` خاموش. |
| `BOGDY_FSR_INPUT_FIT` | `on` با FSR 4 | سازگار کردن ورودی‌های بزرگ‌تر از رندر با ابعاد رندر (رفع خرابی FSR 4.1.2)؛ `0` خاموش. |
| `BOGDY_AMD_FSR_MASKS` | `off` با FSR 4 | نفرستادن ماسک‌های reactive/transparency به FSR 4؛ `on` رفتار قبلی. |
| `BOGDY_FSR_VERSION` | `4` | نسخهٔ آپ‌اسکیل FSR؛ برای A/B سریع‌تر/نرم‌تر `3.1`. |
| `BOGDY_FSR_FG_PROXY` | `0` در اسکریپت RX 6000 | `0` = pacer داخلی لایه (مسیر پایدار RX 6800 XT)؛ `1` = swap-chain AMD. |
| `BOGDY_SLOT_HOLD_INFLIGHT` | `on` روی AMD | نگه داشتن descriptor slotهای داینامیک تا پایان submissionهای در حال اجرا؛ `0` خاموش. |
| `BOGDY_LOD_DEPTH_REJECT` | `on` روی RDNA 2 | استفاده از ۱۳ شیدر LOD depth-reject به‌جای discard برای درختان؛ `0` خاموش. |
| `BOGDY_RT_REFIT_EVERY` | پریست RT | فاصلهٔ refit ساختارهای متحرک (1 تا 8 فریم). |
| `BOGDY_RT_POSITIONS_MB` | پریست RT | اندازهٔ pool موقعیت مثلث‌ها به MiB؛ `256`/`512`/`1024`. |
| `BOGDY_RT_SERIAL_BUILDS` | روشن در پریست‌ها | ساخت BVH به‌صورت سری برای پایداری RX 6800 XT؛ `0` خاموش. |
| `BOGDY_TITLE_DENOISERS` | پریست RT | `histories` در series-s، `on` در ps5/ps5-pro، `0` خاموشی کامل، `reflections` فقط فیلترها. |
| `BOGDY_SPLASH` | `on` | نمایش صفحهٔ شروع cyberpunk-rdna2؛ `0` آن را خاموش می‌کند (`start_picture = off` هم کار می‌کند). |
| `BOGDY_PERF_OVERLAY` | خاموش | F9؛ `1`/`full` پنل کامل، `mini` پنل کوچک. |

## نکته‌ها

- **لانچر، بنچمارک و بازیابی:** راهنمای کامل لانچر، جدول پریست‌ها، مسیر بکاپ‌ها و تم پیش‌فرض `cyberpunk-rdna2` در [LAUNCHER.md](LAUNCHER.md) و راهنمای تب‌های بنچمارک/بازیابی/به‌روزرسانی، منابع سنسورها، آستانه‌های پیشنهاد پریست و محدودیت‌ها در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است. لانچر فقط `settings.ini` بازی را با بکاپ ویرایش می‌کند و کش/سیو/مسیرها را تغییر نمی‌دهد؛ بکاپ کامل/بازگردانی/رول‌بک فقط با دکمه‌های صریح تب Recovery انجام می‌شوند.
- **دربارهٔ اندازه‌گیری:** هیچ RX 6800 XT فیزیکی/ویندوز واقعی در محیط ساخت در دسترس نبود؛ بنابراین FPS و VRAM واقعی و مقادیر دما/مصرف برق بنچمارک هنوز روی سخت‌افزار اندازه‌گیری نشده‌اند و ممکن است برخی سنسورها روی برخی سیستم‌ها `N/A` باشند. جدول‌های «برآورد» در `RT-PRESETS.md` و `FSR-FG-RDNA2.md` شفاف برچسب‌گذاری شده‌اند. تست‌های واحد، SelfTest لانچر (شامل تست‌های جدید بنچمارک/کرش/بکاپ/رول‌بک/به‌روزرسانی) و بیلد ویندوزی CI اجرا می‌شوند.
- پریست‌های RT فقط با انتخاب صریح `series-s` / `ps5` / `ps5-pro` فعال می‌شوند؛ `ray_tracing = full` دقیقاً همان رفتار قبلی را دارد.
- Frame Generation روی RX 6800 XT از مسیر FSR 3.1 frame interpolation استفاده می‌کند، چون FSR 4 FG بومی فقط روی RX 9000 است؛ این مسیر در لاگ و `FSR-FG-RDNA2.md` مستند شده و `BOGDY_FSR_FG_PROXY=0` (pacer لایه) مسیر پایدار آن است.
- لوگوی این بیلد بر اساس تصویر ارسالی کاربر به‌صورت گرافیک نئونی بازسازی شده است. اگر PNG اصلی را داخل پروژه بگذاری، همان را می‌توان جایگزین کرد.
- گزارش کامل تست‌ها در `TEST-REPORT.md` است.
