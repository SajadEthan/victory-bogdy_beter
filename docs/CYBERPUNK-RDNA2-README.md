# cyberpunk-rdna2 — Core 12: سایه‌های اولترا، RT قابل‌مشاهده، حافظهٔ کمتر و کاهش ghosting فریم‌جنریشن (بر پایهٔ VIctory Bogdy 3.1.1 Deluxe)

این بیلد هستهٔ پایدار RDNA 2، اصلاحات شیشه/درختان، سه پریست Ray Tracing برای **RX 6800 XT**، اصلاحات/بهینه‌سازی FSR 4.1.2 و Frame Generation، تم و برند cyberpunk-rdna2، لانچر دسکتاپ ویندوزی با تم کامل و پیش‌فرض منوی F10، مرکز بنچمارک/بازیابی/به‌روزرسانی، برچسب صحنه و اجرای خودکار ۳ بار بنچمارک، نصب خودکار به‌روزرسانی با بازگشت پیش از به‌روزرسانی، بکاپ خودکار زمان‌بندی‌شده با نگهداری ۵ بکاپ آخر، پروفایل کیفیت تصویری RDNA 2 (ارتقایافته در Core 12)، پوشش کامل تنظیمات گرافیکی/کیفیت در لانچر، دانلود فایل‌های انتشار از داخل لانچر و لانچر مستقل را ارائه می‌دهد.

## تغییرات این بیلد (Core 12)

