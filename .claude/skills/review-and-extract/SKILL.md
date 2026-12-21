---
name: review-and-extract
description: Kullanıcıya video->WAV->analiz->kontrol->kesim akışını anlatırken, inceleme tablosunun (review.xlsx) sütunlarını değiştirirken, kullanıcının paylaştığı tabloyu yorumlarken ya da çıkış dosyaları/manifest ile ilgili bir sorun olduğunda kullan.
---

# İnceleme ve kesim akışı

## Kullanıcı adımları

```matlab
setupProject
wav = convertVideoToWav('data/raw/GH010123.MP4');   % WAV ise aynen döner
res = analyzeRecording(wav);
playSegment(res.reviewFile, 7)                      % 'Padding', 1 ile daha geniş
% Excel: approve / label_override / start_override_s / end_override_s / notes
extractSegments(res.reviewFile)
```

- `convertVideoToWav`: önce `audioread` (Windows Media Foundation MP4/AAC okur),
  hata olursa ffmpeg. Aynı kaydın GoPro bölümleri birleştirilir, çıktı
  `data/wav/<ilk_bölüm>_full.wav` + `<ad>_sources.csv`. WAV varsa yeniden üretmez
  (`'Overwrite', true`).
- `analyzeRecording`: `output/<kayit>/<kayit>_review.xlsx`. Dosya zaten varsa
  kullanıcının onayları kaybolmasın diye `<kayit>_review_<zaman>.xlsx` yazar.
- `extractSegments` modları: varsayılan yalnızca `approve = 1`; `'Ids', [..]`
  belirli satırlar; `'Mode','auto'` = onaylılar + onayı boş olup etiketi
  `cfg.extract.labels` içinde olanlar (approve = 0 hariç).

## Tablo sözleşmesi (`segments` sayfası)

Sıra `src/review/reviewColumnNames.m`'de. Değiştirirken
`writeReviewTable`, `readReviewTable`, `extractSegments`, `tests/testPipeline.m`,
bu dosya ve CLAUDE.md birlikte güncellenir.

| sütun | kim | anlamı |
|---|---|---|
| `id` | sistem | segment no (1..N, zamana göre sıralı) |
| `label` | sistem | otomatik etiket |
| `best_guess` | sistem | en olası etiket (label=uncertain iken anlamlı) |
| `confidence` | sistem | 0-1 |
| `start_hms`, `end_hms` | sistem | WAV içindeki zaman, hh:mm:ss.sss |
| `duration_s` | sistem | süre |
| `approve` | **kullanıcı** | 1/E/evet/x/onay = kes, 0/H/hayır/- = kesme, boş = karar yok |
| `label_override` | **kullanıcı** | doğru etiket (serbest metin; klasör adı olur) |
| `start_override_s`, `end_override_s` | **kullanıcı** | düzeltilmiş sınır: saniye (12.5 / 12,5) ya da hh:mm:ss.sss |
| `notes` | **kullanıcı** | not, manifest'e taşınır |
| `start_s`, `end_s` | sistem | WAV içindeki zaman (s) |
| `source_file`, `source_offset_s`, `source_offset_hms` | sistem | GoPro bölümü ve o videodaki zaman |
| `level_dBFS`, `snr_dB`, `hf_ratio_dB`, `hf_lift_dB`, `rolloff_hz` | sistem | tanımlar segment-classification skill'inde |
| `recording`, `audio_file` | sistem | kayıt adı ve kesimin yapılacağı WAV |

Diğer sayfalar: `aciklama` (sütun/etiket açıklaması), `ozet` (etiket başına adet/süre).
CSV seçeneği (`cfg.review.format = 'csv'`) var ama Türkçe Excel `;` ve ondalık virgül
kullandığı için xlsx önerilir; `readReviewTable` ikisini de okur.

## Çıkışlar

```
output/<kayit>/
  <kayit>_review.xlsx
  <kayit>_manifest.csv                       kesilen her dosya: id, label, auto_label,
                                             start_s, end_s, duration_s, padding_s, file,
                                             audio_file, source_file, source_offset_s, notes
  segments/<etiket>/<kayit>_<id4>_<etiket>_<hhmmss>.wav
```

- Kesim orijinal WAV'dan, orijinal fs/kanal, `cfg.extract.bitsPerSample` (24) bit.
- Kenar payı etikete göre `cfg.extract.padding_s`: konuşma +0.2 s genişler,
  `pilot_mic_noise` -0.2 s daralır (konuşma ucu girmesin). Uçlarda 10 ms fade.
- Aynı id tekrar kesilirse manifest satırı güncellenir; var olan WAV
  `'Overwrite', true` olmadan yeniden yazılmaz.

## Kullanıcı tablo paylaştığında

- Önce `ozet` ve `uncertain` / düşük güvenli satırları özetle.
- `label_override` dolu satırlar düzeltmedir: hangi yönde hata olduğunu say
  (segment-classification skill'indeki tabloya göre eşik öner).
- Videoda kontrol için `source_file` + `source_offset_hms` ver.

## Sık sorunlar

| belirti | neden / çözüm |
|---|---|
| `audioread` MP4 açamıyor | Windows dışında ya da codec eksik: ffmpeg kur, `cfg.io.ffmpeg` = tam yol, `'Method','ffmpeg'` |
| `Kesilecek segment yok` | Excel kaydedilmemiş / açık; `approve` sütununa 1 yazılmamış |
| `Ses dosyası bulunamadı` | WAV taşındı: `extractSegments(file, 'AudioFile', yeniYol)` |
| analiz yavaş / bellek | `cfg.analysis.blockLength_s` küçült; 16 kHz analiz zaten düşük bellek |
| tablo yeni adla yazıldı | eski tablo korunuyor; `'Overwrite', true` ile üzerine yazılır |
