# لانچر cyberpunk-rdna2 و تم منوی F10 — Core 6

این سند لانچر دسکتاپ ویندوزی `cyberpunk-rdna2`، تب‌های بنچمارک/بازیابی/به‌روزرسانی و تم کامل و پیش‌فرض `cyberpunk-rdna2` برای منوی F10 (Bogdy Menu) را توضیح می‌دهد. تمام مسیرهای نصب، سیوها، `settings.ini`، کش شیدر و شناسه‌های فنی `BOGDY_*` و نام فایل‌های موتور دست‌نخورده می‌مانند.

## فایل‌های بسته

- `cyberpunk-rdna2-launcher.exe` — اجراکنندهٔ دسکتاپ (WinExe با آیکون و مشخصات محصول `cyberpunk-rdna2`؛ اسکریپت WPF را با Windows PowerShell اجرا می‌کند).
- `CYBERPUNK-RDNA2-LAUNCHER.cmd` — اجرای جایگزین بدون exe.
- `cyberpunk-rdna2-launcher.ps1` — خود لانچر (WPF، رابط فارسی/انگلیسی، پس‌زمینهٔ متحرک شهر نئونی).
- `launcher/lang/en.json` و `launcher/lang/fa.json` — متن‌های رابط انگلیسی و فارسی.
- `launcher/assets/` — لوگوی نئونی V با نخل و خط آسمان شهر + نوشتهٔ `CYBERPUNK-RDNA2`، آیکون ico، بنر شهر نئونی، پلاک انتخاب نئونی و پس‌زمینهٔ شهری. این تصاویر در بیلد از روی نشان ارسالی بازسازی می‌شوند (`brand/make_launcher_assets.py`).
- تم F10 در `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` (مطابق `menu_theme.rs` و ساختار بستهٔ اصلی بوجدی؛ پوشهٔ قدیمی `mods\BogdyMunu` هم در صورت وجود پشتیبانی می‌شود) همراه با پوشهٔ `cyberpunk-rdna2\` (لوگو، بنر، پس‌زمینه، پلاک انتخاب).

## اجرای لانچر

`cyberpunk-rdna2-launcher.exe` (یا `CYBERPUNK-RDNA2-LAUNCHER.cmd`) را در پوشهٔ بسته اجرا کن. پنجرهٔ لانچر بدون کادر ویندوز، با فریم نئونی سرخابی/فیروزه‌ای، پس‌زمینهٔ متحرک شهر نئونی (اسکن‌لاین، ذرات نئون، درخشش نبض‌دار)، کنترل‌های دیجیتال `< مقدار >` و لوگوی `cyberpunk-rdna2` در هدر باز می‌شود. عنوان پنجره و آیکون آن `cyberpunk-rdna2` هستند.

- **زبان:** دکمه‌های `EN` و `FA` در بالای پنجره؛ کل رابط (برچسب‌ها، توضیح‌ها، وضعیت‌ها و پیام‌ها) فارسی یا انگلیسی می‌شود و انتخاب در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\config.json` ذخیره می‌شود. چیدمان فارسی راست‌به‌چپ است.
- **تشخیص پوشهٔ بازی:** لانچر ابتدا `config.json` خودش، `VICTORY_GAME_DIR`، `game-folder.txt` کنار بسته، `launcher\config.json` رسمی و مسیرهای رایج (درایوها، `Games`، Epic، Steam) را بررسی می‌کند و اولین پوشه‌ای را که `game_scarlett_master.exe` دارد انتخاب می‌کند. با دکمهٔ **تشخیص** دوباره جست‌وجو می‌شود و با **انتخاب پوشه** می‌توانی دستی انتخاب کنی. مسیر انتخاب‌شده فقط در `config.json` خود لانچر ذخیره می‌شود و به `game-folder.txt` یا مسیرهای موجود دست نمی‌زند.
- **فایل تنظیمات:** مسیر `%LOCALAPPDATA%\VIctoryBogdy\data\7952987A\settings.ini` (یا اولین `settings.ini` موجود در `data`) خوانده و ویرایش می‌شود. تمام کامنت‌ها، بخش‌ها و ردیف‌های دیگر حفظ می‌شوند؛ فقط ردیف‌های انتخاب‌شده تغییر می‌کنند و قبل از هر نوشتن یک بکاپ در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\backups\` ساخته می‌شود.
- **تب‌ها:** نوار بالای پنجره چهار بخش دارد: **Controls** (کنترل‌های Core 5)، **Benchmark** (بنچمارک کوتاه، پیشنهاد پریست، ذخیره/مقایسهٔ نتیجه‌ها)، **Recovery** (بکاپ/بازگردانی کامل، تشخیص کرش DXGI/DRED و گزارش خودکار، نسخهٔ سالم و رول‌بک یک‌کلیکی) و **Updates** (بررسی/دانلود از GitHub Releases با بررسی SHA-256). شرح کامل در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) آمده است.

## پریست‌های RX 6800 XT

سه دکمهٔ پریست، پروفایل کامل و هماهنگ با سه پریست RT هسته اعمال می‌کنند (بلافاصله در `settings.ini` با بکاپ ذخیره می‌شوند؛ بعد از آن می‌توانی تک‌تک ردیف‌ها را تغییر بدهی و **ذخیرهٔ تنظیمات** را بزنی):

| پریست | `ray_tracing` | `image_preset` | `upscaler` / نسخه | `upscaler_mode` | `frame_generation` / generator | HUDless | texture_detail | motion_blur | anisotropy |
|---|---|---|---|---|---|---|---|---|---|
| Xbox Series S | `series-s` | `clarity` | `fsr` / `4` | `balanced` | `2x` / `fsr` | `on` | `1 level down` | `off` | `16x` |
| PS5 | `ps5` | `highest` | `fsr` / `4` | `quality` | `2x` / `fsr` | `on` | `full` | `off` | `16x` |
| PS5 Pro | `ps5-pro` | `highest` | `fsr` / `4` | `ultra quality` | `2x` / `fsr` | `on` | `full` | `off` | `16x` |

- `series-s` / `ps5` / `ps5-pro` همان مقادیر Core 3 برای RT (BVH، refit، سایه‌ها، دِنویزر، VRAM و بودجهٔ فریم) را فعال می‌کنند؛ جزئیات در `RT-PRESETS.md`.
- `upscaler_sharpening` در هر سه پریست `0.2` است.
- Frame Generation روی RX 6800 XT با `frame_generator = fsr` از مسیر پایدار FSR 3.1 frame interpolation با pacer داخلی لایه استفاده می‌کند؛ `fsr_hudless = on` جلوی ghosting HUD را می‌گیرد. می‌توانی در کنترل‌های جدا `xess` یا `bogdy` را هم انتخاب کنی.

## کنترل‌های آپ‌اسکیل، FG و کیفیت

هر ردیف یک انتخاب‌گر دیجیتال `< مقدار >` دارد و مقدار فعلی `settings.ini` را نشان می‌دهد:

- **آپ‌اسکیل و فریم:** `upscaler` (`default`, `fsr`, `xess`)، `fsr_version` (`default`, `4`, `3.1`)، `upscaler_mode` (`native` تا `ultra performance`)، `upscaler_sharpening` (`off` تا `1`)، `frame_generation` (`off`, `2x`, `3x`, `4x`, `6x`)، `frame_generator` (`fsr`, `xess`, `bogdy`, `dlss`)، `fsr_hudless` (`default`, `on`, `off`).
- **ری‌تریسینگ و کیفیت:** `ray_tracing` (`off`, `lite`, `full`, `series-s`, `ps5`, `ps5-pro`)، `image_preset` (`off`, `clarity`, `clarity-trees`, `highest`)، `texture_detail` (`full`, `1 level down`, `2 levels down`)، `motion_blur` (`off`, `on`)، `anisotropy` (`2x` تا `16x`).
- مقدار `default` یعنی موتور همان مقدار پیش‌فرض خودش را استفاده کند. فقط ردیف‌های لانچر نوشته می‌شوند؛ بقیهٔ تنظیمات بازی دست‌نخورده می‌ماند.

## بکاپ، بازگردانی، آماده‌سازی کش و اجرا

- **بکاپ:** از `settings.ini` فعلی یک نسخه در پوشهٔ `backups` می‌سازد. با `<` و `>` می‌توانی بین بکاپ‌ها (جدیدترین اول) جابه‌جا شوی.
- **بازگردانی:** بکاپ انتخاب‌شده را روی `settings.ini` برمی‌گرداند و قبل از آن از وضعیت فعلی هم یک بکاپ ایمنی می‌گیرد؛ سپس کنترل‌های لانچر از فایل بازخوانی می‌شوند.
- **آماده‌سازی ایمن کش شیدر:** `scripts\PREPARE_AMD.ps1` را با همان محیط و مسیرهای رسمی (`GameDirectory` انتخاب‌شده) اجرا می‌کند؛ کش قبلی پاک نمی‌شود و فقط ورودی‌های جدید کنار آن ساخته می‌شوند. خروجی در گزارش لانچر و `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\logs\` ثبت می‌شود. اگر PowerShell 7 نصب نباشد، اسکریپت رسمی `START_DEPS_PS51.ps1` برای آماده‌سازی نسخهٔ پرتابل اجرا می‌شود.
- **اجرای بازی:** `scripts\PLAY_AMD.ps1 -GameDirectory "<پوشهٔ بازی>"` را اجرا می‌کند؛ بدون پاس‌دادن مسیر داده/کش سفارشی، پس همان مسیرهای موجود سیو، تنظیمات و کش استفاده می‌شوند. لانچر کمینه می‌شود و پس از پایان بازی وضعیت و کد خروج را نمایش می‌دهد. اگر بازی از قبل در حال اجرا باشد، دوباره اجرا نمی‌شود.
- در حین اجرای آماده‌سازی یا بازی، دکمه‌های تغییر تنظیمات غیرفعال می‌شوند تا تداخلی پیش نیاید؛ لانچر را می‌توان بست و بازی/آماده‌سازی در پروسهٔ خودش ادامه می‌دهد.

## تم منوی F10: `cyberpunk-rdna2`

تم کامل و پیش‌فرض منوی F10 (Bogdy Menu) با نام `cyberpunk-rdna2` در `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` نصب می‌شود و همهٔ گزینه‌ها و صفحات Bogdy Menu (تنظیمات، ظاهر، Theme Studio، Keybindings، Addons و...) را با همان تم نشان می‌دهد؛ هیچ گزینه‌ای پنهان یا حذف نشده است.

- **پالت:** زمینهٔ مشکی/بنفش تیره (`#08040F`, `#120820`)، سرخابی نئونی (`#FF2EA6`)، بنفش (`#A85CFF`)، صورتی گرم (`#FF6B9E`) و فیروزه‌ای (`#5CE8FF`).
- **شیشه‌ای و نئون:** پنل‌ها و کادر توضیحات با شفافیت و بلور تیره (`panel_top/panel_bottom`, `desc_color`, `menu_color`, `backdrop_color`)، حاشیه و glow نئونی دور منو، ردیف انتخاب‌شده با پلاک شیشه‌ای نئونی (`selection_image = cyberpunk-rdna2\select.png`)، سوییچ/اسلایدر/لیست/نشان‌ها/اسکرول‌بار/نوتیفیکیشن/جعبهٔ جست‌وجو با همان پالت.
- **لوگو و بنر:** `logo_image = cyberpunk-rdna2\logo.png` (نشان V نئونی با نخل و خط آسمان شهر و نوشتهٔ `CYBERPUNK-RDNA2`) و `banner_image = cyberpunk-rdna2\banner.jpg` (شهر نئونی با خورشید و نخل). `show_site = 0` تا برند قدیمی در بنر نباشد؛ `show_version = 1`.
- **انیمیشن:** باران نئونی روی صفحه (`particles = rain`, `particle_area = screen`, `particle_count = 56`, `animation_fps = 30`)، انیمیشن نرم انتخاب (`selection_speed = 0.12`)، fade باز شدن (`open_fade = 0.16`) و پشتیبانی GIF. اگر در F10 گزینهٔ Theme Animations خاموش باشد، Bogdy Menu انیمیشن‌ها را خودش خاموش می‌کند.
- **پیش‌فرض بودن:** بستهٔ Core 6 در `mods\BogdyMenu\settings.ini` مقدار `theme_file=cyberpunk-rdna2.ini` را تنظیم می‌کند (اگر فایل نبود آن را با همین ردیف می‌سازد؛ اگر تم قبلی `bogdy_neon_rosa.ini` یا `victory_deluxe.ini` یا خالی بود آن را تغییر می‌دهد) و از فایل قبلی بکاپ `settings.ini.bak-cyberpunk-rdna2` می‌گیرد. اگر بازیکن قبلاً تم دیگری انتخاب کرده باشد (`midnight_gold.ini` و...)، همان حفظ می‌شود. تم از داخل F10 → Settings → Appearance → Theme هم قابل انتخاب است. تم‌های دیگر مانند `victory_deluxe.ini` و `bogdy_neon_rosa.ini` دست‌نخورده می‌مانند.

