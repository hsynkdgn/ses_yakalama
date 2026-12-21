function map = readSourceMap(wavFile)
%READSOURCEMAP WAV'ın kaynak dosya haritasını okur.
%
%   map = readSourceMap('data/wav/GH010123_full.wav')
%
%   map.file     : hücre dizisi, kaynak dosyalar
%   map.start_s  : her kaynağın WAV içindeki başlangıcı
%   map.duration_s
%
%   '<wav adı>_sources.csv' yoksa WAV'ın kendisi tek kaynak kabul edilir.
%   Bkz. writeSourceMap, mapToSource

[folder, base] = fileparts(wavFile);
mapFile = fullfile(folder, [base '_sources.csv']);
map.file = {wavFile};
map.start_s = 0;
map.duration_s = Inf;
if ~exist(mapFile, 'file')
    return
end
fid = fopen(mapFile, 'r');
cleaner = onCleanup(@() fclose(fid));
fgetl(fid); % başlık
files = {};
starts = [];
durs = [];
while true
    line = fgetl(fid);
    if ~ischar(line)
        break
    end
    if isempty(strtrim(line))
        continue
    end
    tok = regexp(line, '^"(.*)",([^,]+),([^,]+)$', 'tokens', 'once');
    if isempty(tok)
        continue
    end
    files{end + 1, 1} = tok{1}; %#ok<AGROW>
    starts(end + 1, 1) = str2double(tok{2}); %#ok<AGROW>
    durs(end + 1, 1) = str2double(tok{3}); %#ok<AGROW>
end
if ~isempty(files)
    map.file = files;
    map.start_s = starts;
    map.duration_s = durs;
end
end
