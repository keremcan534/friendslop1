# Köpük ve Gölge — 1933 Bulaşıkhanesi (`friendslop1`)

**Godot 4.8 (2D)** üzerinde geliştirilmiş, **1930'lar Rubber Hose Animation** sanat tarzında, **FNAF** korku/panik gerilimini **Papers, Please** geçim ve aile hayatta kalma baskısıyla birleştiren tek oyunculu Steam oyunu (Milestone 1 — Modüler Dikey Dilim).

## Özellikler (Milestone 1)
- **Hibrit Bulaşıkhane Vardiyası:** Fareyle süngeri tabakların üstünde gezdirerek bulaşık yıkama, tabak başına kazanç, mesai sayacı, vardiya başı servis notları ve üstteki karanlık servis penceresinde tırmanan arka plan mutfak tehdidi (**Kepengi Çek & Zili Çal** FNAF karşı hamlesi + tam ekran jumpscare).
- **5 Oynanabilir Anomali Arketipi:**
  1. **Dişli Tencere (`combat`):** Saldırı pozunda Sağ Tık / Boşluk ile savuştur, sersemleyince süngerle kazı (3 ısırık = jumpscare).
  2. **Mühürlü Göz Tabağı (`puzzle`):** Gözlerin gösterdiği mühür sırasını doğru temizle.
  3. **Fısıldayan Çaydanlık (`riddle`):** TR ve EN yerel bilmece havuzu (2. yanlış = jumpscare).
  4. **Dertli Çatlak Kupa (`chat`):** Dostça sohbetle ilişki puanı (`anomaly_affinity`) ve tehdit yavaşlatma kazan; sohbet uzadıkça arka plan tehdidi akmaya devam eder.
  5. **Alaaddin'in Sihirli Lambası (`genie`):** Süngerle ovuştur → Rubber Hose Cin çıkar → 3 dilek (*Kasayı Doldur*, *Mevsim Faturasını Sil*, *Karanlığı Sustur*) + **Kabul / Ret / Bedelli Kabul (Maymun Pençesi)** sonuçları.
- **Akşam Aile Defteri & 60 Gün / 4 Mevsim + Sonsuz Yıllar:** Eş, Kaynana, Büyük Çocuk ve Küçük Çocuk; kira, yemek (Tam/Yarım/Yok), mevsimsel faturalar (Yaz klima elektriği, Kış ısınma gideri), kişi bazlı ilaç seçimi, *Papers, Please* **Zaman Çizelgesi Geri Sarma**, 15. gün sonu **Mevsim Dükkanı** ve Gün 60 sonrası **Yıl 2+ Sonsuz Sözleşme** (enflasyon, ekstrem hava, şef kuralları, yan tezgah bozucusu).
- **Çift Dil (TR + EN):** Varsayılan Türkçe, ana menüden tek tıkla İngilizce.

## Çalıştırma
**Godot 4.8-stable** gereklidir. Komutları depo kök klasöründen çalıştırın (`godot` sistem `PATH` değişkeninde tanımlı değilse kendi bilgisayarınızdaki Godot 4.8 yürütülebilir dosyasının — Windows'ta headless testler için `_console.exe` — yolunu kullanın):

**Oyunu Başlatmak İçin:**
```sh
godot --path .
```

**Godot Editöründe Açmak İçin:**
```sh
godot --editor --path .
```

**Headless Otomatik Testleri Çalıştırmak İçin:**
```sh
godot --headless --path . --script res://tests/test_runner.gd
```

**Sadece Regresyon Testlerini Çalıştırmak İçin:**
```sh
godot --headless --path . --script res://tests/test_runner.gd -- --suite test_review_fixes
```

## Kontroller
- **Sol Tık Sürükle:** Tabak veya Sihirli Lamba ovuşturma.
- **Sağ Tık / `Space`:** Dişli Tencere savaşında savuşturma (Parry).
- **`Esc`:** Zaman çizelgesi penceresini kapatma / Ana Menüye dönme.
- **Hızlı Mevsim Önizleme:** Ana menüden doğrudan İlkbahar (Gün 1), Yaz Klima (Gün 16), Sonbahar (Gün 31), Kış Isınma (Gün 46), Final (Gün 60) veya Sonsuz Yıl 2 (Gün 61) başlatılabilir.

## Dokümantasyon
- Katkı & AI Ajan Kuralları: `AGENTS.md`
- Güncel Durum: `STATE.md`
- Değişiklik Geçmişi: `HISTORY.md`
- Tasarım Dokümanı: `docs/superpowers/specs/2026-12-22-rubber-hose-dishwasher-design.md`
- Uygulama Planı: `docs/superpowers/plans/2026-12-22-milestone-1-vertical-slice.md`
- Görsel Değiştirme Rehberi: `docs/ART_SWAP_GUIDE.md`
- 3D Bulaşıkhane Sahnesi: `scenes/shift/dishroom_view.tscn` (Godot'da F6 ile tek başına açılır). Kaynağı `tools/blender/dishroom.blend`, katmanları yeniden üretmek için:
  ```sh
  blender -b --factory-startup -P tools/blender/build_dishroom.py
  ```