- **سایه‌های دقیق‌تر و واضح‌تر:** سایه‌های raster به اولترا رسیدند — `directional_shadow_quality`، `local_shadow_quality`، `shadow_soft_shadows`، `shadow_grass_shadows`، `directional_screen_space_shadow_quality`، `world_height_shadow_quality` و `alpha_transmission` = ultra (3) — همراه `shadow_alpha_shadow_quality = ultra` و روشن‌بودن `shadow_alpha_tinted_shadows / shadow_long_shadows / shadow_particle_shadows`. سیلوئت برگ، حصار و سایه‌های تماس دقیق‌تر می‌شوند.
- **نورپردازی، چهره و تکسچر کاراکتر:** `lighting_quality = ultra`، `subsurface_scatter_quality = ultra`، `reflection_quality = high` (فقط در شروع/اعمال تنظیمات ست می‌شود)، `particle_quality = high`، `decal_quality = ultra`، `tessellation = high`، `fur_display_quality`/`deepsurface_quality`/`hair_simulation_quality` = high؛ سقف تکسچر افراد/پراپ‌ها/اسلحه/خودرو = ultra با `vehicle_hd_count = 4` و `vehicle_lod_bias = 0.5`.
- **بافت‌های دوردست و استریم:** `tex_lod_scale_global = 1.5`، `tex_lod_scale_buildings = 2`، `tex_lod_scale_lod = 2`، `tex_lod_scale_hd = 1.5`، `tex_lod_scale_objects = 1.5`، `texture_streaming_quality = ultra`، `max_tex_upgrades_per_frame = 20`، `imposter_quality = ultra`، `tree_quality = ultra`، `pom_quality = ultra`.
- **کاهش ghosting فریم‌جنریشن در حال حرکت (رانندگی):** پروفایل RDNA 2 حالا `motion_blur = off` و `vrs_enabled = off` (سایه‌زنی با نرخ کامل) را می‌نویسد و `async_compute_enabled`/`transfer_queues_enabled` را روشن می‌کند؛ `BOGDY_FSR_HUDLESS`، `BOGDY_UPSCALER_PAUSE_RESET`، `BOGDY_FG_POOL_TRIM` و کپی‌های MV دقیق از Core 4 همچنان پیش‌فرض روشن‌اند. محدودیت: خود درون‌یابی FSR 3.1 داخل DLL رانتایم AMD است؛ گزارش upstream issue #250 (کشیدگی ماشین در رانندگی سریع) کم می‌شود ولی از داخل این لایه کاملاً حذف نمی‌شود. اگر لازم بود `frame_generation = off` را A/B کن.
- **مصرف کمتر VRAM:** وقتی `vram_target` نوشته نشده باشد، پروفایل کیفیت هدف ۸۵٪ (به‌جای ۸۸٪) را از مدیر حافظهٔ کارت می‌خواهد و پریست‌های RT هدف‌های ۷۵٪/۸۰٪/۸۵٪ و استخر موقعیت مثلث‌های ۲۵۶/۳۸۴/۵۱۲ MiB دارند (ps5 از ۵۱۲ به ۳۸۴ و ps5-pro از ۱۰۲۴ به ۵۱۲ کم شد). سایه‌های RT قابل‌مشاهده شدند: `rt_directional_shadows` در هر سه پریست روشن، `rt_local_shadows` در ps5/ps5-pro روشن، و `rt_dynamic_shadows`/`rt_lod_light_shadows` روی هر سه روشن.
- **باریِر ساخت BVH:** `BOGDY_RT_BUILD_STAGE_BARRIER` وقتی پریست RX 6800 XT فعال است پیش‌فرض روشن است (`=0` خاموش می‌کند).
- **آماده‌سازی نیتیو شیدرها قبل از اجرای بازی (auto-prepare):** هر بار که بازی شروع می‌شود، اگر کش شیدر با تنظیمات/نسخهٔ فعلی هم‌خوان نباشد، خود موتور بازی اول حالت prepare خودش را اجرا می‌کند (`victory-amd.exe prepare` با همان محیط، کش و سوییچ‌های همان اجرا) تا همهٔ ترجمه‌ها و پایپ‌لاین‌های شیدر قبل از شروع بازی آماده شوند — همان کاری که بازی‌ها قبل از شروع انجام می‌دهند — تا در بازی کارت گرافیک درگیر ساخت پایپ‌لاین نباشد. اجراهای بعدی تا وقتی موتور/تنظیمات عوض نشده این مرحله را رد می‌کنند (`auto-prepare.json` در پوشهٔ کش؛ آماده‌سازی دستی هم همین نشانگر را می‌نویسد). خطوط `Shaders:` در کنسول/لاگ و وضعیت لانچر نمایش داده می‌شوند؛ لانچر تا شروع پروسهٔ بازی نمایان می‌ماند و بعد کمینه می‌شود. برای خاموش‌کردن: `VICTORY_AUTO_PREPARE=0` یا `PLAY_AMD.ps1 -SkipPreparation`. اگر آماده‌سازی خطا بدهد، بازی با این حال شروع می‌شود و کش قبلی پاک نمی‌شود.
- **گرید رنگ زندهٔ بازی (ردیف `color_grade` در F10، `BOGDY_COLOR_GRADE`):** یک گرید رنگ واقعی روی تصویر نهایی — تراز سفیدی (دمای رنگ)، وایبرنس، اشباع و کنتراست حول خاکستری میانی — که در نور خطی داخل شیدر present موتور (`bogdy-gpu` فایل `planes.rs`، همان مسیر رسم صفحهٔ صحنه که افست نوردهی استفاده می‌کند) اعمال می‌شود. `off` (پیش‌فرض) رنگ خود بازی را نگه می‌دارد و پریست‌های `vivid`، `neon`، `cinematic`، `cool` و `warm` ظاهرهای آماده‌اند (نئون: اشباع/وایبرنس قوی برای شهر شبانه؛ سینمایی: کنتراست فیلمی با هایلایت گرم؛ سرد/گرم: خنک‌تر و تیزتر یا گرمِ غروب). بدون ری‌استارت درجا اعمال می‌شود، در صفحهٔ Image منوی F10، در `settings.ini` (کلید `color_grade`) و در ستون Quality لانچر هست؛ روی اورلی‌های منو/پنل اعمال نمی‌شود.
- **لانچر C# WPF (بدون پاورشل در زمان اجرا):** کل لانچر حالا یک برنامهٔ کامپایل‌شدهٔ C# WPF (روی .NET Framework 4.x، ساخته‌شده با `csc.exe` توسط `tools/build-launcher.ps1`) است؛ `cyberpunk-rdna2-launcher.exe` خودِ لانچر است و دیگر Windows PowerShell یا `cyberpunk-rdna2-launcher.ps1` را برای رابط کاربری اجرا نمی‌کند. چیدمان در `cyberpunk-rdna2-launcher.xaml`، متن‌ها در `launcher/lang/{en,fa}.json` و تصاویر در `launcher/assets` می‌مانند. همهٔ تب‌ها (Controls، Advanced، Benchmark، Recovery، Updates)، پریست‌ها، ذخیره/بکاپ/بازگردانی تنظیمات، آماده‌سازی و اجرای بازی، بکاپ خودکار، گزارش کرش، نسخهٔ سالم/رول‌بک و نصب‌کنندهٔ به‌روزرسانی به همان برنامهٔ کامپایل‌شده منتقل شده‌اند و تست خودکار داخلی `--selftest` جای تست قبلی پاورشل را گرفته است.
- **لانچر Core 12:** نسخه/برچسب Core 12 (اسمبلی 12.0.0.0، برند CORE 12) و ردیف‌های تنظیمات جدید پروفایل (نورپردازی، GI، بازتاب، ذرات، تسلیشن، خز، سطوح عمیق، مو، تکسچر اسلحه/خودرو، فاصلهٔ بافت‌ها، VRS، async compute، صف‌های انتقال) با ترجمهٔ کامل فارسی/انگلیسی؛ همهٔ اصلاحات راه‌اندازی و امکانات Core 11 حفظ شده‌اند.
- **انتشار کامل:** بستهٔ نصب Core 12 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core12.zip`)، لانچر مستقل (`cyberpunk-rdna2-launcher-standalone-core12.zip`)، `SHA256SUMS.txt` (شامل هر سه ZIP و `victory-amd.exe`) و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. راهنمای تب‌ها در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) و [LAUNCHER.md](LAUNCHER.md) است.

## تغییرات Core 11 (پوشش تنظیمات لانچر، لانچر مستقل و دانلود فایل‌ها — حفظ‌شده)

- **پوشش کامل تنظیمات در لانچر:** ردیف `rdna2_quality` (`default`/`auto`/`on`/`off`) و همهٔ ردیف‌های پروفایل Core 10 (سایه‌ها شامل کیفیت سایهٔ شفاف/برگی، چهره‌ها و پراکندگی زیرسطحی، آب/SSR/ابعاد بازتاب، فاصلهٔ بافت ساختمان و مدل‌های دوردست، استریم بافت، ایمپوستر/درخت/پارالاکس) به‌همراه `fsr_fg_generated`، `fg_own_multi` و `antilag2` اضافه شدند. تنظیمات ویدیویی/گرافیکی رایج هم در دسترس‌اند: `texture_preset`، `resolution`، `display_mode`، `hdr`، `vsync`، `frame_rate`، `fps_mode`، `exposure`، `vram_target`، `mip_bias`، `mip_bias_static`، `first_person`. ستون‌های آپ‌اسکیل و کیفیت اسکرول‌پذیرند و برچسب/توضیح همهٔ ردیف‌ها فارسی و انگلیسی است.
- **دانلود فایل‌های انتشار در تب Updates:** پس از **Check GitHub Releases** فهرست فایل‌های انتشار (بستهٔ کامل، آرشیو سورس، لانچر مستقل و `SHA256SUMS.txt`) نمایش داده می‌شود و هر کدام دکمهٔ دانلود جداگانه با بررسی SHA-256 دارد. فایل‌ها در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\updates\` ذخیره می‌شوند و وضعیت نصب بسته از بقیهٔ دانلودها جداست.
- **نصب روی لانچر خالی (bootstrap):** دکمهٔ **Install update** حالا بستهٔ کامل Core 11 را روی پوشه‌ای که فقط لانچر دارد هم نصب می‌کند؛ اگر فایل نسخه‌ای قبلی نباشد کپی pre-update خالی ساخته می‌شود و نسخهٔ سالم قبلی ثبت نمی‌شود. یعنی می‌توانی فقط لانچر را دانلود کنی و بستهٔ کامل را از داخل خود لانچر بگیری و نصب کنی.
- **انتشار لانچر مستقل:** فایل `cyberpunk-rdna2-launcher-standalone-core11.zip` فقط شامل `cyberpunk-rdna2-launcher.exe`، `cyberpunk-rdna2-launcher.ps1`، `CYBERPUNK-RDNA2-LAUNCHER.cmd`، پوشه‌های `launcher\lang`، `launcher\assets`، `launcher\theme` و `release-info.json` است. این فایل هم در انتشار اصلی Core 11 و هم در انتشار جداگانهٔ `cyberpunk-rdna2-launcher-standalone` (فقط همین فایل) روی GitHub قرار می‌گیرد.
- **انتشار کامل:** بستهٔ نصب Core 11 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core11.zip`)، لانچر مستقل (`cyberpunk-rdna2-launcher-standalone-core11.zip`)، `SHA256SUMS.txt` (شامل هر سه ZIP و `victory-amd.exe`) و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. پوشش Core 10 در بخش بعدی و راهنمای تب‌ها در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) و [LAUNCHER.md](LAUNCHER.md) است.

