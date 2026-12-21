# ses_yakalama

Uçuş kayıtlarından (GoPro videosu ya da uzun WAV) pilot konuşmalarını ve
pilotun sustuğu ama mikrofonun açık olduğu kısımları (kabin gürültüsü)
tespit edip, kullanıcı onayından sonra ayrı WAV dosyaları olarak çıkaran
MATLAB altyapısı. Gelen telsiz yayınları (kule vb.) ayrı etiketlenir,
varsayılan olarak çıkarılmaz.

## Kayıt düzeni (kullanıcıdan)

- GoPro, interkoma kabloyla bağlı. Pilot sesi ve gelen telsiz **aynı kanalda karışık**.
- Interkom **hot mic** (hep açık, arka planda hep kabin gürültüsü var); telsize gönderme **PTT**.
- Videolar ~11-12 dk (GoPro bölümleri: `GH01xxxx.MP4`, `GH02xxxx.MP4` ...), WAV'lar saatlerce olabilir.
- Kullanıcı: Windows, MATLAB R2022b+, tüm toolbox'lar kurulu.
- Elde etiketli veri yok: v1 kural tabanlı. Onaylanan tablolar/manifestler zamanla etiketli veri olur.

## Akış

```matlab
setupProject
wav = convertVideoToWav('data/raw/GH010123.MP4');  % bölümler birleşir, <ad>_sources.csv yazılır
res = analyzeRecording(wav);                       % output/<kayit>/<kayit>_review.xlsx
playSegment(res.reviewFile, 7)                     % dinle
% kullanıcı Excel'de approve / label_override / *_override_s / notes doldurur
extractSegments(res.reviewFile)                    % output/<kayit>/segments/<etiket>/*.wav + manifest
```

Kullanıcı kesimden önce her zaman tabloyu kontrol eder. Onaysız otomatik
kesim yalnızca `'Mode','auto'` ile yapılır.

## Klasörler

| yol | içerik |
|---|---|
| `config/defaultConfig.m` | **tüm** eşik ve parametreler (tek kaynak, Türkçe açıklamalı) |
| `src/io/` | video->WAV (`convertVideoToWav`), GoPro bölüm bulma, kaynak haritası, bloklu analiz okuması |
| `src/analysis/` | çerçeve özellikleri -> gürültü tabanı -> çerçeve durumu -> segment -> etiket (`detectSegments`, `analyzeRecording`) |
| `src/review/` | inceleme tablosu yaz/oku, approve çözümleme, `playSegment` |
| `src/extract/` | onaylı segmentleri orijinal dosyadan kesme, manifest |
| `src/util/` | `parseOptions`, `sec2hms`/`hms2sec`, `localPercentile`, `projectRoot` |
| `tests/` | sentetik kayıt üreteci, `smokeTestCore` (Octave+MATLAB), `testPipeline` (matlab.unittest) |
| `data/raw`, `data/wav`, `output/` | kullanıcı verisi: **git'e girmez** |

## Etiketler

| kod | anlamı |
|---|---|
| `pilot_speech` | pilot / interkom konuşması (geniş bant, 4-7 kHz'de yükselme var) |
| `pilot_mic_noise` | konuşma yok, mikrofon açık: kabin/motor gürültüsü |
| `radio_rx` | gelen telsiz yayını: ~300-3000 Hz bant sınırlı, 4-7 kHz yükselmiyor |
| `silence` | kanal kapalı / çok düşük seviye |
| `uncertain` | güven < `cfg.segments.uncertainConfidence`; `best_guess` sütunu ipucu verir |

Yöntemin ayrıntısı ve eşik ayarı: `.claude/skills/segment-classification/SKILL.md`.

## İnceleme tablosu sözleşmesi

Sütun adları ve sırası `src/review/reviewColumnNames.m` içinde tanımlı. Kullanıcının
düzenlediği sütunlar: `approve`, `label_override`, `start_override_s`,
`end_override_s`, `notes`. Bir sütunu değiştirirsen `writeReviewTable`,
`readReviewTable`, `extractSegments`, testler ve
`.claude/skills/review-and-extract/SKILL.md` birlikte güncellenir.
Ayrıntılar o skill dosyasında.

## Kurallar

- Dokümanlar, yorumlar ve kullanıcıya giden mesajlar **Türkçe**; fonksiyon,
  değişken, sütun ve etiket adları **İngilizce**.
- Sabit sayı koda gömülmez: yeni eşik `defaultConfig.m`'e açıklamasıyla eklenir.
- Kesim **her zaman orijinal dosyadan**, orijinal örnekleme hızı/kanal ile yapılır
  (varsayılan 24-bit PCM). 16 kHz mono kopya yalnızca tespit içindir.
- Uzun dosyalar bloklarla okunur; bütün dosyayı orijinal hızda belleğe alan kod yazma.
- Kullanıcının düzenlediği inceleme tablosunun üzerine sormadan yazma
  (`analyzeRecording` varsayılan olarak yeni zaman damgalı dosya açar).
- `src/analysis`, `src/io` (convertVideoToWav hariç), `src/util` ve
  `extractSegmentAudio` **Octave uyumlu** kalır: `table`, `string`, `"..."`,
  toolbox'a özel fonksiyon yok. `table`/xlsx yalnızca `src/review` ve
  `extractSegments` içinde.
- Ses/video dosyası ya da kullanıcı çıktısı commit edilmez.
- Kod kuralları: `.claude/skills/matlab-conventions/SKILL.md`.

## Test

Bu bulut ortamında MATLAB yok. Çekirdek GNU Octave ile test edilir:

```bash
apt-get install -y octave octave-signal ffmpeg     # oturumda kurulu değilse
octave --no-gui --quiet --eval "addpath('tests'); smokeTestCore"
```

Tablo/xlsx içeren testler yalnızca MATLAB'da (kullanıcı çalıştırır):

```matlab
setupProject; results = runtests('tests')
```

Kod değişikliğinden sonra `smokeTestCore` geçmeden iş bitmiş sayılmaz.
MATLAB'a özel dosyaları Octave ayrıştırıcısıyla en azından sözdizimi
kontrolünden geçir: `octave --eval "__parse_file__('dosya.m')"`.

## Yol haritası

1. İlk gerçek kayıtla eşik ayarı (kullanıcı tabloyu ve düzeltmelerini paylaşır).
2. Onaylı manifestlerden otomatik eşik kalibrasyonu ve doğruluk raporu.
3. Yeterli etiketli veri birikince öğrenen sınıflandırıcı (SVM / küçük CNN).
4. Squelch başlangıç/bitiş tespiti (telsiz için ek ipucu).
5. Pilot + telsiz örtüşmesinin ayrıştırılması.
