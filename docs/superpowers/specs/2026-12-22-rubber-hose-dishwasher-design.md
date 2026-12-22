# Tasarım Dokümanı — Rubber Hose Anomali Bulaşıkçısı (`friendslop1`)

**Tarih:** 2026-12-22  
**Durum:** Onay Bekliyor (İnceleyici Kontrolünden Geçti)  
**Repo:** `https://github.com/keremcan534/friendslop1`  
**Ölçek:** Tam Proje (İlk Hedef: Milestone 1 — Modüler Dikey Dilim / Oynanabilir Prototip)

---

## 1. Niyet ve Amaç (Intent & Why)

Bu oyun, ilk bakışta 1930'ların sevimli ama tekinsiz **Rubber Hose Animation** çizgi film estetiğini taşıyan, yüzeyi kazıdıkça **Five Nights at Freddy's (FNAF)** tarzı panik ve korku ile **Papers, Please** tarzı geçim ve ahlaki baskıyı birleştiren tek oyunculu bir 2D korku/hayatta kalma oyunudur.

Oyuncu, gizemli bir restoranda bulaşık yıkayarak tabak başına para kazanır ve 60 günlük (4 mevsim × 15 gün) bir yıl boyunca değişen mevsimsel harcamalara (kışın ısınma, yazın klima elektriği gibi) rağmen evde bekleyen **eşini, kaynanasını ve 2 çocuğunu** geçindirmeye çalışır. Lavaboya düşen normal bulaşıkların arasına karışan **anomalik bulaşıklar**, bazen mini oyun şeklinde savaş, bulmaca, bilmece ya da dostça sohbet gerektirir; bazen de Alaaddin'in sihirli lambası gibi ovuştururken cin çıkaran ve riskli dilek seçenekleri sunan fırsatlara dönüşür.

**Oyuncunun masadan kalkarken taşımasını istediğimiz his:**  
Kalp çarpıntısı, korku, zaman baskısı ve çaresiz geçim hesabı. Tek bir yanlış hareket mutfakta korkunç bir sonuca yol açabilir; ama yavaş kalırsan akşam evdeki faturayı ödeyemezsin.

---

## 2. Hedefler, Hedef Dışı Olanlar ve Anti-Hedefler

### Hedefler (Goals)
- **İlk aşamada (Milestone 1 — Modüler Dikey Dilim):** Tamamen yapay zeka tarafından üretilmiş stilize 1930'lar görselleri, ses ipuçları ve kodla baştan sona oynanabilir, korku + geçim gerilimini gerçekten hissettiren bir Godot 4 (2D) prototipi kurmak.
- **5 anomali arketipinin tamamını kanıtlamak:** Prototipte savaş, bulmaca, bilmece, dostça sohbet ve Alaaddin'in lambası (cin dileği) mekaniklerinin her birinden en az 1 çalışan, bağımsız sahne bulunması.
- **AI-öncelikli Rubber Hose varlık boru hattı:** Tüm kod, 2D Rubber Hose görselleri, animasyonlar, sesler ve metinler yapay zeka tarafından üretilecek; dosya bırakma konvansiyonu + Godot `AnimationPlayer` squash-and-stretch/mürekkep shader'ı sayesinde görseller koda dokunmadan yükseltilebilecek.
- **Büyüyebilir veri tabanlı omurga:** 60 günlük 4 perdelik hikâye yılına, tekrar eden karakter arklarına, **Yıl 2+ Sonsuz Mod** döngüsüne, **TR + EN** çift dilli Steam çıkışına temel atacak temiz veri ve sahne mimarisi.

### Hedef Dışı Olanlar (Non-Goals — İlk Prototip İçin)
- 60 günün tamamının bitmiş senaryo ve diyalog içeriklerini ilk aşamada yazmak (ilk aşamada 60 günlük takvim + sonsuz döngü motoru kurulur, örnek günler/olaylar doldurulur).
- İlk prototipte gerçek Steamworks SDK derlemesi ve Steam mağaza entegrasyonu (yalnızca soyut `PlatformService` kancaları hazırlanır).
- Çok oyunculu (co-op / multiplayer) oynanış.