## تغییرات Core 10 (پروفایل کیفیت RDNA 2 و بازبینی FSR/FG — حفظ‌شده)

- **پروفایل RDNA 2 Visual Quality (ردیف `rdna2_quality`):** مقدارها `auto` (پیش‌فرض؛ روشن روی RX 6000 با ۱۲ گیگابایت حافظهٔ اختصاصی یا بیشتر، شامل RX 6800 XT 16 GB)، `on` و `off`. فقط فیلدهای `default` را بالا می‌برد، هیچ‌چیز را کم نمی‌کند، ردیف‌های نوشته‌شدهٔ بازیکن و ردیف‌های FPS mode را رها می‌کند و به آپ‌اسکیلر/رزولوشن/فریم‌جنریشن و سایه‌های RT دست نمی‌زند. برای یک اجرا: `set VICTORY_FORCE_RDNA2_QUALITY=off` یا در `settings.ini` مقدار `rdna2_quality = off`.
- **سایه‌ها (شامل سیلوئت برگ درخت):** `shadow_alpha_shadow_quality = ultra`، `directional_shadow_quality = high`، `local_shadow_quality = high`، `shadow_soft_shadows / shadow_grass_shadows / directional_screen_space_shadow_quality / world_height_shadow_quality = high`، `shadow_long_shadows / shadow_particle_shadows / shadow_alpha_tinted_shadows = on`، `alpha_transmission = high`. سایه‌های RT بالای `low` و سایهٔ خورشیدی `ultra` (تا ۲۵۶ مگابایت اضافه و تست‌نشده) عمداً کنار گذاشته شدند.
- **چهره‌ها و کاراکترها:** `ped_max_texture_quality = ultra`، `ped_prop_max_texture_quality = high`، `subsurface_scatter_quality = high`، `decal_quality = high`.
- **آب:** `water_quality / water_lighting_quality / water_simulation_quality / water_surface_wave_sim_quality / water_tessellation_quality = high`، `water_reflection_ssr = on`، `water_reflection_res_x = 1024`، `water_reflection_res_y = 512`.
- **ساختمان‌ها و استریم بافت:** `tex_lod_scale_buildings = 1.5`، `tex_lod_scale_lod = 1.5`، `texture_streaming_quality = high`، `max_tex_upgrades_per_frame = 10`، `imposter_quality = ultra`، `tree_quality = high`، `pom_quality = high`؛ ردیف‌های پرهزینهٔ CPU مثل `lod_scale`، `grass_lod`، `small_cull_threshold`، جمعیت و ترافیک دست‌نخورده‌اند.
- **بازبینی دوبارهٔ FSR/FG:** همهٔ اصلاحات Core 2/4 (fit ورودی FSR 4، ماسک‌های FSR 4، HUDless پیش‌فرض، reset تاریخچه پس از توقف، reset context تازهٔ FG، کپی‌های MV به اندازهٔ ناحیهٔ مصرفی، descriptionهای fit شده، اعتبارسنجی `unfit_vectors`، trim استخر/رینگ و لاگ مسیر FSR 3.1) در سورس بررسی شدند؛ باگ قطعی جدیدی که تغییر پرریسک لازم داشته باشد پیدا نشد و پروفایل جدید ردیف‌های FSR/FG را تغییر نمی‌دهد. جزئیات کامل، جدول نگاشت ایده‌ها از Cyberpunk 2077 و Modern Warfare و محدودیت‌های اندازه‌گیری در [QUALITY-RDNA2.md](QUALITY-RDNA2.md) است.

