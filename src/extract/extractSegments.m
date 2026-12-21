function M = extractSegments(reviewFile, varargin)
%EXTRACTSEGMENTS Onaylanan segmentleri orijinal kayıttan WAV olarak keser.
%
%   extractSegments('output/kayit/kayit_review.xlsx')           % approve = 1 olanlar
%   extractSegments(file, 'Ids', [3 5 7])                        % yalnızca bu id'ler
%   extractSegments(file, 'Mode', 'auto')                        % aşağıya bakın
%   M = extractSegments(...)                                     % manifest tablosu
%
%   Çıktılar (varsayılan tablonun klasörüne):
%     segments/<etiket>/<kayit>_<id>_<etiket>_<hhmmss>.wav
%     <kayit>_manifest.csv   kesilen her dosyanın etiketi ve zamanları.
%                            Aynı id tekrar kesilirse satırı güncellenir.
%                            Bu dosyalar ileride etiketli veri seti olur.
%
%   Etiket olarak label_override doluysa o, değilse label kullanılır;
%   zamanlar için de start_override_s / end_override_s aynı şekilde.
%   Kenar payı etikete göre cfg.extract.padding_s'ten gelir (gürültü
%   segmentleri konuşma kenarı içermesin diye daraltılır).
%
%   Seçenekler:
%     'Config'     cfg struct (varsayılan defaultConfig())
%     'Mode'       'approved' (varsayılan): yalnızca approve = 1
%                  'auto'    : approve = 1 olanlar + approve boş olup
%                              etiketi 'Labels' içinde olanlar (approve = 0 hariç)
%     'Labels'     auto modda etiketler (varsayılan cfg.extract.labels)
%     'Ids'        bu id'leri approve'a bakmadan kes
%     'OutputDir'  çıktı klasörü (varsayılan tablonun klasörü)
%     'AudioFile'  tablodaki audio_file yerine bu WAV'ı kullan (dosya taşındıysa)
%     'Overwrite'  true | false (varsayılan false: var olan WAV atlanır)

defaults = struct('Config', [], 'Mode', 'approved', 'Labels', [], 'Ids', [], ...
                  'OutputDir', '', 'AudioFile', '', 'Overwrite', false);
opts = parseOptions(defaults, varargin{:});
cfg = opts.Config;
if isempty(cfg)
    cfg = defaultConfig();
end
labels = opts.Labels;
if isempty(labels)
    labels = cfg.extract.labels;
end
outDir = opts.OutputDir;
if isempty(outDir)
    outDir = fileparts(reviewFile);
end

T = readReviewTable(reviewFile);
if ~isempty(opts.Ids)
    sel = ismember(T.id, opts.Ids);
else
    switch lower(opts.Mode)
        case 'approved'
            sel = T.approved == 1;
        case 'auto'
            sel = T.approved == 1 | (isnan(T.approved) & ismember(T.final_label, labels));
        otherwise
            error('extractSegments:mode', 'Bilinmeyen mod: %s', opts.Mode);
    end
end
rows = find(sel);
if isempty(rows)
    fprintf(['Kesilecek segment yok. Tabloda approve sütununa 1 yazıp kaydettiğinizden ' ...
             'emin olun:\n  %s\n'], reviewFile);
    M = table();
    return
end

if ismember('recording', T.Properties.VariableNames)
    recs = toText(T.recording);
else
    recs = {};
end
fprintf('%d segment kesilecek -> %s\n', numel(rows), fullfile(outDir, 'segments'));

n = numel(rows);
out = struct('id', cell(n, 1), 'label', [], 'auto_label', [], 'start_s', [], ...
    'end_s', [], 'duration_s', [], 'padding_s', [], 'file', [], 'audio_file', [], ...
    'source_file', [], 'source_offset_s', [], 'notes', []);
keep = false(n, 1);
for j = 1:n
    k = rows(j);
    audioFile = T.audio_file{k};
    if ~isempty(opts.AudioFile)
        audioFile = opts.AudioFile;
    end
    if ~exist(audioFile, 'file')
        error('extractSegments:audio', ...
            'Ses dosyası bulunamadı: %s\n''AudioFile'' seçeneğiyle doğru yolu verin.', audioFile);
    end
    lab = T.final_label{k};
    safeLab = regexprep(lab, '[^\w\-]', '_');
    pad = labelPadding(cfg, safeLab);
    t0 = max(0, T.final_start_s(k) - pad);
    t1 = T.final_end_s(k) + pad;
    if t1 - t0 < 0.05
        warning('extractSegments:short', 'id %d kenar payından sonra çok kısa, atlandı.', T.id(k));
        continue
    end
    if ~isempty(recs)
        rec = recs{k};
    else
        [~, rec] = fileparts(audioFile);
    end
    name = sprintf('%s_%04d_%s_%s.wav', rec, T.id(k), safeLab, sec2hms(T.final_start_s(k), 'compact'));
    outFile = fullfile(outDir, 'segments', safeLab, name);
    if exist(outFile, 'file') && ~opts.Overwrite
        fprintf('  atlandı (var): %s\n', name);
    else
        extractSegmentAudio(audioFile, t0, t1, outFile, cfg.extract.bitsPerSample, cfg.extract.fade_s);
        fprintf('  %s  (%.2f s)\n', name, t1 - t0);
    end
    keep(j) = true;
    out(j).id = T.id(k);
    out(j).label = lab;
    out(j).auto_label = T.label{k};
    out(j).start_s = t0;
    out(j).end_s = t1;
    out(j).duration_s = t1 - t0;
    out(j).padding_s = pad;
    out(j).file = outFile;
    out(j).audio_file = audioFile;
    out(j).source_file = cellValue(T, 'source_file', k, '');
    out(j).source_offset_s = cellValue(T, 'source_offset_s', k, NaN);
    out(j).notes = cellValue(T, 'notes', k, '');
end
out = out(keep);
if isempty(out)
    M = table();
    return
end
M = struct2table(out, 'AsArray', true);

[~, reviewBase] = fileparts(reviewFile);
recName = regexprep(reviewBase, '_review(_\d{8}_\d{6})?$', '');
manifestFile = fullfile(outDir, [recName '_manifest.csv']);
if exist(manifestFile, 'file')
    try
        io = detectImportOptions(manifestFile, 'Delimiter', ',');
        textCols = intersect({'label', 'auto_label', 'file', 'audio_file', 'source_file', 'notes'}, ...
                             io.VariableNames);
        io = setvartype(io, textCols, 'char');
        old = readtable(manifestFile, io);
        old = old(~ismember(old.id, M.id), :);
        M = [old; M];
    catch err
        warning('extractSegments:manifest', ...
            'Eski manifest birleştirilemedi (%s); yalnızca bu çalıştırmanın satırları yazılıyor.', ...
            err.message);
    end
end
M = sortrows(M, 'id');
writetable(M, manifestFile);
fprintf('Manifest: %s (%d satır)\n', manifestFile, height(M));
end

function pad = labelPadding(cfg, label)
p = cfg.extract.padding_s;
if isfield(p, label)
    pad = p.(label);
elseif isfield(p, 'default')
    pad = p.default;
else
    pad = 0;
end
end

function v = cellValue(T, name, k, def)
v = def;
if ~ismember(name, T.Properties.VariableNames)
    return
end
c = T.(name);
if iscell(c)
    v = c{k};
    if ~ischar(v)
        v = def;
    end
elseif isnumeric(c)
    if ischar(def)
        v = def;
    else
        v = c(k);
    end
end
end

function c = toText(v)
if iscell(v)
    c = v;
else
    c = cellstr(string(v));
end
end