### Anti-Hedefler (Anti-Goals — Teknik Olarak Çalışsa Bile Başarısızlık Sayılacaklar)
- **Korkusuz "tıkla-temizle" angaryası:** Normal bulaşık yıkama sıkıcı bir tekrar hissi verir ve arka planda FNAF gerginliği hissedilmezse oyun amacını kaybeder.
- **İçerik tuzağı (500 ayrı animasyon bağımlılığı):** Her yeni gün/olay için baştan benzersiz çizim gerektiren katı yapı yerine tekrar eden karakter gövdeleri + veri tabanlı havuzlar kullanılmalıdır.
- **Adaletsiz jumpscare veya ölüm sarmalı kilitlenmesi:** Uyarı işareti vermeden gelen ölüm, gerçek zamanlı savaş ortasında savunulamayan çifte jumpscare, ya da 40. günde telafisiz iflas kilidi hedeflenen *Papers, Please* temposunu kırar.
- **Görsel-kod bağımlılığı:** Üretilen PNG/sprite varlıkları güncellendiğinde çarpışma kutularının veya oyun mantığının bozulması.

---

## 3. Kısıtlar (Constraints)

- **Oyun Motoru ve Kurulum [Karar]:** Godot 4 (2D, GDScript). Kullanıcının bilgisayarında Godot şu an kurulu değildir; geliştirme planının 1. adımında **Godot 4 kararlı (stable) Windows x64 sürümü** yapay zeka tarafından kurulup proje sabit bir 4.x sürümüne kilitlenecektir.
- **Tam AI Üretimi [Karar]:** Kod, 2D Rubber Hose sanat varlıkları, ses efektleri ve hikâye/bilmece metinlerinin tamamı yapay zeka destekli boru hattıyla üretilecektir.
- **Hedef Platform:** Steam (masaüstü PC — öncelik Windows; 16:9 temel çözünürlük `1920x1080` stretch scaling, fare odaklı + isteğe bağlı klavye kısayolları).
- **Dil ve Yerelleştirme [Kararımız]:** İlk günden **Türkçe + İngilizce (TR + EN)** çift dilli altyapı. Bilmece ve sohbetler birebir çeviriye zorlanmaz; her dilin kendi yerel veri havuzu (`data/locales/tr/`, `data/locales/en/`) bulunur. Kayıt dosyaları ham metin değil yalnızca sabit ID tutar. Yazı tipleri Türkçe karakterleri (`ğ ş ı İ ö ü ç`) eksiksiz destekler. Varsayılan dil Türkçe, ana menüden tek tıkla İngilizce'ye geçilebilir.
- **Ekip & Depo:** `https://github.com/keremcan534/friendslop1` (Private repo). Düz metin dosyalar ve ayrılmış klasör sınırlarıyla birden fazla kişi/oturum rahatça katkı verebilir.

---

## 4. Değerlendirilen Yaklaşımlar (Approaches)

### Motor Seçimi (2D kesinleştikten sonra)
- **Godot 4 (Seçilen):** 2D animasyon, yoğun *Papers, Please* arayüzleri (`Control`), sahne tabanlı mini oyunlar, 2D shader'lar (film greni/mürekkep), ücretsiz MIT lisansı, `GodotSteam` uyumu ve düz metin dosyalarıyla en yüksek AI geliştirme hızı nedeniyle seçildi.
- **Unity:** Cuphead'in motoru ve güçlü 2D ekosistemi var; ancak proje ağırlığı, derleme süresi ve UI ergonomisi bu kapsam için dezavantaj.
- **GameMaker:** 2D sprite oyunlarında çevik; ancak karmaşık fatura/aile arayüzleri daha zahmetli ve ticari/Steam sürümü lisans gerektiriyor.