## تغییرات Core 9 (بکاپ خودکار زمان‌بندی‌شده با نگهداری محدود — حفظ‌شده)

- **بخش Automatic backup در تب Recovery:** بازهٔ زمانی بین **۱ / ۳ / ۷ روز** (پیش‌فرض ۳ روز) با انتخاب‌گر `< >` انتخاب می‌شود و در `config.json` لانچر با کلید `autoBackupDays` ذخیره می‌شود.
- **اجرای خودکار:** در شروع لانچر یا پایان اجرای بازی (Run game)، اگر هنوز بکاپ خودکاری نباشد یا بیش از بازهٔ انتخابی از آخرین بکاپ خودکار گذشته باشد، بکاپ کامل ZIP (سیوها/تنظیمات و کش شیدر) با نام `recovery-auto-<زمان>.zip` در `recovery\backups` ساخته می‌شود.
- **نگهداری محدود:** فقط ۵ بکاپ خودکار آخر نگه داشته می‌شود و بکاپ‌های خودکار قدیمی‌تر حذف می‌شوند؛ بکاپ‌های دستی (`recovery-*.zip`) هرگز حذف نمی‌شوند.
- **نمایش وضعیت:** تب Recovery بازهٔ انتخابی، آخرین زمان بکاپ خودکار (یا «هنوز انجام نشده») و تعداد بکاپ‌های خودکار نگه‌داشته‌شده از ۵ را نمایش می‌دهد.
- **انتشار کامل:** بستهٔ نصب Core 9 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core9.zip`)، `SHA256SUMS.txt` و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. راهنمای کامل در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است.

## تغییرات Core 8 (نصب خودکار به‌روزرسانی با بازگشت پیش از به‌روزرسانی — حفظ‌شده)

- **دکمهٔ Install update در تب Updates:** پس از دانلود و تأیید موفق SHA-256 فعال می‌شود و بستهٔ ZIP را در staging امن (زیر `updates\staging`) باز می‌کند؛ مسیرهای ناامن ZIP رد می‌شوند و وجود فایل‌های نسخه (`victory-amd.exe`، لانچر و `release-info.json`/`build-info.json`) و تطابق تگ انتشار بررسی می‌شود.
- **کپی pre-update و به‌روزرسانی نسخهٔ سالم:** پیش از جایگزینی، از فایل‌های نسخهٔ فعلی در `recovery\pre-update-<زمان>` کپی گرفته می‌شود و نسخهٔ سالم (`healthy`) به‌روز می‌شود (نسخهٔ سالم قبلی در `recovery\healthy-old-*` می‌ماند).
- **جایگزینی فقط فایل‌های نسخه:** موتور، `build-info.json`/`release-info.json`، پوشه‌های شیدر، `scripts`، فایل‌ها و پوشهٔ لانچر و فایل‌های تم F10 جایگزین و فایل‌به‌فایل با SHA-256 تأیید می‌شوند؛ سیوها، `settings.ini`، کش شیدر و مادهای نامرتبط دست نمی‌خورند.
- **بازگشت خودکار و بارگذاری مجدد:** اگر کپی یا تأیید فایل خطا بدهد، همهٔ موارد جایگزین‌شده از کپی pre-update برگردانده می‌شوند (و فایل‌های تازه حذف می‌شوند) و خطا نمایش داده می‌شود؛ پس از موفقیت، لانچر دوباره بارگذاری (اجرای نمونهٔ جدید و بستن پنجرهٔ قبلی) می‌شود.
- **انتشار کامل:** بستهٔ نصب Core 8 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core8.zip`)، `SHA256SUMS.txt` و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. راهنمای کامل در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است.

