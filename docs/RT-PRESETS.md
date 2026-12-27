# پریست‌های Ray Tracing برای RX 6800 XT — cyberpunk-rdna2

این سند سه پریست RT بهینه‌شده برای **AMD Radeon RX 6800 XT 16 GB (RDNA 2)** را توضیح می‌دهد که در بیلد **Core 3** اضافه شدند و در **Core 12** برای سایه‌های RT قابل‌مشاهده، سایه‌های raster اولترا و مصرف حافظهٔ کمتر به‌روزرسانی شدند:

- `series-s` — **Xbox Series S (light RT with visible sun/distant/moving RT shadows)**
- `ps5` — **PS5 (full balanced RT with visible RT shadows)**
- `ps5-pro` — **PS5 Pro (maximum RT, high RT shadows)**

همهٔ این پریست‌ها فقط زمانی اعمال می‌شوند که خودت `ray_tracing` را روی یکی از این سه مقدار بگذاری. مقدار پیش‌فرض/قبلی (`full`) و حالت‌های `off`/`lite` دقیقاً مثل قبل کار می‌کنند و مسیرها، سیوها، `settings.ini` و کش شیدر دست‌نخورده می‌مانند.

## نحوهٔ انتخاب پریست

### ۱) داخل بازی (F10)

`F10` → صفحهٔ **Ray tracing** → ردیف **Ray tracing preset** → یکی از `series-s` / `ps5` / `ps5-pro` را انتخاب کن. مثل خود ردیف `ray_tracing`، تغییر از شروع بعدی بازی اعمال می‌شود.

### ۲) فایل `settings.ini`

در بخش `[picture]` (همان فایل موجود؛ مسیر و بقیهٔ کلیدها تغییر نکرده‌اند):

```ini
[picture]
ray_tracing = ps5
```

### ۳) لانچر / اسکریپت‌های اجرا

- پنل تنظیمات لانچر (و هر ابزاری که `settings.schema.json` تولیدشده توسط موتور را می‌خواند) ردیف `ray_tracing` را با مقادیر جدید نشان می‌دهد؛ چون اسکیما در زمان اجرا از جدول `SETTINGS` ساخته می‌شود، `series-s`، `ps5` و `ps5-pro` به‌طور خودکار در آن هستند.
- در بستهٔ Core 3 سه اسکریپت سبک اجرا هم هست که برای همان یک اجرا پریست را با `VICTORY_FORCE_RAY_TRACING` اعمال می‌کنند و به `settings.ini` دست نمی‌زنند:
  - `PLAY-RT-SERIES-S.cmd`
  - `PLAY-RT-PS5.cmd`
  - `PLAY-RT-PS5-PRO.cmd`
- برای A/B یا تست موقت از خط فرمان:

```cmd
set VICTORY_FORCE_RAY_TRACING=ps5-pro
CALL PLAY.cmd
```

## جدول کامل تنظیمات هر پریست

اعداد کیفیت مانند جدول بازی هستند: `low=0`، `medium=1`، `high=2`، `ultra=3`. `ssro_sample_count` تعداد نمونه‌ها (1/2/4/8) است. هر ردیف فقط وقتی توسط پریست نوشته می‌شود که خودت آن را در `settings.ini` تنظیم نکرده باشی (به‌جز `frame_rate = unlimited` پیش‌فرضِ فایل که پایین توضیح داده شده).

