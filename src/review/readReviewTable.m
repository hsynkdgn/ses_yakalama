function T = readReviewTable(reviewFile)
%READREVIEWTABLE Düzenlenmiş inceleme tablosunu okur ve son değerleri hesaplar.
%
%   T = readReviewTable('output/kayit/kayit_review.xlsx')
%
%   Eklenen sütunlar:
%     approved     1 / 0 / NaN (parseApprove)
%     final_label  label_override doluysa o, değilse label
%     final_start_s, final_end_s  override doluysa o, değilse start_s/end_s
%   Override sütunlarına saniye (12.5, 12,5) ya da hh:mm:ss.sss yazılabilir.

if ~exist(reviewFile, 'file')
    error('readReviewTable:notFound', 'Tablo bulunamadı: %s', reviewFile);
end
[~, ~, ext] = fileparts(reviewFile);
if strcmpi(ext, '.xlsx') || strcmpi(ext, '.xls')
    T = readtable(reviewFile, 'Sheet', 'segments', 'TextType', 'char');
else
    T = readCsv(reviewFile);
end

need = {'id', 'label', 'start_s', 'end_s', 'audio_file', 'approve'};
missing = setdiff(need, T.Properties.VariableNames);
if ~isempty(missing)
    error('readReviewTable:columns', 'Tabloda eksik sütun: %s', strjoin(missing, ', '));
end

n = height(T);
T.approved = parseApprove(T.approve);
T.label = toCellstr(T.label, n);
T.audio_file = toCellstr(T.audio_file, n);
if ismember('label_override', T.Properties.VariableNames)
    ov = toCellstr(T.label_override, n);
else
    ov = repmat({''}, n, 1);
end
T.final_label = T.label;
for k = 1:n
    s = strtrim(ov{k});
    if ~isempty(s)
        T.final_label{k} = s;
    end
end
T.final_start_s = overrideTimes(T, 'start_override_s', T.start_s);
T.final_end_s = overrideTimes(T, 'end_override_s', T.end_s);
bad = T.final_end_s <= T.final_start_s;
if any(bad)
    warning('readReviewTable:times', 'Bitişi başlangıçtan önce olan satırlar: id %s', ...
        mat2str(T.id(bad)'));
end
end

function out = overrideTimes(T, name, base)
out = base;
if ~ismember(name, T.Properties.VariableNames)
    return
end
v = T.(name);
if isnumeric(v)
    m = ~isnan(v);
    out(m) = v(m);
    return
end
v = toCellstr(v, height(T));
for k = 1:numel(v)
    s = hms2sec(v{k});
    if ~isnan(s)
        out(k) = s;
    end
end
end

function c = toCellstr(v, n)
if iscell(v)
    c = v;
    for k = 1:numel(c)
        if ~ischar(c{k})
            if isempty(c{k}) || (isnumeric(c{k}) && isnan(c{k}))
                c{k} = '';
            else
                c{k} = num2str(c{k});
            end
        end
    end
elseif isnumeric(v)
    c = repmat({''}, n, 1);   % tamamen boş sütun sayı (NaN) olarak okunur
elseif isstring(v) || iscategorical(v)
    c = cellstr(v);
    c(ismissing(v)) = {''};
else
    c = cellstr(v);
end
c = reshape(c, n, 1);
end

function T = readCsv(file)
% Türkçe Excel CSV'yi ';' ve ondalık virgülle kaydeder.
fid = fopen(file, 'r');
header = fgetl(fid);
fclose(fid);
if numel(strfind(header, ';')) > numel(strfind(header, ','))
    opts = detectImportOptions(file, 'Delimiter', ';', 'DecimalSeparator', ',');
else
    opts = detectImportOptions(file, 'Delimiter', ',');
end
textCols = intersect({'label', 'best_guess', 'start_hms', 'end_hms', 'label_override', ...
    'notes', 'source_file', 'source_offset_hms', 'recording', 'audio_file', 'approve', ...
    'start_override_s', 'end_override_s'}, opts.VariableNames);
opts = setvartype(opts, textCols, 'char');
T = readtable(file, opts);
end
