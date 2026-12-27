# FSR 4.1.2 و Frame Generation روی RX 6800 XT — cyberpunk-rdna2

این سند مسیر **FSR 4.1.2** و **AMD FSR Frame Generation** را روی **AMD Radeon RX 6800 XT 16 GB (RDNA 2)** توضیح می‌دهد: چه چیزهایی در بیلد **Core 4** اصلاح و بهینه شده‌اند، مسیر پایدار Frame Generation روی این کارت چیست، کیفیت/تأخیر آن چه محدودیتی دارد، و چطور می‌توانی نتیجه را خودت A/B و اندازه‌گیری کنی.

> **بازبینی دوباره در Core 10:** مسیرهای بالا (fit ورودی FSR 4، ماسک‌های FSR 4، dispatch بدون Vec، HUDless، pause reset، reset context تازهٔ FG، کپی MV به اندازهٔ ناحیه، descriptionهای fit شده، `unfit_vectors`، trim استخر/رینگ و لاگ provider) دوباره در سورس بررسی شدند. باگ قطعی جدیدی پیدا نشد که تغییر پرریسک لازم داشته باشد؛ پروفایل جدید `rdna2_quality` در Core 10 ردیف‌های `upscaler`، `upscaler_mode`، `upscaler_sharpening`، `frame_generation` و `frame_generator` را تغییر نمی‌دهد تا همین مسیر پایدار دست‌نخورده بماند. جزئیات در [QUALITY-RDNA2.md](QUALITY-RDNA2.md).

> **Core 12 — کاهش ghosting در حال حرکت (رانندگی):** پروفایل RDNA 2 حالا `motion_blur = off` و `vrs_enabled = off` (سایه‌زنی با نرخ کامل) را در ردیف‌های پیش‌فرض می‌نویسد؛ موشن بلر و VRS هر دو ورودی مبهم/ناحیه‌ای به درون‌یابی FSR 3.1 می‌دهند و در صحنه‌های پرسرعت باعث کشیده‌شدن ماشین/دوربین می‌شوند. `BOGDY_FSR_HUDLESS`، `BOGDY_UPSCALER_PAUSE_RESET`، `BOGDY_FG_POOL_TRIM` و کپی‌های MV دقیق از Core 4 همچنان پیش‌فرض روشن‌اند. محدودیت صادقانه: خود درون‌یابی داخل DLL رانتایم AMD است؛ گزارش upstream issue #250 (کشیدگی ماشین در رانندگی سریع با FSR 3.1.6) با این تنظیمات کم می‌شود ولی از داخل این لایه کاملاً حذف نمی‌شود.

> **مهم دربارهٔ اعداد کارایی:** هیچ RX 6800 XT فیزیکی/ویندوز واقعی در محیط ساخت این بیلد در دسترس نبود. تمام اعداد FPS و VRAM در این سند **برآورد مبتنی بر سورس و محاسبهٔ حجم/باندوید** هستند و با برچسب «برآورد» آمده‌اند؛ اعداد «اندازه‌گیری‌شده روی سخت‌افزار» هنوز وجود ندارند. تست‌های واحد و بیلد ویندوزی CI انجام می‌شوند، اما تست بصری/فریم‌ریت روی RX 6800 XT باید توسط تو انجام شود (روش در انتهای سند).

## خلاصهٔ تغییرات Core 4

