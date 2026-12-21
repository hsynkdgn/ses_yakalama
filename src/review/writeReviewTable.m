function T = writeReviewTable(segs, outFile, cfg)
%WRITEREVIEWTABLE Segmentleri kontrol edilecek tablo olarak yazar (.xlsx / .csv).
%
%   T = writeReviewTable(res.segments, 'output/kayit/kayit_review.xlsx', cfg)
%
%   .xlsx dosyasında üç sayfa olur:
%     segments  : her satır bir segment; sizin dolduracağınız sütunlar
%                 approve, label_override, start_override_s, end_override_s, notes
%     aciklama  : sütunların ve etiketlerin açıklaması
%     ozet      : etiket başına adet ve toplam süre
%   .csv yalnızca segments içeriğini yazar. Türkçe Excel CSV'de ondalık
%   virgül kullandığı için .xlsx önerilir.
%
%   Sütun sözleşmesi review-and-extract skill dosyasında ve CLAUDE.md'de.

if nargin < 3 || isempty(cfg)
    cfg = defaultConfig();
end
T = segmentsToTable(segs);

[folder, ~, ext] = fileparts(outFile);
if ~isempty(folder) && ~exist(folder, 'dir')
    mkdir(folder);
end
if exist(outFile, 'file')
    delete(outFile);
end
if strcmpi(ext, '.xlsx')
    writetable(T, outFile, 'Sheet', 'segments');
    writetable(describeColumns(), outFile, 'Sheet', 'aciklama');
    writetable(summarize(T), outFile, 'Sheet', 'ozet');
else
    writetable(T, outFile);
end
end

function T = segmentsToTable(segs)
n = numel(segs);
r3 = @(v) round(v * 1000) / 1000;
r1 = @(v) round(v * 10) / 10;
col = @(f) reshape(getf(segs, f), n, 1);

if n == 0
    names = reviewColumnNames();
    T = cell2table(cell(0, numel(names)), 'VariableNames', names);
    return
end
start_s = r3(col('start_s'));
end_s = r3(col('end_s'));
offs = r3(col('source_offset_s'));
T = table( ...
    col('id'), ...
    reshape({segs.label}, n, 1), ...
    reshape({segs.best_guess}, n, 1), ...
    round(col('confidence') * 100) / 100, ...
    reshape(sec2hmsCell(start_s), n, 1), ...
    reshape(sec2hmsCell(end_s), n, 1), ...
    r3(col('duration_s')), ...
    nan(n, 1), ...
    repmat({''}, n, 1), ...
    nan(n, 1), ...
    nan(n, 1), ...
    repmat({''}, n, 1), ...
    start_s, end_s, ...
    reshape({segs.source_file}, n, 1), ...
    offs, ...
    reshape(sec2hmsCell(offs), n, 1), ...
    r1(col('level_dBFS')), r1(col('snr_dB')), r1(col('hf_ratio_dB')), ...
    r1(col('hf_lift_dB')), round(col('rolloff_hz')), ...
    reshape({segs.recording}, n, 1), ...
    reshape({segs.audio_file}, n, 1), ...
    'VariableNames', reviewColumnNames());
end

function v = getf(segs, f)
v = [segs.(f)];
end

function c = sec2hmsCell(s)
c = sec2hms(s);
if ~iscell(c)
    c = {c};
end
end

function D = describeColumns()
rows = {
 'id',                'Segment numarası. playSegment/extractSegments bununla çağrılır.'
 'label',             'Otomatik etiket (aşağıdaki etiket listesine bakın).'
 'best_guess',        'En olası etiket. label=uncertain ise ipucu verir.'
 'confidence',        'Güven skoru 0-1. Düşükse mutlaka dinleyin.'
 'start_hms',         'Başlangıç (WAV içinde) hh:mm:ss.sss'
 'end_hms',           'Bitiş (WAV içinde)'
 'duration_s',        'Süre (s)'
 'approve',           'SİZ DOLDURUN: 1 / E / evet / x = kes, 0 / H = kesme, boş = karar yok.'
 'label_override',    'SİZ DOLDURUN (isteğe bağlı): doğru etiket. Boşsa label kullanılır.'
 'start_override_s',  'SİZ DOLDURUN (isteğe bağlı): düzeltilmiş başlangıç, saniye ya da hh:mm:ss.sss'
 'end_override_s',    'SİZ DOLDURUN (isteğe bağlı): düzeltilmiş bitiş'
 'notes',             'SİZ DOLDURUN (isteğe bağlı): not'
 'start_s',           'Başlangıç (s, WAV içinde)'
 'end_s',             'Bitiş (s, WAV içinde)'
 'source_file',       'Segmentin geldiği kaynak (GoPro bölümü)'
 'source_offset_s',   'Kaynak dosyadaki başlangıç (s): videoda bu saniyeye gidin'
 'source_offset_hms', 'Kaynak dosyadaki başlangıç hh:mm:ss.sss'
 'level_dBFS',        'Medyan seviye (dBFS)'
 'snr_dB',            'Gürültü tabanına göre medyan seviye farkı'
 'hf_ratio_dB',       '4-7 kHz / 300-3000 Hz enerji oranı (medyan)'
 'hf_lift_dB',        '4-7 kHz bandının çevredeki gürültüye göre yükselmesi. Pilotta yüksek, telsizde ~0.'
 'rolloff_hz',        'Spektral rolloff (medyan)'
 'recording',         'Kayıt adı'
 'audio_file',        'Kesimin yapılacağı WAV dosyası'
 ''                   ''
 'ETİKETLER',         ''
 'pilot_speech',      'Pilot / interkom konuşması (geniş bant)'
 'pilot_mic_noise',   'Pilot susuyor, mikrofon açık: kabin/motor gürültüsü'
 'radio_rx',          'Gelen telsiz yayını (kule, diğer istasyonlar): bant sınırlı'
 'silence',           'Kanal kapalı / çok düşük seviye'
 'uncertain',         'Kural karar veremedi: dinleyip label_override yazın'
};
D = cell2table(rows, 'VariableNames', {'alan', 'aciklama'});
end

function S = summarize(T)
if height(T) == 0
    S = cell2table(cell(0, 3), 'VariableNames', {'label', 'count', 'total_min'});
    return
end
u = unique(T.label);
cnt = zeros(numel(u), 1);
tot = zeros(numel(u), 1);
for k = 1:numel(u)
    m = strcmp(T.label, u{k});
    cnt(k) = sum(m);
    tot(k) = round(sum(T.duration_s(m)) / 60 * 100) / 100;
end
S = table(u, cnt, tot, 'VariableNames', {'label', 'count', 'total_min'});
end