## حفظ مسیرها، سیوها، کش و لایسنس

- لانچر فقط می‌خواند/می‌نویسد: `settings.ini` بازی (با بکاپ)، `config.json` خودش، بکاپ‌ها/گزارش‌ها/بنچمارک‌ها/نسخهٔ سالم/دانلودهای خودش در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\` (پوشه‌های `benchmarks`، `recovery`، `healthy`، `updates` در Core 6 اضافه شده‌اند)، و در صورت نیاز `theme_file` در `mods\BogdyMenu\settings.ini` (فقط اگر تم انتخابی هنوز پیش‌فرض قدیمی باشد، با بکاپ). بکاپ کامل/بازگردانی پوشه‌های `data` و کش و همچنین رول‌بک فایل‌های نسخه فقط با دکمه‌های صریح تب Recovery انجام می‌شوند و نسخهٔ قبلی را کنار می‌گذارند.
- مسیر نصب، پوشهٔ سیو، کش شیدر (`%LOCALAPPDATA%\VIctoryBogdy\bogdy-cache` یا مسیر ثبت‌شده)، `DataDirectory` و `CacheDirectory` در کارهای معمول لانچر تغییر نمی‌کنند و هیچ‌جا پاک نمی‌شوند؛ فقط در بازگردانی/رول‌بک انتخابی کاربر نسخهٔ فعلی به‌صورت پوشه/کپی `.before-restore-*` یا `pre-rollback-*` نگه داشته می‌شود.
- شناسه‌های فنی `BOGDY_*`، نام `victory-amd.exe`، `game_scarlett_master.exe`، اسکریپت‌های `scripts\*` و لایسنس‌های موتور/افکت‌ها تغییر نکرده‌اند.
- اگر خطایی در اجرای لانچر رخ دهد، در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\launcher.log` و پنجرهٔ خطا ثبت می‌شود؛ نسخهٔ `.cmd` هم به‌عنوان جایگزین در بسته است.

