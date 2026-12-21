# LEGO DC Super-Villains — iOS Native Build (nxnative)

مشروع بناء نسخة **LEGO DC Super-Villains** (نسخة Nintendo Switch) لتعمل بشكل أصلي (Native ARM64 + Metal) على **iPhone 17 (iOS 26+)** باستخدام أداة [`seedds/nxnative`](https://github.com/seedds/nxnative) و**GitHub Actions (`xcode-27`)**.

> ⚠️ **تنبيه مهم:** هذا المستودع لا يحتوي على أي ملفات ألعاب أو مفاتيح تشفير (`prod.keys`). ملف `.gitignore` يمنع رفعها عن طريق الخطأ. يُنصح بجعل هذا المستودع **Private**.

---

## المتطلبات
* **الآيفون:** iPhone 17 (أو أي آيفون بمعالج A17 Pro فأعلى) بنظام **iOS 26+**.
* **ملفاتك المحلية على Windows:**
  * ملف اللعبة الأساسي `.nsp`
  * ملف المفاتيح `prod.keys`
* أداة تثبيت `.ipa` على الآيفون تدعم صلاحية **`Increased Memory Limit`** (مثل **Sideloadly** أو **AltStore** أو **SideStore**).

---

## خطوات البناء والتثبيت

### 1. أضف `prod.keys` كـ Secret في GitHub (آمن ولا يظهر في السجلات)
1. افتح مستودعك على GitHub → **Settings** → **Secrets and variables** → **Actions**.
2. اضغط **New repository secret**.
3. الاسم (Name): `PROD_KEYS`
4. القيمة (Secret): انسخ كامل محتوى ملف `prod.keys` والصقه هنا، ثم اضغط **Add secret**.

### 2. ارفع ملف `.nsp` مؤقتاً على رابط تحميل مباشر
بسبب أن حجم اللعبة `~11.7 GB` ولا يمكن رفعه داخل Git، ارفع ملف الـ `.nsp` على خدمة تخزين خاصة مؤقتة تعطيك **رابط تحميل مباشر** (مثل Cloudflare R2 أو Google Drive أو Pixeldrain أو Buzzheavier).

### 3. شغّل البناء من GitHub Actions
1. افتح تبويب **Actions** في GitHub → اختر **`Build LEGO DC Super-Villains iOS IPA (nxnative)`**.
2. اضغط **Run workflow**:
   * **`nsp_url`**: الصق رابط التحميل المباشر لملف الـ `.nsp`.
   * **`survey_only`**:
     * يُنصح أول مرة بتشغيله على `true` (ياخذ دقائق قليلة) للتأكد من قبول المفاتيح والملف وقراءة تقرير `survey.md`.
     * بعدها شغّله على `false` لبناء الـ **`.ipa`** الكامل (ياخذ تقريباً 30–60 دقيقة).
   * **`gpu_pso`**: اتركه `none` لأسرع بناء وأصغر حجم (الآيفون يبنيها أول مرة تشغل اللعبة)، أو اختر `g18p` لتجهيز كاش معالج A19 (iPhone 17) مسبقاً داخل الـ IPA.
   * **`build_win_extractor`**: اتركه `true` عشان يبني لك أداة `nx_extract.exe` لويندوز.
   * **`publish_release`**: اتركه `true` عشان يرفع لك الملفات في **Releases** (يدعم ملفات حتى 2 GB).

### 4. حمّل الـ `.ipa` و `nx_extract.exe`
بعد انتهاء البناء، افتح قسم **Releases** في الريبو وحمّل:
1. ملف الـ **`.ipa`** (حجمه صغير لأننا بنيناه بوضع `--romfs separate`).
2. ملف **`nx_extract.exe`**.
3. انسخ سطر **`romfs_identity.txt`** (يظهر في وصف الـ Release).

### 5. استخرج `romfs.img` محلياً على جهازك Windows (بدون إعادة تحميل 11.7 GB!)
ضع `nx_extract.exe` في نفس مجلد هذا المشروع وشغّل الأمر التالي في PowerShell:

```powershell
.\extract_romfs.ps1 -ExpectedIdentity "الصق سطر DMROMFSID1 هنا"
```

سيقوم السكربت باستخراج ملف `romfs_out\romfs.img` محلياً خلال دقيقتين تقريباً والتأكد من تطابقه 100% مع الـ `.ipa` المبني على GitHub.

### 6. التثبيت على iPhone 17
1. ثبّت ملف الـ `.ipa` على الآيفون باستخدام **Sideloadly** أو **AltStore** أو **SideStore** — **وتأكد من تفعيل خيار `Increased Memory Limit`**.
2. وصّل الآيفون بالكمبيوتر وافتح تطبيق **Apple Devices** (أو iTunes / 3uTools / iMazing) → **Files (مشاركة الملفات)** → اختر تطبيق **LEGO DC Super-Villains**.
3. انسخ ملف `romfs_out\romfs.img` إلى داخل مجلد **`Documents`** الخاص بالتطبيق (تأكد أن اسمه `romfs.img` بحروف صغيرة).
4. شغّل اللعبة واستمتع!

---

## ملاحظات التصحيح (إذا ظهر خطأ عند أول تشغيل)
بما أن *LEGO DC Super-Villains* لم يُضف لها بروفايل رسمي في `nxnative` بعد، سيقوم الـ Workflow بحفظ `survey.md` و `provisional_game.tsv` و `build_logs.tar.gz` في الـ Artifacts. يمكنك تعديل البروفايل ووضعه داخل مجلد `custom_profiles/<TITLE_ID>/` وسيتم تطبيقه تلقائياً في البناء القادم.
