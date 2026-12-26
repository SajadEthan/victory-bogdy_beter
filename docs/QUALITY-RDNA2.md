# کیفیت تصویری RDNA 2 و بازبینی FSR/Frame Generation — cyberpunk-rdna2 Core 10

این سند پروفایل **RDNA 2 Visual Quality** (ردیف `rdna2_quality` در `settings.ini` و F10) و نتیجهٔ بازبینی دوبارهٔ مسیر **FSR 4.1.2 / AMD FSR Frame Generation** را برای **AMD Radeon RX 6800 XT 16 GB (RDNA 2)** توضیح می‌دهد. این تغییرات در **Core 10** اضافه شده‌اند.

> **محدودیت اندازه‌گیری:** در محیط ساخت این بیلد کارت RX 6800 XT فیزیکی/ویندوز برای اجرای بازی در دسترس نیست. بنابراین بهبودهای بصری از روی تنظیمات واقعی موتور و اصول تنظیمات بازی‌های مدرن (Cyberpunk 2077 و Call of Duty: Modern Warfare) انتخاب شده‌اند، اما بهبود و هزینهٔ FPS آن‌ها روی سخت‌افزار واقعی **اندازه‌گیری نشده** است. همهٔ تغییرها فقط «بالا بردن» (raise-only) مقادیر پیش‌فرضِ نوشته‌نشده‌اند و با یک سوییچ قابل خاموش‌کردن‌اند.

## ۱) پروفایل RDNA 2 Visual Quality

### رفتار

- ردیف جدید `rdna2_quality` در بخش `[picture]` فایل `settings.ini` و در منوی F10 (و اسکیمای تنظیمات):
  - `auto` (پیش‌فرض): روی کارت‌های AMD Radeon RX 6000 (RDNA 2) با دست‌کم **۱۲ گیگابایت** حافظهٔ اختصاصی (RX 6800 XT 16 GB) روشن می‌شود.
  - `on`: روی هر کارت AMD به‌صورت اجباری روشن می‌شود.
  - `off`: خاموش؛ مقادیر خود بازی باقی می‌ماند.
- پروفایل در اولین `frame_settings_mgr_apply` (همان نقطه‌ای که پریست PS5 و highest اعمال می‌شوند) فقط فیلدهایی را که در `settings.ini` مقدار `default` دارند و بازیکن آن‌ها را شخصاً ست نکرده **بالا می‌برد**؛ هیچ فیلدی را کم نمی‌کند، به `upscaler`، رزولوشن، `frame_generation`، `frame_generator`، `upscaler_mode`، `texture_detail`، سایه‌های Ray Tracing، `reflection_quality` و `mirror_quality` دست نمی‌زند و در حالت `fps_mode` روشن، ردیف‌های مخصوص FPS mode را رها می‌کند.
- در لاگ موتور در صورت اعمال، خط `rdna2_quality: RDNA 2 visual quality fields raised (rdna2_quality row)` و در `settings in force at the first apply` مقادیر جدید دیده می‌شود.
- تغییر در `settings.ini`، F10 یا لانچر ممکن است؛ برای خاموش‌کردن فقط برای یک اجرا:
  ```cmd
  set VICTORY_FORCE_RDNA2_QUALITY=off
  CALL PLAY.cmd
  ```
  یا در `settings.ini`:
  ```ini
  [picture]
  rdna2_quality = off
  ```
- هیچ فایلی از کش شیدر، سیوها، `settings.ini` (به‌جز تغییر دستی خودت)، مسیر نصب یا نام `victory-amd.exe` عوض نمی‌شود. این پروفایل فقط فیلدهای بلوک تنظیمات عنوان را در زمان اجرا پر می‌کند؛ شیدرها/کش تغییر نمی‌کنند و PREPARE جدید لازم نیست.

### چه چیزهایی از تنظیمات بازی‌های مدرن گرفته شده است؟

از راهنماهای تنظیمات **Cyberpunk 2077** (REDengine 4) و **Call of Duty: Modern Warfare** (IW Engine) این اصول انتخاب شدند و به ردیف‌های موجود همین موتور نگاشت شدند:

| نیاز | اصل در بازی‌های مدرن | نگاشت در این بیلد | چرا کم‌هزینه است |
|---|---|---|---|
| سیلوئت برگ/شاخه در سایه | Cascaded Shadow Resolution بالا (Cyberpunk: «High» سیلوئت‌های خورشیدی واضح‌تر و بدون دانه‌دانه‌شدن می‌دهد؛ Shadow Map Resolution در Modern Warfare) + کیفیت سایه‌های Alpha/See-through | `directional_shadow_quality = high (2)`، `shadow_alpha_shadow_quality = ultra (3)`، `shadow_grass_shadows = high`، `directional_screen_space_shadow_quality = high`، `world_height_shadow_quality = high`، `shadow_long_shadows / shadow_alpha_tinted_shadows / shadow_particle_shadows = on` | «High» به‌جای «Ultra» برای نقشهٔ سایه (Ultra تا ۲۵۶ مگابایت اضافه و تست‌نشده است) و سایه‌های RT بالای low عمداً کنار گذاشته شدند |
| شفافیت و پوست/چهره | Subsurface Scattering Quality و تکسچر کاراکتر با کیفیت بالا (Cyberpunk) | `ped_max_texture_quality = ultra (3)`، `ped_prop_max_texture_quality = high`، `subsurface_scatter_quality = high`، `decal_quality = high` | فقط کیفیت تکسچر/پوست را بالا می‌برد؛ هزینهٔ پرشدن فریم ناچیز است و VRAM روی ۱۶ گیگابایت جا دارد |
| آب | Screen Space Reflections و کیفیت بازتاب (Cyberpunk) + Texture Streaming | `water_quality / water_lighting_quality / water_simulation_quality / water_surface_wave_sim_quality / water_tessellation_quality = high`، `water_reflection_ssr = on`، `water_reflection_res_x = 1024`، `water_reflection_res_y = 512` | بافر بازتاب ۱۰۲۴×۵۱۲ کوچک است و SSR فقط روی سطح آب اجرا می‌شود؛ کیفیت «ultra» شبیه‌سازی آب سنگین‌تر بود و انتخاب نشد |
| ساختمان‌ها و بافت‌های دوردست | Texture Streaming و Texture Quality (Modern Warfare) + Distant Shadows/LOD (Cyberpunk) | `tex_lod_scale_buildings = 1.5`، `tex_lod_scale_lod = 1.5`، `texture_streaming_quality = high`، `max_tex_upgrades_per_frame = 10`، `imposter_quality = ultra`، `tree_quality = high`، `pom_quality = high` | فقط بودجهٔ استریم/فاصلهٔ تکسچر و جزئیات را بالا می‌برد؛ ردیف‌های پرهزینهٔ CPU مثل `lod_scale`، `grass_lod`، `small_cull_threshold`، جمعیت و ترافیک دست‌نخورده ماندند |
| آلفا/برگ | Light through thin surfaces (Cyberpunk) | `alpha_transmission = high` | روی برگ/پارچه سبک است و به شکل سایه/نور برگ کمک می‌کند |

### عمداً کنار گذاشته شد (برای جلوگیری از افت FPS یا آرتیفکت/کرش شناخته‌شده)

- `global_illumination_quality = ultra` (گزارش خط‌های آبی روی فلز در RX 7800 XT) و `reflection_quality = high` / `mirror_quality` (گزارش کرش هنگام تغییر) — همان محدودیت‌های مستندشدهٔ 3.1.1.
- `directional_shadow_quality = ultra` (تا ۲۵۶ مگابایت بیشتر و تست‌نشده)؛ به‌جای آن High با `shadow_alpha_shadow_quality = ultra`.
- بالا بردن `rt_directional_shadows` / `rt_local_shadows` بالای `low` (گزارش سایه‌های درختی زاویه‌دار/بی‌برگ و بلوک روی کاراکتر در Radeon).
- `map_msaa` (رشد حافظهٔ کارت گزارش شده).
- `lod_scale`، `grass_lod`، `small_cull_threshold`، `crowd_density`، `traffic_density` (هزینهٔ draw call روی CPU ۶ هسته‌ای).
- `volumetrics_quality` / `volumetrics_lighting_quality` (در راهنماهای Cyberpunk جزو سنگین‌ترین‌ها هستند و در دسته‌های `highest`/PS5 عمداً در سطح پیش‌فرض مانده‌اند).

### تعامل با پریست‌های موجود

- ترتیب اعمال در `frame_settings_mgr_apply`: فایل/لانچر ← پریست RT ← FPS mode ← شب AMD ← PS5/highest ← **پروفایل RDNA 2**.
- چون raise-only است، اگر `image_preset = highest` یا `bogdy_preset = ps5` عدد بالاتری گذاشته باشد، همان می‌ماند؛ مثلاً `shadow_alpha_shadow_quality` از high به ultra و `ped_max_texture_quality` از high به ultra می‌رسد. ردیف‌هایی که بازیکن در `settings.ini` غیر از `default` نوشته باشد دست‌نخورده می‌مانند.
- پریست‌های `ray_tracing` (Core 3) دست‌نخورده می‌مانند و پروفایل هیچ فیلد `rt_*` را تغییر نمی‌دهد.
- اگر `fps_mode` روشن باشد، ردیف‌های مالکیت‌شده توسط FPS mode (مثل `local_shadow_quality` و `reflection_quality`) را تغییر نمی‌دهد.