## تست و محدودیت

- تست خودکار `-SelfTest` در CI روی Windows PowerShell 5.1 اجرا می‌شود: تطابق کامل کلیدهای فارسی/انگلیسی، وجود تم و تصاویر، خواندن/نوشتن/بکاپ/بازگردانی `settings.ini` با حفظ کامنت‌ها، اعتبار پریست‌ها و تنظیم پیش‌فرض تم بدون بازنویسی تم انتخابی کاربر؛ در Core 6 علاوه بر این: آمار بنچمارک از CSV فریم ساختگی (میانگین، ۱٪ لاو، سهم FG، فیلتر دنیای بازی، پنجرهٔ مدت)، آستانه‌های پیشنهاد پریست، ذخیره/خواندن نتیجه‌ها، مقایسهٔ تگ انتشار و `release-info.json`، تشخیص کرش/DRED و ساخت گزارش txt/json، ساخت و بازگردانی ZIP بکاپ کامل با حفظ تنظیمات و کش، و ساخت نسخهٔ سالم/رول‌بک با حفظ فایل‌های نامرتبط.
- بیلد CI اسکریپت را با `csc.exe` (.NET Framework 4.x) به `cyberpunk-rdna2-launcher.exe` با آیکون و اطلاعات محصول کامپایل می‌کند و در بستهٔ ZIP قرار می‌دهد؛ `release-info.json` و آرشیو سورس موتور هم در انتشار Core 6 قرار می‌گیرند.
- چون RX 6800 XT/ویندوز واقعی در محیط ساخت در دسترس نیست، ظاهر نهایی پنجره، تب‌های جدید، انیمیشن‌ها، نمایش تم F10، اجرای واقعی بنچمارک و مقادیر سنسورها، و دانلود واقعی از GitHub Releases روی سخت‌افزار واقعی تست نشده‌اند؛ ساختار WPF/XAML، منطق با SelfTest و بیلد ویندوزی اعتبارسنجی می‌شوند.