## تغییرات Core 7 (برچسب صحنه و بنچمارک چند اجرایی — حفظ‌شده)

- **برچسب صحنه/مسیر در بنچمارک:** در تب Benchmark برچسب صحنه بین **خیابان شهر** (`city`)، **رانندگی** (`driving`) و **داخل ساختمان** (`interior`) انتخاب می‌شود و هر نتیجهٔ ذخیره‌شده فیلد `scene` را همراه دارد؛ نتیجه‌های قدیمی‌تر بدون برچسب، «بدون برچسب» در نظر گرفته می‌شوند.
- **اجرای خودکار ۳ بار پشت‌سرهم:** انتخابگر حالت اجرا بین **یک اجرا** و **۳ اجرای خودکار** با همان مدت، صحنه و تنظیمات جابه‌جا می‌شود. بین اجراها لانچر بازی را می‌بندد و اجرای بعدی را با `BOGDY_FRAME_CSV` جدید خودکار شروع می‌کند؛ اگر اجرایی ناقص بماند زنجیره متوقف و دلیل نمایش داده می‌شود.
- **خلاصهٔ چند اجرا:** پس از پایان ۳ اجرا، خلاصه شامل میانگین FPS، میانگین ۱٪ لاو، بدترین ۱٪ لاو، اوج VRAM/دما، اختلاف میانگین FPS بین اجراها و **امتیاز یکنواختی** (۰ تا ۱۰۰) نمایش داده و در فهرست `batches` فایل `benchmarks\results.json` ذخیره می‌شود.
- **مقایسهٔ A/B هم‌صحنه:** انتخابگرهای A/B نتیجه‌های هم‌برچسب را پیشنهاد می‌دهند و اگر برچسب صحنهٔ دو نتیجه متفاوت باشد، بالای مقایسه هشدار نمایش داده می‌شود.
- **انتشار کامل:** بستهٔ نصب Core 7 همراه `release-info.json`، آرشیو کامل سورس موتور پچ‌شده (`cyberpunk-rdna2-source-v3.1.1-core7.zip`)، `SHA256SUMS.txt` و مستندات کامل در GitHub Releases و مخزن پروژه منتشر می‌شود. راهنمای کامل در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است.

