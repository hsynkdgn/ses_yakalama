function files = findGoProChapters(videoFile)
%FINDGOPROCHAPTERS Aynı GoPro kaydına ait bölüm dosyalarını sırayla bulur.
%
%   files = findGoProChapters('D:\ucus\GH010123.MP4')
%   % {'D:\ucus\GH010123.MP4'; 'D:\ucus\GH020123.MP4'; ...}
%
%   GoPro uzun kayıtları ~4 GB'lık bölümlere ayırır (genelde 11-12 dk).
%   Adlandırma:
%     HERO6 ve sonrası : GHccnnnn.MP4 (H.264), GXccnnnn.MP4 (HEVC)
%                        cc = bölüm no (01, 02, ...), nnnn = kayıt no
%     HERO5 ve öncesi  : GOPRnnnn.MP4 ilk bölüm, GPccnnnn.MP4 sonrakiler
%   Hangi bölüm verilirse verilsin, tüm bölümler döner.
%   Ad GoPro kalıbına uymuyorsa yalnızca dosyanın kendisi döner.

[folder, base, ext] = fileparts(videoFile);
if isempty(folder)
    folder = pwd;
end
files = {fullfile(folder, [base ext])};

tok = regexp(base, '^(G[HX])(\d{2})(\d{4})$', 'tokens', 'once', 'ignorecase');
if ~isempty(tok)
    prefix = tok{1};
    recNo = tok{3};
    list = dir(fullfile(folder, [prefix '*' recNo ext]));
    names = {list.name};
    chapters = [];
    keep = {};
    for k = 1:numel(names)
        [~, b] = fileparts(names{k});
        t = regexp(b, ['^' prefix '(\d{2})' recNo '$'], 'tokens', 'once', 'ignorecase');
        if ~isempty(t)
            chapters(end + 1) = str2double(t{1}); %#ok<AGROW>
            keep{end + 1} = names{k}; %#ok<AGROW>
        end
    end
    [~, order] = sort(chapters);
    files = cellfun(@(n) fullfile(folder, n), keep(order), 'UniformOutput', false)';
    return
end

% Eski adlandırma: GOPRnnnn + GPccnnnn
tokOld = regexp(base, '^(GOPR|GP\d{2})(\d{4})$', 'tokens', 'once', 'ignorecase');
if ~isempty(tokOld)
    recNo = tokOld{2};
    files = {};
    first = fullfile(folder, ['GOPR' recNo ext]);
    if exist(first, 'file')
        files{end + 1, 1} = first;
    end
    list = dir(fullfile(folder, ['GP*' recNo ext]));
    names = {list.name};
    chapters = [];
    keep = {};
    for k = 1:numel(names)
        [~, b] = fileparts(names{k});
        t = regexp(b, ['^GP(\d{2})' recNo '$'], 'tokens', 'once', 'ignorecase');
        if ~isempty(t)
            chapters(end + 1) = str2double(t{1}); %#ok<AGROW>
            keep{end + 1} = names{k}; %#ok<AGROW>
        end
    end
    [~, order] = sort(chapters);
    for k = order
        files{end + 1, 1} = fullfile(folder, keep{k}); %#ok<AGROW>
    end
end
end