| مشکل / هدف | علت در سورس 3.1.1 | اصلاح Core 4 |
|---|---|---|
| Ghosting / دیده‌شدن دوبارهٔ HUD در فریم‌های تولیدشده | `hudless::fsr_hudless()` فقط با `BOGDY_FSR_HUDLESS=1` روشن می‌شد و اسکریپت RX 6000 این متغیر را ست نمی‌کرد؛ پس Frame Generation رنگِ همراه‌با-HUD را ورودی می‌گرفت. | روی AMD وقتی `BOGDY_FSR_HUDLESS` تنظیم نشده باشد **پیش‌فرض روشن** است؛ `off`/`0` آن را خاموش می‌کند. ردیف `fsr_hudless = default` در `settings.ini` همین پیش‌فرض را می‌دهد. |
| Ghosting / تاریخچهٔ زمانی بعد از منو، لودینگ و نقشه | `BOGDY_UPSCALER_PAUSE_RESET` پیش‌فرض خاموش بود (`=1` لازم بود) و فقط `reset` خود عنوان یا گپ خطا تاریخچه را ریست می‌کرد. | روی AMD وقتی `BOGDY_UPSCALER_PAUSE_RESET` تنظیم نشده باشد **پیش‌فرض روشن** است: توقف بیش از ۱ ثانیه بین دو dispatch باعث reset تاریخچهٔ FSR می‌شود. `0`/`off` رفتار قبلی را برمی‌گرداند. |
| تاریخچهٔ Frame Generation هنگام ساخته‌شدن مجدد context | `reset` در `dlssfg::present` فقط از `p.anew`، `inputs.reset`، `p.earlier.is_none()` و `fresh_proxy` می‌آمد؛ اگر context به‌خاطر تغییر `Made` (رزولوشن/فلگ‌ها) تازه ساخته می‌شد ولی فریم قبل موفق بود، `reset=false` به context تازه می‌رفت. | `fresh_feature` به شرط reset اضافه شد: هر بار context تازه ساخته/برداشته شود، فریم اول آن با `reset=true` می‌رود. reset آپ‌اسکیلر هم از طریق `record()` به FG منتقل می‌شود و `carry_reset` زنجیرهٔ reset را در pending/submitted حفظ می‌کند. |
| خرابی تصویر FSR هنگام Frame Generation و عدم تطابق motion vector | کپی‌های depth/motion-vector در `dlssfg::dispatched` با `CopyResource` در اندازهٔ کامل تکسچر عنوان ساخته می‌شدند، حتی وقتی `renderSize` کوچک‌تر بود (مثلاً Ultra Quality 0.75). طبق هدر `ffx_framegeneration.h`، `PrepareV2` انتظار دارد dilated depth و motion vectors در اندازهٔ `renderSize` باشند. | کپی motion vector فقط از ناحیهٔ مصرفی ساخته می‌شود (`render`، یا `upscale` وقتی motion vectorها در رزولوشن خروجی هستند) و با `CopyTextureRegion` فقط همان ناحیه کپی می‌شود؛ توضیح منبع (description) عمق و motion vector که به runtime داده می‌شود هم به اندازهٔ مصرفی fit می‌شود. اعتبارسنجی `unfit_vectors` اضافه شد تا تکسچر کوچک‌تر از ناحیهٔ مصرفی به runtime داده نشود. |
| فشار VRAM و باندوید کپی‌های FG/HUDless | ۱۲ جفت کپی full-size و رینگ ۶تایی HUDless برای کل اجرا نگه داشته می‌شدند؛ خاموش‌کردن FG هم حافظه را آزاد نمی‌کرد. | `BOGDY_FG_POOL_TRIM` روی AMD **پیش‌فرض روشن** است: رینگ HUDless از ۲ تکسچر شروع می‌کند و حداکثر ۶ می‌شود و بعد از ۱۰ ثانیه بی‌استفاده آزاد می‌شود؛ کپی‌های ورودی idle (بیش از ۴ جفت در حین FG، و همه بعد از خاموش‌شدن FG) آزاد می‌شوند. |
| تخصیص حافظهٔ CPU در هر فریم مسیر FSR | `fsr.rs` در هر dispatch چند `Vec` می‌ساخت (۷ منبع، لیست transition، لیست missing) و `fsr_inputs::check` هم `Vec` برمی‌گرداند. | هر سه در `fsr.rs` با آرایه‌های ثابت روی stack جایگزین شدند و `fsr_inputs` یک بافر ثابت ۳تایی برمی‌گرداند؛ بدون تغییر رفتار. |
| مسیر پایدار Frame Generation روی RX 6800 XT | FSR 4 Frame Generation فقط روی RX 9000 (RDNA 4) است؛ روی RX 6800 XT رانتایم AMD نسخهٔ FSR 3.1 را ارائه می‌دهد. | مسیر FSR 3.1 به‌صورت صریح در لاگ اعلام می‌شود (`path = FSR 3.1 frame interpolation fallback ...`) و پیکربندی ورودی‌ها/رزولوشن آن با اصلاحات بالا دقیق و پایدار شده است. جزئیات و محدودیت کیفیت/تأخیر پایین‌تر آمده است. |