## تغییرات Core 6 (مرکز بنچمارک، بازیابی و به‌روزرسانی — حفظ‌شده)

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

1. فایل `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core12.zip` را در یک پوشهٔ جدید استخراج کن.
2. `cyberpunk-rdna2-launcher.exe` (یا `CYBERPUNK-RDNA2-LAUNCHER.cmd`) را اجرا کن؛ از داخل لانچر می‌توانی پوشهٔ بازی را تشخیص بدهی، پریست/تنظیمات را ذخیره کنی، کش شیدر را آماده کنی، بازی را اجرا کنی، در تب **Benchmark** با برچسب صحنه و حالت یک یا ۳ اجرای خودکار بنچمارک بگیری و پریست پیشنهادی را اعمال کنی، در تب **Recovery** بکاپ کامل/نسخهٔ سالم بگیر یا کرش را بررسی کنی و در تب **Updates** به‌روزرسانی را از GitHub Releases بررسی/دانلود (بسته، سورس، لانچر مستقل و SHA256SUMS) و با **Install update** نصب کنی. اجرای مستقیم با `RUN-CYBERPUNK-RDNA2.cmd`، `PLAY.cmd` یا `PLAY-RT-*.cmd` هم مثل قبل کار می‌کند.
3. بازی و سیوها از مسیرهای قبلی `%LOCALAPPDATA%\VIctoryBogdy\data\7952987A\` خوانده می‌شوند و کش قبلی دست‌نخورده می‌ماند. اگر مسیر بازی را قبلاً در launcher ثبت کرده‌ای، همان استفاده می‌شود.

### روش ۲: به‌روزرسانی در همان پوشهٔ نصب

برای به‌روزرسانی Core 11 به Core 12، بستهٔ جدید را در همان پوشه استخراج کن (یا فایل‌های زیر را جایگزین کن):

- `victory-amd.exe`
- `build-info.json`
- `release-info.json` (برای تشخیص نسخه در مرکز به‌روزرسانی)
- پوشه‌های `shader-replace` و `shader-replace-amd`
- `cyberpunk-rdna2-launcher.exe`، `cyberpunk-rdna2-launcher.ps1`، `CYBERPUNK-RDNA2-LAUNCHER.cmd` و پوشهٔ `launcher\`
- `mods\BogdyMenu\themes\cyberpunk-rdna2.ini` و پوشهٔ `mods\BogdyMenu\themes\cyberpunk-rdna2\`
- مستندات جدید از جمله `QUALITY-RDNA2.md` و `BENCHMARK-RECOVERY-UPDATES.md`

قبل از جایگزینی از موارد بالا نسخهٔ قبلی را کنار بگذار (یا از دکمهٔ **Save healthy snapshot** در تب Recovery لانچر Core 11/12 استفاده کن). پوشه‌های `mods` (جز تم جدید؛ `settings.ini` و تم انتخاب‌شدهٔ قبلی دست‌نخورده می‌مانند)، `fsr`، `xess`، `D3D12`، `scripts`، `licenses`، سیوها و کش شیدر نیازی به تغییر ندارند. نتیجه‌های بنچمارک و خلاصه‌های چند اجرا در `%LOCALAPPDATA%\VIctoryBogdy\cyberpunk-rdna2-launcher\benchmarks\` دست‌نخورده می‌مانند.

### روش ۳: لانچر مستقل (Core 12 — فقط لانچر، بقیه از داخل لانچر)

1. از صفحهٔ انتشارهای GitHub فایل `cyberpunk-rdna2-launcher-standalone-core12.zip` را از انتشار `cyberpunk-rdna2-launcher-standalone` (یا از دارایی‌های انتشار Core 12) دانلود و در هر پوشه‌ای استخراج کن.
2. `cyberpunk-rdna2-launcher.exe` (یا `CYBERPUNK-RDNA2-LAUNCHER.cmd`) را اجرا کن؛ در تب **Updates** دکمهٔ **Check GitHub Releases** را بزن، بستهٔ کامل `cyberpunk-rdna2-v3.1.1-windows-x64-x86-64-v3-core12.zip` (و در صورت نیاز سورس/لانچر/`SHA256SUMS.txt`) را دانلود کن و پس از تأیید SHA-256 دکمهٔ **Install update** را بزن تا فایل‌های نسخه کنار لانچر نصب شوند. برای بازی به فایل‌های کامل بسته (از جمله `scripts`، `mods`، `victory-amd.exe` و DLLها) نیاز است؛ لانچر مستقل فقط برای شروع، تنظیم `settings.ini`، بررسی/دانلود فایل‌ها و نصب بسته روی همان پوشه است.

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
| `rdna2_quality` (سوییچ `BOGDY_RDNA2_QUALITY` / `VICTORY_FORCE_RDNA2_QUALITY`) | `auto` | پروفایل کیفیت RDNA 2 (سایه‌های اولترا، نورپردازی/چهره/تکسچر، استریم، motion blur/VRS خاموش، هدف حافظهٔ ۸۵٪) روی RX 6000 با ۱۲ GiB+؛ `off` خاموش، `on` اجباری روی AMD. |
| `BOGDY_RT_BUILD_STAGE_BARRIER` | روشن با پریست RX 6800 XT | باریِر بهبودیافتهٔ پس از ساخت BVH؛ `0`/`off` خاموش. |
| `motion_blur` / `vrs_enabled` | `off` در پروفایل | خاموش‌کردن موشن بلر و VRS برای کاهش ghosting در رانندگی؛ مقدار `on` در `settings.ini` بر پروفایل اولویت دارد. |
| `BOGDY_PERF_OVERLAY` | خاموش | F9؛ `1`/`full` پنل کامل، `mini` پنل کوچک. |
| `VICTORY_AUTO_PREPARE` (یا `PLAY_AMD.ps1 -SkipPreparation`) | `on` | آماده‌سازی نیتیو کامل شیدرها (`victory-amd.exe prepare`) قبل از شروع بازی وقتی کش با نسخه/تنظیمات فعلی هم‌خوان نیست؛ `0`/`off`/`false`/`no` خاموشش می‌کند. نشانگر: `auto-prepare.json` در پوشهٔ کش شیدر. |

## نکته‌ها

- **لانچر، بنچمارک و بازیابی:** راهنمای کامل لانچر، جدول پریست‌ها، مسیر بکاپ‌ها و تم پیش‌فرض `cyberpunk-rdna2` در [LAUNCHER.md](LAUNCHER.md) و راهنمای تب‌های بنچمارک/بازیابی/به‌روزرسانی، برچسب صحنه و اجرای چندگانه، منابع سنسورها، آستانه‌های پیشنهاد پریست و محدودیت‌ها در [BENCHMARK-RECOVERY-UPDATES.md](BENCHMARK-RECOVERY-UPDATES.md) است. لانچر فقط `settings.ini` بازی را با بکاپ ویرایش می‌کند و کش/سیو/مسیرها را تغییر نمی‌دهد؛ بکاپ کامل/بازگردانی/رول‌بک فقط با دکمه‌های صریح تب Recovery انجام می‌شوند.
- **دربارهٔ اندازه‌گیری:** هیچ RX 6800 XT فیزیکی/ویندوز واقعی در محیط ساخت در دسترس نبود؛ بنابراین FPS و VRAM واقعی، بهبود بصری پروفایل RDNA 2 (سایهٔ برگ، چهره، آب، ساختمان) و مقادیر دما/مصرف برق بنچمارک هنوز روی سخت‌افزار اندازه‌گیری نشده‌اند و ممکن است برخی سنسورها روی برخی سیستم‌ها `N/A` باشند. جدول‌های «برآورد» در `RT-PRESETS.md`، `FSR-FG-RDNA2.md` و `QUALITY-RDNA2.md` شفاف برچسب‌گذاری شده‌اند. تست‌های واحد، SelfTest لانچر (شامل تست‌های جدید بنچمارک/کرش/بکاپ/رول‌بک/به‌روزرسانی) و بیلد ویندوزی CI اجرا می‌شوند.
- پریست‌های RT فقط با انتخاب صریح `series-s` / `ps5` / `ps5-pro` فعال می‌شوند؛ `ray_tracing = full` دقیقاً همان رفتار قبلی را دارد.
- Frame Generation روی RX 6800 XT از مسیر FSR 3.1 frame interpolation استفاده می‌کند، چون FSR 4 FG بومی فقط روی RX 9000 است؛ این مسیر در لاگ و `FSR-FG-RDNA2.md` مستند شده و `BOGDY_FSR_FG_PROXY=0` (pacer لایه) مسیر پایدار آن است.
- لوگوی این بیلد بر اساس تصویر ارسالی کاربر به‌صورت گرافیک نئونی بازسازی شده است. اگر PNG اصلی را داخل پروژه بگذاری، همان را می‌توان جایگزین کرد.
- گزارش کامل تست‌ها در `TEST-REPORT.md` است.
