# کیفیت تصویری RDNA 2 و بازبینی FSR/Frame Generation — cyberpunk-rdna2 Core 12

این سند پروفایل **RDNA 2 Visual Quality** (ردیف `rdna2_quality` در `settings.ini` و F10)، تیونینگ حافظه و پریست‌های RT، و نتیجهٔ بازبینی مسیر **FSR 4.1.2 / AMD FSR Frame Generation** را برای **AMD Radeon RX 6800 XT 16 GB (RDNA 2)** توضیح می‌دهد. پروفایل در **Core 10** اضافه شد و در **Core 12** برای سایه‌های اولترا، نورپردازی/چهره/تکسچرهای بالاتر، کاهش مصرف حافظه و کاهش ghosting فریم‌جنریشن ارتقا یافت.

> **محدودیت اندازه‌گیری:** در محیط ساخت این بیلد کارت RX 6800 XT فیزیکی/ویندوز برای اجرای بازی در دسترس نیست. بنابراین بهبودهای بصری از روی تنظیمات واقعی موتور و اصول تنظیمات بازی‌های مدرن (Cyberpunk 2077 و Call of Duty: Modern Warfare) انتخاب شده‌اند، اما بهبود و هزینهٔ FPS/VRAM آن‌ها روی سخت‌افزار واقعی **اندازه‌گیری نشده** است. اکثر ردیف‌ها فقط «بالا بردن» (raise-only) مقادیر پیش‌فرضِ نوشته‌نشده‌اند؛ فقط `motion_blur` و `vrs_enabled` در Core 12 برای کاهش ghosting به `off` پایین آورده می‌شوند. همه با `rdna2_quality = off` یا `VICTORY_FORCE_RDNA2_QUALITY=off` خاموش می‌شوند.

## ۱) پروفایل RDNA 2 Visual Quality

### رفتار

- ردیف جدید `rdna2_quality` در بخش `[picture]` فایل `settings.ini` و در منوی F10 (و اسکیمای تنظیمات):
  - `auto` (پیش‌فرض): روی کارت‌های AMD Radeon RX 6000 (RDNA 2) با دست‌کم **۱۲ گیگابایت** حافظهٔ اختصاصی (RX 6800 XT 16 GB) روشن می‌شود.
  - `on`: روی هر کارت AMD به‌صورت اجباری روشن می‌شود.
  - `off`: خاموش؛ مقادیر خود بازی باقی می‌ماند.
- پروفایل در اولین `frame_settings_mgr_apply` فقط فیلدهایی را که در `settings.ini` مقدار `default` دارند و بازیکن آن‌ها را شخصاً ست نکرده تغییر می‌دهد؛ به `upscaler`، رزولوشن، `frame_generation`، `frame_generator`، `upscaler_mode`، `texture_detail`، `mirror_quality` و ردیف‌های مالکیت‌شده توسط پریست RT یا FPS mode دست نمی‌زند.
- در Core 12، وقتی پروفایل فعال است و `vram_target` در فایل نوشته نشده و پریست RT مقداری برایش نگذاشته باشد، هدف حافظهٔ کارت به **۸۵٪** (به‌جای ۸۸٪ پیش‌فرض موتور روی Radeon) تنظیم می‌شود تا سطح‌های ریز بافت زودتر آزاد شوند و مصرف VRAM پایین‌تر بماند.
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

### چه چیزهایی در Core 12 ارتقا یافت؟