## ۲) بازبینی دوبارهٔ FSR 4.1.2 و Frame Generation

مسیر FSR/FG برای بار دیگر در سورس 3.1.1 و پچ‌های Core 2/4 بررسی شد:

- **آپ‌اسکیل FSR 4.1.2:** روی RX 6000 با `fsr_version = 4` (پیش‌فرض قالب) یا `newest` توسط رانتایم ارائه می‌شود؛ `BOGDY_FSR_INPUT_FIT` (پیش‌فرض روشن با FSR 4) description ورودی‌های بزرگ‌تر از `renderSize` را به اندازهٔ رندر محدود می‌کند (رفع خرابی FidelityFX-SDK #218) و `BOGDY_AMD_FSR_MASKS=off` ماسک‌های reactive/transparency عنوان را از FSR 4 حذف می‌کند. مسیر dispatch بدون `Vec` در هر فریم است.
- **Frame Generation:** روی RX 6800 XT رانتایم AMD نسخهٔ FSR 3.1 frame interpolation را ارائه می‌دهد (لاگ `provider` و `path`). `BOGDY_FSR_FG_PROXY=0` اسکریپت RX 6000 یعنی pacer داخلی لایه (مسیر پایدار). `BOGDY_FSR_HUDLESS` روی AMD پیش‌فرض روشن است (رفع ghosting HUD)، `BOGDY_UPSCALER_PAUSE_RESET` پیش‌فرض روشن است (reset تاریخچه بعد از منو/لودینگ)، context تازهٔ FG در اولین فریم `reset=true` می‌گیرد، کپی‌های depth/motion-vector به اندازهٔ ناحیهٔ مصرفی/kپی و descriptionهای `PrepareV2` به `renderSize`/`vectors_size` fit می‌شوند و `unfit_vectors` از دادن تکسچر کوچک‌تر جلوگیری می‌کند، و `BOGDY_FG_POOL_TRIM` کپی‌ها/رینگ idle را آزاد می‌کند.
- **نتیجهٔ بازبینی:** در این دور هیچ باگ قطعی جدیدی در کد پچ‌شدهٔ Core 4 پیدا نشد که نیاز به تغییر پرریسک داشته باشد؛ رفتار پیش‌فرض‌ها دست‌نخورده ماند و پروفایل RDNA 2 هم ردیف‌های `upscaler`، `upscaler_mode`، `upscaler_sharpening`، `frame_generation` و `frame_generator` را تغییر نمی‌دهد تا مسیر پایدار FSR/FG خراب نشود.
- **تست‌های مرتبط:** `fsr_inputs::`, `fsr_masks::`, `fsr_rdna2::`, `hudless::`, `fsr::history_tests`, `fsrfg::tests`, `rt::lite_tests` در CI ویندوزی اجرا می‌شوند (به‌علاوهٔ تست‌های جدید `settings::`، `preset_ps5::`، `highest::` و `settings::rdna2_quality_tests`).

## ۳) سوییچ‌ها و برگشت

| سوییچ / ردیف | پیش‌فرض | کار |
|---|---|---|
| `rdna2_quality` در `settings.ini` (F10: RDNA 2 visual quality) | `auto` | `auto`: روشن روی RX 6000 با ۱۲ GiB+؛ `on`: اجباری روی AMD؛ `off`: خاموش. |
| `VICTORY_FORCE_RDNA2_QUALITY` | تنظیم‌نشده | برای یک اجرا مقدار `off`/`on`/`auto` را تحمیل می‌کند (بدون تغییر `settings.ini`). |
| `BOGDY_RDNA2_QUALITY` | تنظیم‌نشده | متغیر محیطی قدیمی/پیشنهادی همین ردیف (وقتی `settings.ini` روی `default` باشد و اسکریپت آن را حذف نکند). |
| سوییچ‌های Core 4 (`BOGDY_FSR_HUDLESS`, `BOGDY_UPSCALER_PAUSE_RESET`, `BOGDY_FG_POOL_TRIM`) | `on` روی AMD | مثل قبل؛ جزئیات در `FSR-FG-RDNA2.md`. |

برای برگشت کامل به Core 9 فایل‌های نسخه را طبق `ROLLBACK.md` جایگزین کن؛ هیچ‌کدام از این تغییرها به سیو، تنظیمات (جز ردیف جدید اختیاری) یا کش شیدر دست نمی‌زند.