### Prototip ve Mimari Yaklaşımları
1. **Modüler Dikey Dilim (Vertical Slice) — Seçilen Yaklaşım:**  
   Gerçek oyunun temiz mimarisi üzerine iki ana ekran (Bulaşıkhane + Akşam Aile Defteri), 5 anomali arketipinin tamamından 1'er çalışan örnek, 60 gün/4 mevsim/Sonsuz Yıllar veri motoru ve AI görsel/ses yükseltmesine hazır `VisualActor` slotları kurulur.  
   - *Artısı:* FNAF korkusu + Papers, Please aile baskısı çarpışması ilk günden test edilir; çöpe atmadan doğrudan tam oyuna büyütülür.  
   - *Eksisi:* Tek ekranlık basit bir demoya kıyasla ilk kurulumda daha fazla modül gerekir.
2. **Sadece Lavabo (Ultra-Hızlı Mekanik Testi):**  
   Yalnızca 3 dakikalık vardiya sahnesi ve 2 anomali kurulur; aile defteri, mevsimler ve kayıt sistemi ertelenir.  
   - *Artısı:* Lavabo hissini en hızlı test eder.  
   - *Eksisi:* Oyunun asıl farkını yaratan *Papers, Please* aile/fatura baskısı hiç hissedilmez.
3. **Önce 60 Günlük Tam İçerik & Editör Altyapısı:**  
   Oynanışı parlatmadan 60 günlük veri tabloları, içerik editörleri ve Steam kancaları kurulur.  
   - *Artısı:* İçerik üretimi erken başlayabilir.  
   - *Eksisi:* Oynanış kanıtlanmadan büyük altyapıya yatırım yapmak risklidir.

**Neden 1. Yaklaşım seçildi:** Hem oynanabilir bir prototip hızlıca ortaya çıkacak hem de 60 günlük hikâye + Sonsuz Mod için yüksek içerik ölçeklenebilirliği en baştan bozulmadan kurulacak.

---

## 5. Oyun Tasarımı (Kullanıcı Kararları vs. Bizim Kararlarımız)

> **Not:** Kullanıcının doğrudan belirlediği kararlar **[Karar]**, inceleyici kontrolü ve tasarım bütünlüğü için bizim belirlediğimiz (onayda değiştirilebilir) kararlar **[Kararımız]** etiketiyle işaretlenmiştir.

### 5.1. Vardiya Döngüsü — Bulaşıkhane Ekranı (FNAF + Bulaşık Hibriti)

- **Hibrit Gerilim Modeli [Karar]:** Ana odak lavabodaki tabak ve anomalilerdedir (böylece bilmece, dostça sohbet ve cin dileği nefes alır); ancak arka planda tırmanan tek bir **Mutfak Tehdidi** oyuncuyu sürekli tetikte tutar.
- **Ekran Yerleşimi [Kararımız]:**

```text
+-----------------------------------------------------------------------+
| [Gün 3 - İlkbahar | 21:40]      [Karanlık Servis Penceresi]   [₺ 42]  |
|                                  (Gözler / Gölgeler / Kepenk)         |
|  +-----------+       +---------------------------------+   +--------+ |
|  |  KİRLİ    |       | [Opsiyonel Yıl 2+ Yan Bozucu]   |   | TEMİZ  | |
|  |  BULAŞIK  |  -->  |     KÖPÜKLÜ LAVABO / TEZGAH     | ->|  RAF   | |
|  |  YIĞINI   |       |   (Normal tabak veya Anomali    |   |        | |
|  |  (Taşma!) |       |     mini oyunu / etkileşimi)    |   | [Zil]  | |
|  +-----------+       +---------------------------------+   +--------+ |
|  [Sünger / Fırça]    [Tehdit İpucu / Işık Titremesi]       [Menü]     |
+-----------------------------------------------------------------------+
```

- **Normal Bulaşık Yıkama [Kararımız]:**
  - Kirli yığından yeni tabak lavaboya gelir (veya oyuncu tıklar).
  - Oyuncu fareyle süngeri tabağın üstünde gezdirip kir lekelerini temizler (hızlı, dokunsal ve kas hafızası yapan bir hareket).
  - Temizlik eşiğine (%95+) ulaşınca tabak temiz rafa geçer ve **tabak başına ücret** kasaya eklenir.