| ردیف / پارامتر | series-s (Series S) | ps5 (PS5) | ps5-pro (PS5 Pro) |
|---|---:|---:|---:|
| `bvh_quality` | `low` (0) | `high` (2) | `ultra` (3) |
| `rt_directional_shadows` | `medium` (1) | `medium` (1) | `high` (2) |
| `rt_local_shadows` | `low` (0) | `medium` (1) | `high` (2) |
| `rt_lod_light_shadows` | `on` (1) | `on` (1) | `on` (1) |
| `rt_dynamic_shadows` | `on` (1) | `on` (1) | `on` (1) |
| `directional_shadow_quality` | `medium` (1) | `ultra` (3) | `ultra` (3) |
| `local_shadow_quality` | `medium` (1) | `ultra` (3) | `ultra` (3) |
| `shadow_soft_shadows` | `medium` (1) | `ultra` (3) | `ultra` (3) |
| `directional_screen_space_shadow_quality` | `1` | `3` | `3` |
| `shadow_alpha_shadow_quality` | `medium` (1) | `ultra` (3) | `ultra` (3) |
| `shadow_grass_shadows` | `medium` (1) | `ultra` (3) | `ultra` (3) |
| `shadow_long_shadows` | `off` (0) | `on` (1) | `on` (1) |
| `shadow_particle_shadows` | `off` (0) | `on` (1) | `on` (1) |
| `ssro_sample_count` | `2` | `4` | `8` |
| `world_height_shadow_quality` | `1` | `3` | `3` |
| `frame_rate` (بودجهٔ فریم) | `60` | `120` | `unlimited` (240) |
| `vram_target` | `75%` | `80%` | `85%` |
| Refit rate (`BOGDY_RT_REFIT_EVERY`) | هر 4 فریم | هر 2 فریم | هر فریم |
| Positions pool (`BOGDY_RT_POSITIONS_MB`) | 256 MiB | 384 MiB | 512 MiB |
| Serial BVH builds (`BOGDY_RT_SERIAL_BUILDS`) | روشن | روشن | روشن |
| Denoiser (`BOGDY_TITLE_DENOISERS`) | `histories` (فقط history خاموش) | `on` (کامل) | `on` (کامل) |

### نکته‌های طراحی و جلوگیری از آرتیفکت

