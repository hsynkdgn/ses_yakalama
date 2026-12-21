# ses_yakalama

GoPro uçuş kayıtlarından pilot konuşmalarını ve pilot sustuğunda mikrofondan
gelen kabin gürültüsünü bulup, kontrol ettiğiniz aralıkları ayrı WAV
dosyaları olarak çıkaran MATLAB araçları.

Gelen telsiz yayınları (kule, diğer istasyonlar) `radio_rx` olarak ayrıca
işaretlenir. Varsayılan olarak bunlar çıkarılmaz.

## Gerekenler

- MATLAB R2022b veya sonrası, Signal Processing Toolbox (`resample` için)
- Windows'ta MP4 sesi doğrudan okunur. Okunamazsa [ffmpeg](https://ffmpeg.org)
  kurun ve PATH'e ekleyin.

## Hızlı başlangıç

1. Videoları `data/raw/` klasörüne koyun. Aynı kaydın bütün GoPro bölümleri
   (`GH010123.MP4`, `GH020123.MP4`, ...) aynı klasörde olsun.
2. MATLAB'da proje klasörüne geçin ve `runPipelineExample.m` dosyasını açın.
   Bölümleri sırayla çalıştırın. Aynı adımlar komut olarak:

```matlab
setupProject
wav = convertVideoToWav('data/raw/GH010123.MP4');   % bölümler tek WAV'a birleşir
res = analyzeRecording(wav);                        % inceleme tablosunu yazar
playSegment(res.reviewFile, 7)                      % 7 numaralı segmenti dinle
extractSegments(res.reviewFile)                     % onayladıklarınızı keser
```

Elinizde yalnızca WAV dosyası varsa 1. adımı atlayın ve
`analyzeRecording('D:\kayitlar\ucus.wav')` ile başlayın.

## Tabloyu kontrol etme

`analyzeRecording` şu tabloyu yazar: `output/<kayit>/<kayit>_review.xlsx`.
Tablodaki her satır bir zaman aralığıdır.

| sütun | ne yazılır |
|---|---|
| `approve` | `1` (ya da `E`) yazarsanız kesilir. `0` (ya da `H`) yazarsanız kesilmez. Boş bırakırsanız karar verilmemiş sayılır. |
| `label_override` | Etiket yanlışsa doğrusunu yazın, örneğin `pilot_speech`. |
| `start_override_s`, `end_override_s` | Sınırı düzeltmek isterseniz yeni zamanı yazın. Saniye (`125.4`) ya da `00:02:05.400` biçimi olur. |
| `notes` | İsteğe bağlı not. Manifest dosyasına taşınır. |

- `source_file` ve `source_offset_hms` sütunları segmentin hangi videoda ve
  kaçıncı saniyede olduğunu gösterir.
- Önce `uncertain` etiketli ve `confidence` değeri düşük satırları dinleyin.
- Kesimden önce tabloyu kaydedin ve Excel'i kapatın.

## Etiketler

| etiket | anlamı |
|---|---|
| `pilot_speech` | pilot / interkom konuşması |
| `pilot_mic_noise` | pilot susuyor, mikrofon açık: kabin ve motor gürültüsü |
| `radio_rx` | gelen telsiz yayını |
| `silence` | kanal kapalı |
| `uncertain` | otomatik karar verilemedi, dinleyip karar verin |

## Çıktılar

```
output/<kayit>/
  <kayit>_review.xlsx          kontrol tablosu
  <kayit>_manifest.csv         kesilen dosyaların listesi
  segments/pilot_speech/...    kesilen WAV'lar, etikete göre klasörlenir
  segments/pilot_mic_noise/...
```

Kesilen dosyalar orijinal kayıtla aynı örnekleme hızında ve kanal sayısındadır,
24-bit PCM olarak yazılır.

## Ayarlar

Bütün eşikler `config/defaultConfig.m` dosyasında, açıklamalarıyla birlikte
durur. Değiştirmek için:

```matlab
cfg = defaultConfig();
cfg.frames.speech_snr_dB = 8;         % daha az hassas konuşma tespiti
res = analyzeRecording(wav, 'Config', cfg);
```

## Testler

```matlab
setupProject
results = runtests('tests')
```

Testler sentetik bir kayıtla çalışır, gerçek veri gerekmez.

Projenin ayrıntılı dokümantasyonu `CLAUDE.md` ve `.claude/skills/` altında.