- **Arka Plan Mutfak Tehdidi ve Anomali Etkileşim Kuralları [Kararımız]:**
  - Tehdit 0–100 arası tırmanır; üç kaynak besler: (1) kirli yığının kritik yüksekliği aşması, (2) anomalilerde oyalanmak, (3) yanlış cevap / kızdırılan anomali.
  - **Kademeli Uyarılar (Adil Gerilim):**
    - *Seviye 1 (0–34):* Sakin mutfak uğultusu, hafif buhar.
    - *Seviye 2 (35–69):* Servis penceresinden tabak şıngırtısı, karanlıkta beliren karikatür gözler, lamba cızırtısı.
    - *Seviye 3 (70–99):* 1930'lar mürekkep titremesi, servis penceresinde uzanan gölge/pençe, hızlı kalp atışı ve tırmalama sesi.
    - *Seviye 4 (100 — Jumpscare):* Tam ekran Rubber Hose korku saldırısı + keskin ses.
  - **FNAF Karşı Hamlesi ve Anomali Sırasında Erişim:**
    - Üstteki **Servis Penceresi Kepengi / Zil** her zaman görünürdür; anomali panelleri ekranın üstünü kapatmayan, kilitsiz (non-blocking) lavabo katmanında açılır.
    - `chat`, `riddle`, `puzzle` sırasında arka plan tehdidi akmaya devam eder ve oyuncu istediği an 2–3 saniyeliğine üstteki kepengi indirip zili çalarak tehdidi geri itebilir (anomalinin diyalogu/bulmacası sıfırlanmaz, yalnızca değerli mesai saniyesi harcanır).
    - `combat` (gerçek zamanlı savuşturma) ve `genie` (cin dileği) sırasında arka plan tehdidi **%90 tavanında duraklar** (100'ü geçip adaletsiz ikili jumpscare yaratmaz); anomali bittiği anda kaldığı yerden devam eder. Savaşta 3 ısırık yersen savaşın kendi jumpscare'i tetiklenir.
- **Jumpscare Sonucu [Karar + Kararımız]:**
  - Tüm 60 günlük ilerleme sıfırlanmaz **[Karar]**.
  - Jumpscare anında vardiya sona erer; oyuncu kalan mesai kazancını kaybeder ve akşam defterine **Kırık Tabak / Hastane Cezası** zorunlu olarak işlenir (ücretsiz "hemen günü baştan dene" istismarı yoktur; ceza ve kovulma riski gerçek kalır) **[Kararımız]**.

### 5.2. Beş Anomali Arketipi (Veri ve Sahne Tabanlı)

Tüm anomaliler ortak bir `AnomalyBase` sahne sözleşmesini uygular (`resolved(result)` sinyali: ücret/bahşiş, tehdit değişimi, özel durum etkisi veya anlık jumpscare). Her arketip bağımsız sahnedir, içeriği dil-ayrımlı JSON/Resource dosyalarından gelir:

1. **Savaş Anomalisi (`combat`) [Karar]:**  
   - *Prototip Örneği [Kararımız]:* **Dişli Tencere (Chomping Pot).** Tencere saldırmadan önce karikatür uyarı pozu verir. Oyuncu saldırı anında sağ tık/boşlukla savuşturur (parry), sersemlediği pencerede süngerle üzerindeki lanetli kiri kazır. 3 ısırık yerse jumpscare tetiklenir.
2. **Bulmaca Anomalisi (`puzzle`) [Karar]:**  
   - *Prototip Örneği [Kararımız]:* **Mühürlü Göz Tabağı (Sealed Eye Plate).** Tabağın üzerinde 3–4 mürekkep sembolü ve kenarda görsel ipucu (gözlerin baktığı sıra) vardır. Doğru sırada temizlenirse mühür çözülür ve yüksek ücret verir; yanlış sembol tehdidi sıçratır.
3. **Bilmece Anomalisi (`riddle`) [Karar]:**  
   - *Prototip Örneği [Kararımız]:* **Fısıldayan Çaydanlık (Whispering Kettle).** Buhar çıkararak kısa, tekinsiz bir bilmece sorar (3 seçenek). Doğru cevap cömert bahşiş verir; yanlış cevap tehdidi sertçe artırır veya ikinci yanlışta jumpscare tetikler.
4. **Dostça Sohbet Anomalisi (`chat`) [Karar]:**  
   - *Prototip Örneği [Kararımız]:* **Dertli Çatlak Kupa (Lonely Cracked Mug).** 2–3 turluk empati gerektiren sohbet açar. Doğru yanıtlar ilişki puanını (`anomaly_affinity`) artırır, ekstra bahşiş ve tehdit yavaşlatma verir; kaba/aceleci yanıtlar kupayı kırar ve tehdit üretir. Sohbet sürerken mesai saati ve arka plan tehdidi akmaya devam eder.
5. **Fırsat / Risk Anomalisi — Alaaddin'in Sihirli Lambası (`genie`) [Karar]:**  
   - *Prototip Örneği:* Lamba lavaboya geldiğinde oyuncu **süngerle ovuşturur**. Ovuşturma tamamlanınca Rubber Hose tarzı **Cin** dumanla çıkar ve 3 seçenekli dilek sunar:
     - *Örn. 1:* "Kasayı Doldur" (ekstra para),
     - *Örn. 2:* "Bu Akşamın Faturasını Sil" (mevsimsel gider 0),
     - *Örn. 3:* "Mutfaktaki Karanlığı Sustur" (vardiya sonuna kadar tehdit dondurma).
   - Cin dileği değerlendirip **Kabul**, **Ret** (alaycı gülüşle gider, sadece zaman yanar) veya **Bedelli Kabul / Maymun Pençesi** (dilek gerçekleşir ama örn. ertesi gün ekstra anomali/lanet gelir) sonucunu verir **[Karar + Kararımız]**.

### 5.3. Akşam Ev / Aile Defteri & 60 Gün / 4 Mevsim Ekonomisi

- **Takvim Yapısı [Karar]:** 1 Yıl = **60 Gün**, 4 Çeyrek (Mevsim × 15 Gün):
  - **İlkbahar (Gün 1–15):** Alışma dönemi, temel faturalar, ilk anomaliler.
  - **Yaz (Gün 16–30):** **Klima elektriği** gideri, bunaltıcı tempo, elektrik kesintisi riski.
  - **Sonbahar (Gün 31–45):** Çocukların okul/hastalık giderleri, restoran sırrı ve taraf seçimi.
  - **Kış (Gün 46–60):** Ağır **ısınma gideri**, soğuk mutfak, en tehlikeli anomaliler ve yıl sonu finali.
- **Evdeki Aile Üyeleri [Karar]:** **Eş**, **Kaynana**, **Büyük Çocuk**, **Küçük Çocuk**.
  - Her bireyin ayrı **Sağlık (0–100)**, **Açlık** ve **Moral/Sıcaklık** durumu vardır **[Kararımız]**.
- **Bütçe Seçimi ve Triage Kuralları [Kararımız]:**
  - **Ev Geneli Kalemler:** Kira Payı (evet/hayır), Mevsimsel Fatura — Isınma/Klima (evet/hayır) ve Yemek (**Tam Porsiyon / Yarım Porsiyon / Yok** kademeli seçici).
  - **Kişi Bazlı Kalemler:** **İlaç / Özel İhtiyaç** hasta veya kritik durumdaki aile üyelerinin yanında ayrı ayrı işaretlenir (para daraldığında "kaynanaya mı, küçük çocuğa mı ilaç alayım?" ikilemini yaratır ama 4 kişi için aşırı kalabalık olmaz).
- **Sağlık 0, Yenilgi (Game Over) ve Kayıt Zaman Çizelgesi [Kararımız]:**
  - Bir aile üyesinin sağlığı 0'a inerse grafik ölüm yerine **"Ağır Hastalık / Hastaneye Kaldırıldı"** durumuna geçer (ek günlük hastane baskısı ve ağır moral düşüşü doğurur; tedavi edilmezse evi terk etme / dağılma riski büyür).
  - **Game Over Koşulları:** Aynı anda 2+ aile üyesinin kritik/terk durumuna düşmesi (**Aile Dağıldı**) veya art arda 3 başarısız vardiya / aşırı borç (**Kovuldun**).
  - **Kayıt Zaman Çizelgesi (*Papers, Please* Timeline Rewind):** `SaveManager` her günün başında değişmez anlık kayıt alır (`user://saves/slot_1/day_001.json` ...). Oyuncu Game Over olduğunda veya çıkmaza girdiğinde zaman çizelgesinden dilediği önceki bir günün sabahına geri sarabilir — 40 günlük emek boşa gitmez ve ölüm sarmalına kilitlenmez.

```text
+-----------------------------------------------------------------------+
|  GÜN 3 SONU — İLKBAHAR (Yıl 1)                      Mevcut Para: ₺68  |
+----------------------------------+------------------------------------+
|  GELİR & CEZALAR                 |  AİLE DURUMU & İLAÇ SEÇİMİ         |
|  Yıkanan Tabak (14 × ₺4)   +₺56  |  [Eş]      Sağlık ███░ Moral ███   |
|  Anomali Bahşişi           +₺12  |  [Kaynana] Sağlık █░░░ [ ] İlaç ₺16|
|  Kırık Tabak / Hastane      -₺0  |  [Çocuk 1] Sağlık ███░ Moral ███   |
|  ------------------------------  |  [Çocuk 2] Sağlık ██░░ Moral ██░   |
|  EV GİDERLERİ                    |                                    |
|  [x] Kira Payı             -₺20  |  AKŞAM OLAYI / HİKÂYE KARTI        |
|  Yemek: (•)Tam ₺24 ( )Yarım ₺12  |  "Kaynana: Kalorifer yine tıkır    |
|  [ ] Isınma / Klima        -₺15  |   ediyor, yarın soğuyacak."        |
|                                  |  [Seçim varsa burada görünür]      |
|  [Geçmiş Güne Sar]               |             [ ERTESİ GÜNE GEÇ >> ] |
+----------------------------------+------------------------------------+
```

### 5.4. 3 Katmanlı Hikâye, Teslim Yüzeyleri & Sonsuz Yıllar Yapısı

- **Hikâye + Sonsuz Mod Bağlantısı [Karar — Seçenek A + Kararımız]:**
  - **Yıl 1 (Gün 1–60) — 4 Perdelik Ana Hikâye:**
    - *İlkbahar (1–15):* İşe alışma, ilk çatlaklar, şefin baskısı.
    - *Yaz (16–30):* Klima faturası, konuşan tabaklar, eski bulaşıkçıların gizli notları.
    - *Sonbahar (31–45):* Okul/hastalık masrafları; dost anomaliler ile şef/patron arasında *Papers, Please* tarzı taraf seçimi.
    - *Kış (46–60):* Ağır ısınma gideri, en sert anomaliler ve 6–8 farklı final.
  - **Hikâye Olaylarının Teslim Yüzeyi [Kararımız]:** Ekstra 3. ekran eklenmez; mevcut iki ekran korunur:
    1. *Vardiya Başı Servis Notu:* Mesai başlarken tezgaha düşen tek kartlık şef emri / eski bulaşıkçı notu / gizli anomali talebi (`story_flags` günceller) + vardiya içi özel hikâye tabakları.
    2. *Akşam Defteri Olay Kartı:* Sağ sütundaki aile ve hikâye seçim kartı.
  - **Mevsim Sonu Dükkanı / Yükseltmeler [Kararımız]:** Yıl 1'den itibaren **her 15 günlük mevsim sonunda** (Gün 15, 30, 45, 60...) açılır (daha hızlı sünger, anomali uyarı zili, ev yalıtımı, klima verimliliği, ecza dolabı).
  - **Gün 60 → Yıl 2+ Sonsuz Sözleşme Geçişi [Kararımız]:**
    - 60. günde hayatta kalma sonlarından birine ulaşan oyuncu aynı kayıt ve yükseltmelerle doğrudan **Yıl 2 (Gün 61+)** olarak devam edebilir.
    - 60. güne ulaşmak (veya herhangi bir son görmek) ayrıca ana menüde bağımsız **Sonsuz Sözleşme** modunu açar.
  - **Yıl 2+ Çift Anomaliler ve Tırmanma [Karar + Kararımız]:**
    - Enflasyon/kira artışı, ekstrem hava olayları (*Büyük Don* → 2x ısınma, *Elektrik Kesintisi* → karanlık vardiya), günlük **Şef Kuralları** ("Sıcak su yok", "VIP Anomali Gecesi").
    - **Çift Anomali Mimarisi [Kararımız]:** Tek birincil lavabo yuvası bozulmaz; Yıl 2+ çift anomaliler ya **lavabo üst/yanındaki kilitsiz Yan Bozucu şeridinden** (bir tabağı yıkarken yan tezgahdan laf atan/tehdit yükselten ikinci anomali) ya da **iki aşamalı melez tabaklardan** (örn. bilmecesi yanlış bilinince anında savaşa dönüşen tabak) oluşur.
- **İçerik Çarpanı [Kararımız]:** 10–15 tekrar eden "müdavim" Rubber Hose anomali karakteri + 4 aile üyesinin diyalog arkları + dil-ayrımlı JSON bilmece/sohbet/dilek/olay havuzları + ilişki belleği (`GameState.anomaly_affinity`, `GameState.story_flags`).

---

## 6. Teknik Mimari ve AI Sanat Boru Hattı (Godot 4)

### Klasör Yapısı
```text
res://
├── art/
│   ├── sprites/             # AI üretimi şeffaf PNG kareleri/parçaları (<entity>/<state>_01.png)
│   ├── backgrounds/         # AI üretimi 1930'lar mutfak, lavabo, akşam masası sahneleri
│   ├── ui/                  # Sepya defter, damga, buton, ikon görselleri
│   └── shaders/             # 1930'lar film greni, vinyet, mürekkep titremesi
├── audio/
│   ├── sfx/                 # Sünger, su, zil, tabak kırılması, savuşturma, jumpscare
│   └── ambience/            # Mutfak uğultusu, fısıltı, kalp atışı
├── data/
│   ├── locales/
│   │   ├── tr/              # Türkçe bilmece, sohbet, dilek, aile notu, UI metinleri
│   │   └── en/              # İngilizce yerel bilmece, sohbet, dilek, aile notu, UI metinleri
│   ├── seasons/             # 4 mevsim ekonomi & hava olayı tanımları
│   ├── anomalies/           # Anomali kimlikleri, ağırlıkları, ödül/ceza dengeleri
│   ├── family/              # Eş, kaynana, 2 çocuk temel profilleri
│   └── modifiers/           # Günlük şef kuralları & mevsim sonu yükseltmeleri
├── scenes/
│   ├── main/                # Ana menü, MainFlow akış yöneticisi, zaman çizelgesi, geçişler
│   ├── actors/              # VisualActor (dosya-bırakma + Rubber Hose bounce/shader sarmalayıcı)
│   ├── shift/               # Bulaşıkhane sahnesi, lavabo, servis penceresi, yan bozucu, jumpscare
│   ├── anomalies/           # AnomalyBase + 5 arketip sahnesi (combat/puzzle/riddle/chat/genie)
│   └── home/                # Akşam aile & fatura defteri, mevsim sonu dükkanı
└── scripts/
    ├── autoload/            # GameState, SaveManager, AudioManager, ContentDB, LocalizationService, PlatformService
    └── systems/             # ThreatController, EconomyCalculator, EndlessScaler
```

### AI Rubber Hose Varlık Sözleşmesi (`VisualActor`)
- Tüm karakterler, tabaklar ve anomaliler ortak bir `VisualActor` bileşeni üzerinden render edilir; çarpışma/tıklama alanları ve kir maskesi sabit mantıksal kutulara bağlıdır (PNG boyutu veya kare sayısı değişse de mekanik bozulmaz).
- **Dosya-Bırakma Konvansiyonu:** `res://art/sprites/<entity_id>/<state>_01.png`, `_02.png`... (ör. `chomping_pot/idle_01.png`, `chomping_pot/telegraph_01.png`). `VisualActor` ilgili klasördeki kareleri otomatik okuyup Godot `AnimationPlayer` ile **Rubber Hose squash-and-stretch, ritmik salınım ve mürekkep titreşim shader'ı** uygular — böylece az sayıda AI karesiyle bile canlı 1930'lar çizgi film hareketi yakalanır.
- Milestone 1'de ilk olarak temiz, tutarlı 1930'lar görselleri (AI üretimi + prosedürel yedek) ve temel sentezlenmiş seslerle çalışan tam boru hattı kurulur; sonradan tüm karakterler aynı klasör yapısında daha zengin AI kareleriyle koda dokunmadan güncellenebilir.

### Milestone 1 (Modüler Dikey Dilim) Kesin Teslim Kapsamı
1. **Godot 4 Kurulumu & Proje İskeleti:** Sabit Godot 4.x sürümü kurulumu, temiz 2D proje yapılandırması ve başlangıç testi.
2. **Ana Menü, TR/EN Dil Seçici & Zaman Çizelgesi Kaydı:** Yeni Oyun, Devam Et, Geçmiş Güne Sar (Timeline), TR/EN dil geçişi ve test amaçlı **Mevsim/Gün Önizleme** seçici (kış/yaz/sonsuz yıl ölçeklemesini hızlı test için).
3. **Bulaşıkhane Vardiyası:** Normal tabakları süngerle ovalama, tabak başına kazanç, mesai sayacı, vardiya başı tek kartlık servis notu, arka planda yükselen mutfak tehdidi, 3 kademeli ses/görsel uyarı, kepenk/zil karşı hamlesi, opsiyonel Yıl 2+ yan bozucu şeridi ve tam ekran jumpscare + zorunlu ceza akışı.
4. **5 Anomali Arketipinin 5'i de Oynanabilir:** Dişli Tencere (`combat`), Mühürlü Göz Tabağı (`puzzle`), Fısıldayan Çaydanlık (`riddle`), Dertli Çatlak Kupa (`chat`) ve Alaaddin'in Sihirli Lambası (`genie` — ovuşturma + 3 dilek + kabul/ret/bedelli kabul).
5. **Akşam Ev / Aile Defteri & Mevsim Sonu Dükkanı:** Eş, kaynana, 2 çocuk durum takibi, akşam olay kartı, ev giderleri + kişi bazlı ilaç seçimi, ağır hastalık/kovulma Game Over akışı ve 15. gün sonu yükseltme dükkanı.
6. **60 Gün & Sonsuz Yıllar Motoru:** 4 mevsimlik ekonomi, Gün 60 geçişi, Yıl 2+ enflasyon/ekstrem hava/mutatör ölçeklemesi veri tabanlı olarak çalışır durumda.
7. **1930'lar Atmosfer Katmanı:** AI destekli sepya/mürekkep Rubber Hose görselleri + ekran üstü film greni/vinyet 2D shader + ses ipuçları.

---

## 7. Geliştiriciye Bırakılanlar (What's Left to the Builder)

- Godot 4 kararlı Windows x64 sürümünün indirme/kurulum yöntemi ve sürüm numarasının proje dosyasına sabitlenmesi.
- Başlangıç nakdi, tabak başına taban ücret, mevsimsel fatura katsayıları ve tehdit artış/düşüş eğrisinin başlangıç denge sayıları (`.tres`/`.json` dışa açık konfigürasyon olarak).
- Sünger temizleme kapsama algılama algoritması (ızgara hücresi veya maske tabanlı hızlı 2D hesaplama).
- Geçici/ilk AI görsellerinin ve temel ses efektlerinin üretim/sentezleme araçları.
- Alt bileşen sınıf adları, sinyal imzaları ve Steamworks için soyut `PlatformService` arayüz detayları.
