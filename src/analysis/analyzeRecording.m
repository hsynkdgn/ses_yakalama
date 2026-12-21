function res = analyzeRecording(wavFile, varargin)
%ANALYZERECORDING WAV kaydını segmentlere ayırır ve inceleme tablosu yazar.
%
%   res = analyzeRecording('data/wav/GH010123_full.wav')
%   res = analyzeRecording(wav, 'Config', cfg, 'Overwrite', true)
%
%   Çıktı: output/<kayit>/<kayit>_review.xlsx
%     Her satır bir segment: etiket (pilot_speech, pilot_mic_noise,
%     radio_rx, silence, uncertain), zaman aralığı, güven skoru ve
%     özellikler. Siz 'approve' sütununu doldurursunuz, sonra
%     extractSegments(res.reviewFile) onaylananları keser.
%
%   Seçenekler:
%     'Config'      cfg struct (varsayılan defaultConfig())
%     'OutputDir'   tablonun yazılacağı klasör (varsayılan output/<kayit>)
%     'WriteReview' true | false (varsayılan true)
%     'Overwrite'   true | false (varsayılan false). false iken tablo zaten
%                   varsa üzerine yazılmaz (onaylarınız kaybolmasın diye);
%                   yeni tablo zaman damgalı adla yazılır.
%
%   res alanları:
%     audioFile, recording, segments (struct dizisi), reviewFile, cfg,
%     features (çerçeve özellikleri), floor_dB, state

defaults = struct('Config', [], 'OutputDir', '', 'WriteReview', true, 'Overwrite', false);
opts = parseOptions(defaults, varargin{:});
cfg = opts.Config;
if isempty(cfg)
    cfg = defaultConfig();
end
if ~exist(wavFile, 'file')
    error('analyzeRecording:notFound', 'Dosya bulunamadı: %s', wavFile);
end
[~, rec] = fileparts(wavFile);

fprintf('Analiz: %s\n', wavFile);
tic;
[x, fsA] = loadAnalysisSignal(wavFile, cfg);
fprintf('  %.1f dk okundu (%.1f s)\n', numel(x) / fsA / 60, toc);
[segs, F, floor_dB, state] = detectSegments(x, fsA, cfg);
clear x

% Kaynak (GoPro bölümü) eşlemesi
map = readSourceMap(wavFile);
for k = 1:numel(segs)
    segs(k).id = k;
    segs(k).recording = rec;
    segs(k).audio_file = wavFile;
    [segs(k).source_file, segs(k).source_offset_s] = mapToSource(segs(k).start_s, map);
end
fprintf('  %d segment bulundu (%.1f s)\n', numel(segs), toc);

res.audioFile = wavFile;
res.recording = rec;
res.segments = segs;
res.cfg = cfg;
res.features = F;
res.floor_dB = floor_dB;
res.state = state;
res.reviewFile = '';

printSummary(segs);

if opts.WriteReview
    outDir = opts.OutputDir;
    if isempty(outDir)
        outDir = cfg.review.outputDir;
    end
    if isempty(outDir)
        outDir = fullfile(projectRoot(), 'output', rec);
    end
    if ~exist(outDir, 'dir')
        mkdir(outDir);
    end
    reviewFile = fullfile(outDir, [rec '_review.' cfg.review.format]);
    if exist(reviewFile, 'file') && ~opts.Overwrite
        stamp = datestr(now, 'yyyymmdd_HHMMSS');
        reviewFile = fullfile(outDir, sprintf('%s_review_%s.%s', rec, stamp, cfg.review.format));
        fprintf(['  Uyarı: önceki inceleme tablosu korunuyor. Yeni tablo:\n  %s\n' ...
                 '  (Üzerine yazmak için ''Overwrite'', true)\n'], reviewFile);
    end
    writeReviewTable(segs, reviewFile, cfg);
    res.reviewFile = reviewFile;
    fprintf('\nİnceleme tablosu: %s\n', reviewFile);
    fprintf(['Sonraki adım: tabloda ''approve'' sütununa 1 (ya da E) yazın, kaydedin,\n' ...
             'dinlemek için playSegment(''%s'', id), kesmek için extractSegments(''%s'').\n'], ...
             reviewFile, reviewFile);
end
end

function printSummary(segs)
if isempty(segs)
    fprintf('  Segment yok.\n');
    return
end
labels = {segs.label};
u = unique(labels);
fprintf('\n  %-16s %6s %10s\n', 'etiket', 'adet', 'süre (dk)');
for k = 1:numel(u)
    m = strcmp(labels, u{k});
    fprintf('  %-16s %6d %10.2f\n', u{k}, sum(m), sum([segs(m).duration_s]) / 60);
end
end