هیچ‌کدام از این تغییرات رزولوشن رندر، پریست کیفیت FSR، شدت شارپنینگ، تنظیمات گرافیکی، سیوها، مسیر کش یا فایل‌های نصب را عوض نمی‌کند؛ برای برگشت هر مورد سوییچ محیطی جداگانه هست.

## ۱) مسیر FSR 4.1.2 (آپ‌اسکیل)

- `upscaler = fsr` و `fsr_version = 4` در `settings.ini` (یا F10) باعث می‌شود رانتایم FidelityFX نسخهٔ FSR 4.1.2 را روی RX 6800 XT اجرا کند؛ اگر کارت/رانتایم نسخهٔ ۴ را نپذیرد، `ffx::attempts` نسخهٔ 3.x ارائه‌شده را امتحان می‌کند.
- محافظ‌های Core 2 فعال می‌مانند:
  - `BOGDY_FSR_INPUT_FIT` برای FSR 4 پیش‌فرض روشن است: اگر رنگ/عمق/بردار حرکت بزرگ‌تر از `renderSize` باشند، description با اندازهٔ رندر به runtime داده می‌شود (رفع خرابی FidelityFX-SDK #218).
  - `BOGDY_AMD_FSR_MASKS` برای FSR 4 پیش‌فرض `off` است (ماسک‌های reactive/transparency عنوان فرستاده نمی‌شوند).
- در `fsr.rs` دیگر در هر dispatch `Vec` ساخته نمی‌شود؛ لیست منابع/transition/missing روی stack است. این کاهش سرباز CPU در مسیر آپ‌اسکیل است (برآورد کوچک، حدود ۱–۴٪ میانگین FPS؛ هستهٔ هزینهٔ FSR 4.1.2 خود runtime و GPU است و با این بیلد دست‌نخورده مانده تا کیفیت ثابت بماند).
- برای A/B سریع روی همان نسخه: `BOGDY_FSR_VERSION=3.1` (FSR 3.1 نرم‌تر اما سبک‌تر) یا `BOGDY_FSR_VERSION=4` (پیش‌فرض؛ تیزتر). این کار رزولوشن رندر را عوض نمی‌کند.

## ۲) مسیر پایدار Frame Generation روی RX 6800 XT

### FSR 4 FG بومی روی RDNA 2 وجود ندارد

AMD در بستهٔ FSR 4.1.2، Frame Generation بومی FSR 4 را فقط برای RX 9000 (RDNA 4) فعال می‌کند. روی RX 6800 XT:

- `fsrfg::Context::make` از `ffx::versions(CREATE_FRAMEGENERATION)` نسخه‌های ارائه‌شده را می‌گیرد و از `ffx::attempts(&offered, None)` استفاده می‌کند: اول pick خود runtime، و اگر رد شد نسخه‌های 3.x ارائه‌شده.
- در لاگ، هنگام ساخت context این خط را می‌بینی:

```
FSR frame generation: runtime provider selected  provider=3.1.x  path="FSR 3.1 frame interpolation fallback (this card offers no native FSR 4 frame generation; RDNA 2 path)"
```

- مسیر نمایش/پیسیینگ روی RX 6000 **pacer داخلی لایه** است (`BOGDY_FSR_FG_PROXY=0` در اسکریپت‌های AMD برای Radeonهای قدیمی‌تر از RX 9000). این مسیر پایدار و تست‌شدهٔ Core 1–3 است و در آن هر فریم عنوان یک فریم تولیدی ۲x بین دو فریم قرار می‌گیرد؛ مسیر AMD swap-chain مخصوص RX 9000 باقی مانده است.

### کیفیت و تأخیر مسیر جایگزین FSR 3.1 (برآورد/مشخصات)

- **نوع تولید فریم:** درون‌یابی نوری (optical-flow frame interpolation) FSR 3.1؛ در حالت `frame_generation = 2x` (`frame_generator = fsr`) دقیقاً یک فریم تولیدی بین هر دو فریم واقعی ساخته می‌شود.
- **کیفیت:** FSR 3.1 FG از ML/بازیابی بافت FSR 4 FG برخوردار نیست و می‌تواند در حرکت سریع دوربین، اجسام نیمه‌شفاف، ذرات/باران و متن‌های متحرک artifact درون‌یابی نشان دهد. اصلاحات Core 4 (HUDless پیش‌فرض، reset تاریخچه پس از توقف/لودینگ، reset context تازه، اندازهٔ دقیق کپی‌های depth/MV و fit description) این artifactها را کم می‌کنند، اما آن‌ها را کامل حذف نمی‌کنند؛ این محدودیت خود FSR 3.1 FG است نه یک باگ نمایش.
- **تأخیر:** Frame Generation نرخ نمایش را بالا می‌برد اما تأخیر ورودی را کم نمی‌کند. با pacer داخلی لایه، هر فریم واقعی همچنان زمان رندر خود را دارد و فریم تولیدی بین دو فریم تزریق می‌شود؛ تخمین محافظه‌کارانه: حدود **یک بازهٔ نمایش (~8.3ms در 120Hz) تا چند میلی‌ثانیه هزینهٔ GPU تولید فریم** به تأخیر پایه اضافه می‌شود (برآورد مبتنی بر معماری؛ روی RX 6800 XT اندازه‌گیری نشده). `antilag2` پیش‌فرض خاموش است؛ اگر تأخیر برایت مهم‌تر از روانی است، `frame_generation = off` را A/B کن یا `BOGDY_FG_TAKE_DUE=1` را جدا تست کن (پیش‌فرض نیست).
- **نرخ FPS:** مسیر ۲x باید نرخ نمایش را تا حدود ۲ برابر نرخ پایه بالا ببرد، مشروط به اینکه GPU به سقف نرخ نمایش/ورک‌لود نرسد و pacer فریم‌ها را دیر نکند. لاگ ۵ثانیه‌ای `frame generation shown` و `FSR check` برای بررسی drop/reset در دسترس‌اند.

### اصلاحات ورودی‌های FG در Core 4

- کپی motion vector در `dlssfg::dispatched` فقط از ناحیهٔ مصرفی (`render` یا `upscale` بسته به فلگ نمایش‌رزولوشن MV) ساخته می‌شود؛ اگر تکسچر عنوان بزرگ‌تر از رندر باشد، باندوید کپی و VRAM کم می‌شود و اندازهٔ ورودی با آنچه runtime می‌خواند یکی می‌شود.
- کپی depth به‌دلیل محدودیت D3D12 (کپی depth فقط به‌صورت کل subresource معتبر است) در اندازهٔ منبع می‌ماند، اما:
  - description داده‌شده به runtime برای `PrepareV2` به `renderSize` fit می‌شود (همان راهبرد #218)؛
  - `unfit_vectors` قبل از dispatch بررسی می‌کند تکسچر motion vector حداقل به اندازهٔ ناحیهٔ مصرفی باشد؛
  - با `BOGDY_FG_POOL_TRIM` پیش‌فرض، کپی‌های idle آزاد می‌شوند.
- `Frame V2` در `fsrfg` یک فیلد `vectors_size` دارد و در `generate` هر دو منبع depth/motion vector با description هم‌اندازهٔ ناحیهٔ مصرفی به runtime داده می‌شوند.

## ۳) بهینه‌سازی و VRAM

### برآورد VRAM (محاسبه‌شده از ابعاد/فرمت ۴ بایتی؛ اندازه‌گیری‌شده نیست)

| مورد | 2560×1440 | 3840×2160 | وضعیت Core 4 |
|---|---:|---:|---|
| ۱۲ جفت کپی depth+MV (full-size، ۲×۴ بایت) | ~354 MiB | ~796 MiB | فقط جفت‌های فعال ساخته می‌شوند؛ idle به ۴ جفت کاهش و با خاموش‌شدن FG صفر می‌شود (`BOGDY_FG_POOL_TRIM` پیش‌فرض روشن روی AMD) |
| کپی MV در حالت Ultra Quality (۱۹۲۰×۱۰۸۰) به‌جای full-size | ۸.۳ MiB به‌جای ۱۴.۷ MiB در هر جفت | ۱۸.۷ MiB به‌جای ۳۳.۲ MiB در هر جفت | کپی فقط از ناحیهٔ MV؛ تا ~۴۴٪ صرفه‌جویی در باندوید و VRAM کپی MV |
| رینگ HUDless ۶تکسچری (RGBA8) | ~۸۸ MiB | ~۱۹۹ MiB | با trim از ۲ تکسچر (~۲۹/۶۶ MiB) شروع و idle آزاد می‌شود؛ سقف همان ۶ است |
| کپی‌های FG بعد از خاموش‌کردن FG | قبلاً تا پایان اجرا می‌ماند | قبلاً تا پایان اجرا می‌ماند | بعد از ۱۰ ثانیه آزاد می‌شوند |

جمع صرفه‌جویی در سناریوی واقعی (1440p تا 4K، با/بدون FG و بسته به اینکه depthعنوان در رزولوشن رندر باشد یا full-size) از حدود **۱۰۰ MiB تا بیش از ۵۰۰ MiB** است (برآورد). این کاهش فشار VRAM روی کارت ۱۶ گیگابایتی در صحنه‌های سنگین RT/4K می‌تواند از texture eviction و افت FPS جلوگیری کند.

### برآورد FPS (برچسب: برآورد مبتنی بر سورس، نه اندازه‌گیری روی RX 6800 XT)

- **FSR 4.1.2 آپ‌اسکیل:** حذف تخصیص‌های Vec و سرباز CPU مسیر dispatch = **حدود ۱–۴٪** میانگین FPS؛ کیفیت/رندر‌اسکیل/شارپنینگ دست‌نخورده است. (هزینهٔ اصلی FSR 4.1.2 روی RDNA 2 داخل DLL رانتایم AMD است که در این پروژه قابل تغییر نیست.)
- **مسیر FSR Frame Generation (2x با FSR 3.1 + pacer لایه):** کوچک‌شدن کپی MV، حذف کپی/تخصیص‌های اضافی و آزادسازی VRAM = **حدود ۳–۸٪** میانگین FPS در صحنه‌های عادی و **۱۰–۳۰٪** در سناریوهای محدود به VRAM (4K/RT سنگین/بافت‌های پر) به‌صورت برآورد؛ این بازه دقیقاً همان هدف ۱۰–۳۰٪ برنامه است اما چون RX 6800 XT فیزیکی در دسترس نبود، عدد قطعی روی سخت‌افزار ثبت نشده و باید با روش پایین تأیید شود.
- **بدون کاهش کیفیت:** هیچ تغییری در `upscaler_mode`، `upscaler_sharpening`، `fsr_version` پیش‌فرض یا رزولوشن خروجی داده نشده است.

## ۴) سوییچ‌ها و برگشت

| سوییچ | پیش‌فرض Core 4 روی AMD | کار |
|---|---|---|
| `BOGDY_FSR_HUDLESS` | `on` (وقتی تنظیم نشده باشد) | کپی رنگ بدون HUD برای FG؛ `0`/`off` خاموش (رفتار قبلی), `on`/`1` روشن |
| `BOGDY_UPSCALER_PAUSE_RESET` | `on` (روی AMD) | reset تاریخچهٔ FSR بعد از توقف >۱ ثانیه؛ `0`/`off` خاموش |
| `BOGDY_FG_POOL_TRIM` | `on` (روی AMD) | آزادسازی کپی‌ها/رینگ idle؛ `0`/`off` خاموش |
| `BOGDY_FSR_INPUT_FIT` | `on` با FSR 4 | fit کردن description ورودی‌های بزرگ‌تر از رندر؛ `0` خاموش |
| `BOGDY_AMD_FSR_MASKS` | `off` با FSR 4 | نفرستادن ماسک‌های reactive/transparency به FSR 4؛ `on` رفتار قبلی |
| `BOGDY_FSR_VERSION` | `4` در settings پیش‌فرض | `3.1` برای A/B سریع‌تر/نرم‌تر |
| `BOGDY_FSR_FG_PROXY` | `0` در اسکریپت RX 6000 | `0` = pacer داخلی لایه (مسیر پایدار RX 6800 XT)؛ `1` = swap-chain AMD (تست/دیباگ) |

برای برگشت فقط برای یک اجرا:

```cmd
set BOGDY_FSR_HUDLESS=0
set BOGDY_UPSCALER_PAUSE_RESET=0
set BOGDY_FG_POOL_TRIM=0
CALL PLAY.cmd
```

یا برگشت کامل به بیلد Core 3 با جایگزینی `victory-amd.exe`/`build-info.json`/پوشه‌های `shader-replace*` طبق `ROLLBACK.md`. هیچ سوییچی کش شیدر، سیو یا `settings.ini` را عوض نمی‌کند.

## ۵) روش اندازه‌گیری روی RX 6800 XT

1. یک صحنهٔ ثابت (مثلاً مسیر مشخص در Night City، روز/شب ثابت، بدون تغییر آب‌وهوا) انتخاب کن و ۳ بار هر حالت را با کپ فریم ثابت اجرا کن.
2. با F9 یا لاگ، میانگین FPS، ۱٪ Low و VRAM را ثبت کن. خطوط مفید لاگ:
   - `FSR frame generation: context made ... version=3.1.x path=...`
   - `hudless copies, last ten seconds` (copies/tagged/missing/busy)
   - `frame generation: idle input copy pairs let go (BOGDY_FG_POOL_TRIM)`
   - `FSR check` هر ۳۰ ثانیه (رزولوشن رندر/آپ‌اسکیل و نسخهٔ FSR)
3. A/B:
   - `BOGDY_FSR_HUDLESS=1` در برابر `0` (ghosting HUD و هزینهٔ کپی)
   - `BOGDY_UPSCALER_PAUSE_RESET=1` در برابر `0` (ghosting بعد از منو/لودینگ)
   - `BOGDY_FG_POOL_TRIM=1` در برابر `0` (VRAM و FPS در صحنه‌های سنگین)
   - `BOGDY_FSR_VERSION=4` در برابر `3.1` (کیفیت/سرعت آپ‌اسکیل؛ Frame Generation همیشه FSR 3.1 روی RX 6800 XT می‌ماند)
4. اگر `path` لاگ چیزی جز FSR 3.1 fallback نشان داد، `provider` و `version` را در گزارش بنویس؛ اگر `hudless copies` عدد `missing` بالا داشت، `busy`/`others` را هم گزارش کن (نشانهٔ pipeline متفاوت UI یا کمبود تکسچر رینگ).

## فایل‌های تغییرکرده در این مرحله

- `patches/crates/bogdy-gpu/src/fsr_rdna2.rs` (جدید: پیش‌فرض‌ها، محاسبهٔ ناحیه/اندازه و مسیر provider با تست‌های واحد)
- `patches/crates/bogdy-gpu/src/fsr_inputs.rs` (حذف تخصیص Vec در هر dispatch)
- `crates/bogdy-gpu/src/hudless.rs` (پیش‌فرض HUDless و trim روی AMD؛ تست‌ها)
- `crates/bogdy-gpu/src/fsr.rs` (پیش‌فرض pause reset؛ آرایه‌های ثابت در dispatch)
- `crates/bogdy-gpu/src/dlssfg.rs` (کپی ناحیه‌ای MV، reset context تازه، trim پیش‌فرض، لاگ مسیر provider)
- `crates/bogdy-gpu/src/fsrfg.rs` (`vectors_size`، اعتبارسنجی `unfit_vectors`، descriptionهای fit‌شده، لاگ provider)
- `crates/bogdy-game/src/settings.rs` (متن راهنمای ردیف HUDless)
- `tools/patch-upstream.py`، `.github/workflows/build-core.yml`، `tools/package-core.ps1`