| نیاز | ردیف‌ها در Core 12 | توضیح |
|---|---|---|
| سایه‌های دقیق‌تر و واضح‌تر | `directional_shadow_quality / local_shadow_quality / shadow_soft_shadows / shadow_grass_shadows / directional_screen_space_shadow_quality / world_height_shadow_quality / alpha_transmission = ultra (3)`، `shadow_alpha_shadow_quality = ultra`، `shadow_alpha_tinted_shadows / shadow_long_shadows / shadow_particle_shadows = on` | نقشهٔ سایهٔ خورشیدی/محلی و سایه‌های نرم/چمن/فاصله/ارتفاع/عبور نور از برگ حالا در بالاترین سطح موتور (ultra) هستند؛ سیلوئت برگ و نرده دقیق‌تر می‌شود. |
| نورپردازی و چهره/پوست | `lighting_quality = ultra`، `subsurface_scatter_quality = ultra`، `reflection_quality = high (2)`، `particle_quality = high`، `decal_quality = ultra`، `tessellation = high`، `fur_display_quality = high`، `deepsurface_quality = high`، `pom_quality = ultra`، `hair_simulation_quality = high` | نورپردازی و پراکندگی زیرسطحی (پوست/چهره) در بالاترین سطح؛ `reflection_quality` فقط از `Start` (شروع/اعمال تنظیمات) ست می‌شود چون تغییرش حین بازی گزارش کرش داشته؛ `global_illumination_quality` روی high می‌ماند (ultra خط‌های آبی گزارش کرده). |
| تکسچر کاراکتر/اسلحه/خودرو | `ped_max_texture_quality = ultra`، `ped_prop_max_texture_quality = ultra`، `weapon_max_texture_quality = ultra`، `vehicle_max_texture_quality = ultra`، `vehicle_hd_count = 4`، `vehicle_lod_bias = 0.5` | سقف تکسچر NPC/پراپ/اسلحه/خودرو به ultra می‌رسد و خودروهای بیشتری هم‌زمان با جزئیات بالا می‌آیند. |
| بافت‌های دوردست و استریم | `tex_lod_scale_global = 1.5`، `tex_lod_scale_buildings = 2`، `tex_lod_scale_lod = 2`، `tex_lod_scale_hd = 1.5`، `tex_lod_scale_objects = 1.5`، `texture_streaming_quality = ultra`، `max_tex_upgrades_per_frame = 20`، `imposter_quality = ultra`، `tree_quality = ultra` | بافت با جزئیات بالاتر در فاصلهٔ نزدیک‌تری باقی می‌ماند و آپگرید تکسچر در هر فریم سریع‌تر انجام می‌شود؛ ردیف‌های پرهزینهٔ CPU مثل `lod_scale`، `grass_lod`، `small_cull_threshold`، جمعیت و ترافیک دست‌نخورده‌اند. |
| Water | `water_quality / water_lighting_quality / water_simulation_quality / water_surface_wave_sim_quality / water_tessellation_quality = high`، `water_reflection_ssr = on`، `water_reflection_res_x = 1024`، `water_reflection_res_y = 512` | مثل Core 10. |
| Ghosting فریم‌جنریشن | `motion_blur = off`، `vrs_enabled = off` (full-rate shading)، `async_compute_enabled = on`، `transfer_queues_enabled = on` | موشن بلر و VRS ورودی مبهم/ناحیه‌ای به درون‌یابی فریم FSR 3.1 می‌دهند؛ خاموش‌کردنشان در رانندگی سریع ghosting را کم می‌کند. خود درون‌یابی در DLL رانتایم AMD است (بخش محدودیت‌ها). |

### عمداً کنار گذاشته شد (برای جلوگیری از افت FPS یا آرتیفکت/کرش شناخته‌شده)

- `global_illumination_quality = ultra` (گزارش خط‌های آبی روی فلز) و `mirror_quality` (کرش هنگام تغییر).
- `map_msaa` (رشد حافظهٔ کارت گزارش شده).
- `lod_scale`، `grass_lod`، `small_cull_threshold`، `crowd_density`، `traffic_density` (هزینهٔ draw call روی CPU ۶ هسته‌ای).
- `volumetrics_quality` / `volumetrics_lighting_quality` (در راهنماهای Cyberpunk جزو سنگین‌ترین‌ها هستند و در دسته‌های `highest`/PS5 عمداً در سطح پیش‌فرض مانده‌اند).
- سایه‌های RT در Core 10 از پروفایل کیفیت جدا شدند؛ در Core 12 پریست‌های RT خودشان `rt_directional_shadows` / `rt_local_shadows` را روشن می‌کنند (در `RT-PRESETS.md`). ردیف‌هایی که پریست RT انتخاب‌شده مالک آن‌هاست (سایه‌های raster، ردیف‌های RT، `vram_target`) توسط پروفایل کیفیت دست‌نخورده می‌مانند تا تیونینگ پریست برنده باشد.
- `motion_blur` و `vrs_enabled` تنها ردیف‌هایی هستند که به‌جای بالا بردن، پایین آورده می‌شوند (`AtMost(0)`).