- **سایه‌های RT قابل‌مشاهده (Core 12):** در هر سه پریست `rt_directional_shadows` حداقل `medium`، `rt_dynamic_shadows = on` و `rt_lod_light_shadows = on` است؛ `series-s` سایهٔ RT محلی را خاموش نگه می‌دارد، `ps5` آن را `medium` و `ps5-pro` سایه‌های RT خورشیدی/محلی را `high` می‌کند. سایه‌های raster در `ps5`/`ps5-pro` هم اولترا هستند و سایه‌های RT و raster با هم روی هم قرار می‌گیرند تا سایه‌های دقیق‌تر و تمیزتر دیده شوند. اگر سایهٔ درختی/بلوکی مشاهده شد، با نوشتن مقدار `rt_local_shadows` در `settings.ini` (مثلاً `low`) یا انتخاب پریست سبک‌تر A/B کن.
- **کاهش حافظه (Core 12):** استخر موقعیت مثلث‌های RT در `ps5` به ۳۸۴ MiB و در `ps5-pro` به ۵۱۲ MiB کاهش یافت و هدف حافظهٔ کارت به ۷۵٪/۸۰٪/۸۵٪ رسید. بافر positions sparse است و فقط به اندازهٔ استفاده commit می‌شود.
- **`BOGDY_RT_BUILD_STAGE_BARRIER` (Core 12):** وقتی یکی از این پریست‌ها فعال باشد به‌صورت پیش‌فرض روشن است تا انتظار بعد از ساخت BVH فقط مراحل RT/copy/post-build/compute را پوشش دهد نه کل کار raster قبلی؛ با `BOGDY_RT_BUILD_STAGE_BARRIER=0` می‌توان خاموشش کرد.
- **`rt_local_shadows` در Core 10 روی `low` بود؛ Core 12 آن را برای `ps5`/`ps5-pro` روشن کرد.** اگر روی زمین‌های خاص آرتیفکت دیدی، `rt_local_shadows = low` یا `BOGDY_TITLE_DENOISERS=histories` را امتحان کن.
- **اصلاحات Core 2 دست‌نخورده‌اند:** `BOGDY_FSR_INPUT_FIT` (رفع خرابی ورودی بزرگ‌تر از رندر در FSR 4.1.2)، `BOGDY_AMD_FSR_MASKS=off` برای FSR 4 و شیدرهای LOD depth-reject درختان روی همهٔ پریست‌ها فعال می‌مانند؛ هیچ پریستی مسیر FSR/شیشه را تغییر نمی‌دهد.
- **`BOGDY_RT_SERIAL_BUILDS` روی هر سه روشن است.** این سوییچ ساخت BVH را تک‌به‌تک می‌کند و مسیر کاهش ریسک `DXGI_ERROR_DEVICE_REMOVED` داخل `BuildRaytracingAccelerationStructure` روی RX 6800 XT است. با `BOGDY_RT_SERIAL_BUILDS=0` می‌توانی خاموشش کنی.
- **دِنویزر:** مقدار `histories` (جدید در Core 3) فقط temporal history انعکاس‌ها/GI را به طول ۱ می‌آورد و فیلترهای spatial را دست‌نخورده نگه می‌دارد؛ چون خاموش‌کردن فیلترهای spatial انعکاس‌ها در A/B خود موتور (PR #930) آرتیفکت قرمز/سالمون روی شیشهٔ ماشین‌ها و افت ۱۶ تا ۳۴ درصدی در صحنه‌های انعکاسی نشان داده بود. `ps5` و `ps5-pro` دِنویزر کامل بازی را نگه می‌دارند (بالاترین کیفیت ممکن؛ موتور فقط on/off دارد).
- **`reflection_quality` و `mirror_quality` را پریست تغییر نمی‌دهد** (تغییر رفلکشن‌ها در بازی گزارش کرش داشته و از پریست‌های PS5 هم عمداً کنار گذاشته شده بود).
- **اولویت تنظیمات تو:** هر ردیفی را که در `settings.ini` مقدار غیر `default` بدهی، پریست به آن دست نمی‌زند. برای `frame_rate` چون فایل پیش‌فرض بازی `frame_rate = unlimited` را می‌نویسد، این مقدار به‌عنوان پیش‌فرض فایل در نظر گرفته می‌شود و پریست بودجهٔ فریم خودش را می‌گذارد؛ اگر کپ دیگری (مثلاً `60` یا `120`) بنویسی، همان می‌ماند. برای نگه‌داشتن `unlimited` همراه با یک پریست از `set VICTORY_FORCE_FRAME_RATE=unlimited` استفاده کن.
- **FPS mode:** اگر `fps_mode` روشن باشد، `local_shadow_quality` همچنان مال FPS mode است و پریست روی آن نمی‌نویسد.
- **پریست PS5 (کیفیت) و «Highest quality»:** ردیف‌هایی که پریست RT مالک آن‌ها است دیگر توسط آن‌ها بالا برده نمی‌شوند تا نتیجهٔ پریست RT خراب نشود.
- **سوییچ‌های محیطی همیشه بر پریست اولویت دارند:** `BOGDY_RT_REFIT_EVERY` (1..8)، `BOGDY_RT_POSITIONS_MB` (1..4095)، `BOGDY_RT_SERIAL_BUILDS` (0/1/rdna2) و `BOGDY_TITLE_DENOISERS` (0/reflections/histories/on).

## تفاوت‌های FPS، کیفیت و VRAM

> **محدودیت اندازه‌گیری:** در محیط ساخت این بیلد یک کارت RX 6800 XT فیزیکی/ویندوز برای اجرای بازی در دسترس نبود؛ بنابراین اعداد FPS و VRAM مصرفی واقعی «اندازه‌گیری‌شده روی سخت‌افزار» نیستند. جدول زیر اختلاف‌های قطعیِ تنظیمات (که با تست‌های واحد روی جدول پریست‌ها بررسی می‌شوند) و برآورد جهت‌دار از روی مدل هزینهٔ موتور را نشان می‌دهد. پس از اجرا روی RX 6800 XT، اعداد واقعی F9/گزارش لایه را می‌توان در همین جدول جایگزین کرد.

| معیار | series-s | ps5 | ps5-pro | مبنای محاسبه |
|---|---:|---:|---:|---|
| نرخ به‌روزرسانی BVH | ۱ بار هر ۴ فریم (۱۵ بار در ۶۰ فریم) | ۱ بار هر ۲ فریم (۳۰ بار در ۶۰ فریم) | هر فریم (۶۰ بار در ۶۰ فریم) | `refit_every`؛ نصف/برابر/دو برابر شدن کار refit نسبت به هر فریم |
| سقف pool موقعیت مثلث‌ها | ۲۵۶ MiB | ۳۸۴ MiB | ۵۱۲ MiB | `BOGDY_RT_POSITIONS_MB`؛ سقف Core 12 نسبت به Core 10: ps5 از ۵۱۲ به ۳۸۴ و ps5-pro از ۱۰۲۴ به ۵۱۲ کم شد |
| کیفیت ساختار BVH | low | high | ultra | `bvh_quality`؛ کیفیت/حجم ساختار پله‌ای |
| سایه‌های RT | sun medium، local low، distant/dynamic on | sun medium، local medium، distant/dynamic on | sun high، local high، distant/dynamic on | `rt_*` |
| رزولوشن/نمونه‌برداری سایه | medium / ۲ نمونه | ultra / ۴ نمونه | ultra / ۸ نمونه | ردیف‌های `*_shadow_quality` و `ssro_sample_count` |
| بودجهٔ فریم | کپ ۶۰ | کپ ۱۲۰ | بدون کپ (۲۴۰) | `frame_rate` |
| هدف حافظهٔ کارت | ۷۵٪ | ۸۰٪ | ۸۵٪ | `vram_target` |
| دِنویزر | history خاموش، spatial روشن | کامل | کامل | `BOGDY_TITLE_DENOISERS` |
| برآورد هزینهٔ GPU در صحنه‌های RT (نسبی، غیراندازه‌گیری‌شده) | کمترین (مرجع) | بیشتر از series-s؛ کمتر از ps5-pro | بیشترین | از ترکیب refit/BVH/سایه‌ها؛ نیازمند اندازه‌گیری واقعی |
| برآورد VRAM اضافهٔ RT (نسبی، غیراندازه‌گیری‌شده) | کمترین (سقف pool ۲۵۶ MiB) | متوسط (سقف pool ۳۸۴ MiB + ساختار high) | بیشترین (سقف pool ۵۱۲ MiB + ساختار ultra) | سقف pool قطعی است؛ مصرف واقعی ساختار/بافت نیازمند اندازه‌گیری F9 است |
| کیفیت تصویری | پایه (RT سبک) | متعادل/کامل | حداکثری | تنظیمات جدول بالا |

### روش اندازه‌گیری پیشنهادی روی RX 6800 XT واقعی

1. سه بار بازی را با `PLAY-RT-SERIES-S.cmd`، `PLAY-RT-PS5.cmd` و `PLAY-RT-PS5-PRO.cmd` در یک صحنهٔ ثابت (مثلاً رانندگی روز/شب در شهر) اجرا کن.
2. مقدار FPS میانگین/کمینه و VRAM را از پنل F9 یا خطوط گزارش لایه یادداشت کن.
3. برای دیدن اثر فقط refit یا pool بدون تغییر بقیهٔ تنظیمات، از `BOGDY_RT_REFIT_EVERY` و `BOGDY_RT_POSITIONS_MB` استفاده کن.
4. نتیجه را در همین سند (بخش جدول) جایگزین/اضافه کن؛ تا آن زمان اعداد FPS/VRAM بالا صرفاً برآورد منبع‌محور هستند.

## برگشت و غیرفعال‌سازی

- بازگشت به رفتار قبلی بازی: `ray_tracing = full` در `settings.ini` یا اجرای `VICTORY_FORCE_RAY_TRACING=full`.
- خاموش‌کردن فقط تیونینگ میزبان: `BOGDY_RT_REFIT_EVERY`/`BOGDY_RT_POSITIONS_MB`/`BOGDY_RT_SERIAL_BUILDS=0` را دستی ست کن؛ پریست همچنان ردیف‌های جدول را در حد پیش‌فرض اعمال می‌کند.
- خاموش‌کردن پچ دِنویزر: `BOGDY_TITLE_DENOISERS=on` یا حذف متغیر.
- هیچ‌کدام از این کارها کش شیدر، سیوها یا مسیرهای نصب را پاک نمی‌کند.
