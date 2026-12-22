# Imperial Eye Arayüz Paketi (`art/ui/imperial_eye/`)

**Yedek paket.** Imperial Eye projesinden kalan arayüz görselleri ihtiyaç olursa diye burada durur. Oyun bunları kullanmaz ve hiçbir sahneye bağlı değildir.

Toplu önizleme: [parçalar](ui_kit/preview_parts.jpg), [çerçeve ve düğmeler](ui_kit/preview_skins.jpg), [ikonlar](ui_kit/preview_icons.jpg).

## Klasörler

| Klasör | İçerik |
|---|---|
| `skin/` | Panel çerçevesi, düğme durumları, başlık şeridi, giriş yuvası, panel dokusu (altın kenarlı) |
| `skin/bronze`, `silver`, `steel`, `verdigris` | Aynı setin diğer metal renkleri |
| `skin/acik`, `skin/*-acik` | Aynı setin açık renkli sürümleri |
| `skin/kat`, `skin/taraf` | Renkli düğme zeminleri |
| `parts/`, `parts3d/` | Onay kutusu, radyo, kaydırıcı, açma/kapama, ilerleme çubuğu dolguları, gösterge |
| `clock/`, `clock2/`, `clock3/`, `clock4/` | Takvim, kadran, ibre, oynat/duraklat, hız düğmeleri, kollar (vardiya sayacı için uygun) |
| `crest/` | Kabartma köşe süsü, ayraç, arma |
| `seal/` | Mum mühürler ve damga |
| `paper/`, `wallpaper.jpg`, `vignette/` | Parşömen, duvar kâğıdı, gravür çizimler (aile defteri için uygun) |
| `event/`, `war/`, `boot/`, `crisis/`, `menu/` | Olay fotoğrafları, madalyonlar, arka planlar, yanan küre, menü levhası |
| `icons/` | `ui-art` (genel arayüz), `budget`, `laws`, `emblems`, `traits`, `tabs-flat`, `tabs-medal` |
| `tabs/` | Üzerinde İngilizce yazı olan sekme levhaları. Yazı görselin içindedir, TR/EN çevrilemez; yerine boş bir levha ve `Label` kullanın. |

## Türkçe dosya adları

| Ad | Anlamı |
|---|---|
| `cerceve`, `bilgi-cerceve` | Panel çerçevesi, bilgi kutusu çerçevesi |
| `baslik`, `yuva`, `panel-doku` | Başlık şeridi, giriş yuvası, döşenebilir panel dokusu |
| `dugme` | Düğmenin normal hâli |
| `dugme-ustunde`, `dugme-basili`, `dugme-kapali` | Godot `Button`: `hover`, `pressed`, `disabled` |
| `dugme-secili`, `dugme-tehlike` | Seçili düğme, tehlikeli işlem düğmesi |

## Godot'da kullanım

Çerçeve ve düğmeler `StyleBoxTexture` ile kenarları bozulmadan esner. Imperial Eye'daki kenar payları: `cerceve` için **52 px**, `dugme*` ve `yuva` için **16 px**.

```gdscript
var box := StyleBoxTexture.new()
box.texture = load("res://art/ui/imperial_eye/skin/dugme.webp")
box.set_texture_margin_all(16)
button.add_theme_stylebox_override("normal", box)
```

`StyleBoxTexture` kenarı küçültmeden çizer. Bu yüzden `cerceve` küçük panellerde kalın durur; büyük panellerde kullanın.