### تعامل با پریست‌های موجود

- ترتیب اعمال در `frame_settings_mgr_apply`: فایل/لانچر ← پریست RT ← FPS mode ← شب AMD ← PS5/highest ← **پروفایل RDNA 2**.
- چون پروفایل فقط مقادیر پیش‌فرضِ نوشته‌نشده را تغییر می‌دهد، ردیف‌هایی که بازیکن در `settings.ini` غیر از `default` نوشته باشد دست‌نخورده می‌مانند.
- اگر `fps_mode` روشن باشد، ردیف‌های مالکیت‌شده توسط FPS mode (مثل `local_shadow_quality` و `reflection_quality`) را تغییر نمی‌دهد.
- اگر `ray_tracing` روی `series-s` / `ps5` / `ps5-pro` باشد، ردیف‌های `rt_*`، `bvh_quality`، سایه‌های raster، `ssro_sample_count`، `frame_rate` و `vram_target` مال پریست RT هستند و پروفایل به آن‌ها دست نمی‌زند؛ بقیهٔ بهبودها (نورپردازی، چهره/تکسچر، استریم، motion blur/VRS) اعمال می‌شوند.

## ۲) مصرف VRAM/RAM و RT

- **هدف حافظهٔ کارت:** پروفایل کیفیت در Core 12 روی RX 6000 وقتی ردیف `vram_target` نوشته نشده باشد ۸۵٪ را از مدیر حافظهٔ کارت می‌خواهد (`RDNA2_VRAM_TARGET_PCT = 85`). پریست‌های RT مقدار خودشان را دارند: series-s 75%، ps5 80%، ps5-pro 85% (قبلاً 80/88/90 بود).
- **استخر موقعیت مثلث‌های RT:** سقف pool در ps5 از 512 به **384 MiB** و در ps5-pro از 1024 به **512 MiB** کم شد (بافر sparse است و فقط به‌اندازهٔ استفاده commit می‌شود؛ سقف پایین‌تر یعنی سهم کمتر از VRAM).
- **سایه‌های RT قابل‌مشاهده:** در هر سه پریست `rt_directional_shadows` حداقل `medium` است (در `ps5-pro` برابر `high`)، `rt_dynamic_shadows = on` و `rt_lod_light_shadows = on`؛ در `ps5` سایهٔ RT محلی `medium` و در `ps5-pro` سایه‌های RT خورشیدی و محلی `high` هستند. `series-s` سایهٔ محلی RT را خاموش نگه می‌دارد.
- **ساخت BVH:** `BOGDY_RT_SERIAL_BUILDS` روی هر سه پریست روشن است؛ در Core 12 `BOGDY_RT_BUILD_STAGE_BARRIER` وقتی یک پریست RX 6800 XT فعال باشد به‌صورت پیش‌فرض روشن می‌شود (با `=0`/`off` می‌توان خاموشش کرد) تا انتظار پس از ساخت BVH فقط مراحل RT/copy/post-build/compute را دربر بگیرد نه همهٔ کارهای raster قبل از آن.
- **RAM:** تغییری در کش/سیو/مسیرها داده نشد؛ آزادسازی کپی‌های FG/HUDless از Core 4 (`BOGDY_FG_POOL_TRIM`) همچنان پیش‌فرض روشن است.

## ۳) بازبینی FSR 4.1.2 و Frame Generation و ghosting رانندگی

- **آپ‌اسکیل FSR 4.1.2:** مسیر Core 2/4 دست‌نخورده است (`BOGDY_FSR_INPUT_FIT` پیش‌فرض روشن با FSR 4، `BOGDY_AMD_FSR_MASKS=off` با FSR 4، dispatch بدون `Vec` در هر فریم).
- **Frame Generation روی RX 6800 XT:** رانتایم AMD نسخهٔ FSR 3.1 frame interpolation را ارائه می‌دهد (FSR 4 FG بومی فقط RX 9000 است). اصلاحات Core 4 سر جای خود هستند: `BOGDY_FSR_HUDLESS` پیش‌فرض روشن (حذف ghosting HUD)، `BOGDY_UPSCALER_PAUSE_RESET` پیش‌فرض روشن (reset تاریخچه بعد از منو/لودینگ)، reset context تازه، کپی motion vector به اندازهٔ ناحیهٔ مصرفی، descriptionهای fit شده و `BOGDY_FG_POOL_TRIM`.
- **کاری که Core 12 برای ghosting در حال حرکت (رانندگی) کرد:** پروفایل RDNA 2 حالا `motion_blur = off` و `vrs_enabled = off` را در ردیف‌های پیش‌فرض می‌نویسد. موشن بلر تکسچر حرکت را در بافر فریم محو/کشیده می‌کند و VRS نرخ سایه‌زنی را در ناحیه‌هایی کاهش می‌دهد؛ هر دو درون‌یابی فریم FSR 3.1 را در صحنه‌های پرسرعت (ماشین/دوربین در حال حرکت) مبهم می‌کنند. حذف آن‌ها همراه `fsr_hudless = on` و `BOGDY_UPSCALER_PAUSE_RESET` عملی‌ترین اهرم سمت تنظیمات است.
- **محدودیت صادقانه:** خود درون‌یابی FSR 3.1 داخل DLL رانتایم AMD اجرا می‌شود و کد آن در این پروژه قابل تغییر نیست؛ گزارش شناخته‌شدهٔ کشیدگی/ghosting ماشین در رانندگی سریع با FSR 3.1.6 (upstream issue #250) با تنظیمات بالا **کم** می‌شود اما از داخل این لایه به‌طور کامل حذف نمی‌شود. اگر باز هم آزاردهنده بود، `frame_generation = off` یا `frame_generation = 2x` با `upscaler_mode = quality/balanced` را A/B کن.
- **تست‌های مرتبط:** `fsr_inputs::`, `fsr_masks::`, `fsr_rdna2::`, `hudless::`, `fsr::history_tests`, `fsrfg::tests`, `rt::lite_tests`, `settings::`, `preset_ps5::`, `highest::`, `settings::rdna2_rt_profile_tests`, `settings::rdna2_quality_tests`, `settings::preset_ps5_tests` در CI ویندوزی اجرا می‌شوند.

## ۴) سوییچ‌ها و برگشت

| سوییچ / ردیف | پیش‌فرض | کار |
|---|---|---|
| `rdna2_quality` در `settings.ini` (F10: RDNA 2 visual quality) | `auto` | `auto`: روشن روی RX 6000 با ۱۲ GiB+؛ `on`: اجباری روی AMD؛ `off`: خاموش. |
| `VICTORY_FORCE_RDNA2_QUALITY` | تنظیم‌نشده | برای یک اجرا مقدار `off`/`on`/`auto` را تحمیل می‌کند (بدون تغییر `settings.ini`). |
| `BOGDY_RDNA2_QUALITY` | تنظیم‌نشده | متغیر محیطی قدیمی/پیشنهادی همین ردیف. |
| `motion_blur` / `vrs_enabled` در `settings.ini` | `off` در پروفایل | اگر مقدار `on` بنویسی، مقدار فایل بر پروفایل اولویت دارد و ghosting ممکن است برگردد. |
| `vram_target` در `settings.ini` | 85% از پروفایل (یا مقدار پریست RT) | با نوشتن `80%`/`90%`/... یا `BOGDY_VRAM_TARGET_PCT` مقدار خودت اعمال می‌شود. |
| `BOGDY_RT_BUILD_STAGE_BARRIER` | روشن با پریست RX 6800 XT | `0`/`off` خاموش؛ `1` روشن. |
| سوییچ‌های Core 4 (`BOGDY_FSR_HUDLESS`, `BOGDY_UPSCALER_PAUSE_RESET`, `BOGDY_FG_POOL_TRIM`) | `on` روی AMD | مثل قبل؛ جزئیات در `FSR-FG-RDNA2.md`. |

برای برگشت کامل به Core 11 فایل‌های نسخه را طبق `ROLLBACK.md` جایگزین کن؛ هیچ‌کدام از این تغییرها به سیو، تنظیمات (جز ردیف‌های اختیاری `rdna2_quality`/`vram_target`) یا کش شیدر دست نمی‌زند.
