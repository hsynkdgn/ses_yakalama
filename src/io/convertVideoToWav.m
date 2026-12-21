function [wavFile, info] = convertVideoToWav(inputFile, varargin)
%CONVERTVIDEOTOWAV GoPro videosunun sesini WAV dosyasına çevirir.
%
%   wav = convertVideoToWav('data/raw/GH010123.MP4')
%   wav = convertVideoToWav(file, 'OutputDir', 'D:\wav', 'Method', 'ffmpeg')
%   [wav, info] = convertVideoToWav(...)
%
%   - Aynı kaydın GoPro bölümleri (GH01xxxx, GH02xxxx, ...) varsayılan
%     olarak sırayla tek WAV'a birleştirilir. Yanına '<ad>_sources.csv'
%     yazılır; inceleme tablosundaki source_file/source_offset_s buradan gelir.
%   - Ses orijinal örnekleme hızı ve kanal sayısıyla, işlem yapılmadan yazılır.
%   - Girdi zaten .wav ise dokunulmaz, yolu aynen döner.
%
%   Seçenekler:
%     'Config'        cfg struct (varsayılan defaultConfig())
%     'OutputDir'     çıktı klasörü (varsayılan cfg.io.wavDir veya data/wav)
%     'Method'        'auto' | 'audioread' | 'ffmpeg' (varsayılan cfg.io.convertMethod)
%                     auto: önce audioread (Windows'ta MP4'ü doğrudan okur),
%                     hata olursa ffmpeg (PATH'te ya da cfg.io.ffmpeg).
%     'MergeChapters' true | false (varsayılan cfg.io.mergeGoProChapters)
%     'Overwrite'     true | false (varsayılan false: WAV varsa yeniden üretmez)
%
%   info alanları: sources, durations_s, fs, channels, method

defaults = struct('Config', [], 'OutputDir', '', 'Method', '', ...
                  'MergeChapters', [], 'Overwrite', false);
opts = parseOptions(defaults, varargin{:});
cfg = opts.Config;
if isempty(cfg)
    cfg = defaultConfig();
end
if isempty(opts.Method)
    opts.Method = cfg.io.convertMethod;
end
if isempty(opts.MergeChapters)
    opts.MergeChapters = cfg.io.mergeGoProChapters;
end
outDir = opts.OutputDir;
if isempty(outDir)
    outDir = cfg.io.wavDir;
end
if isempty(outDir)
    outDir = fullfile(projectRoot(), 'data', 'wav');
end

if ~exist(inputFile, 'file')
    error('convertVideoToWav:notFound', 'Dosya bulunamadı: %s', inputFile);
end
[~, base, ext] = fileparts(inputFile);
info = struct('sources', {{inputFile}}, 'durations_s', NaN, 'fs', NaN, ...
              'channels', NaN, 'method', 'none');
if strcmpi(ext, '.wav')
    wavFile = inputFile;
    fprintf('Girdi zaten WAV: %s\n', wavFile);
    return
end

if opts.MergeChapters
    sources = findGoProChapters(inputFile);
else
    sources = {inputFile};
end
[~, firstBase] = fileparts(sources{1});
if numel(sources) > 1
    outName = [firstBase '_full.wav'];
else
    outName = [base '.wav'];
end
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
wavFile = fullfile(outDir, outName);
info.sources = sources;

if exist(wavFile, 'file') && ~opts.Overwrite
    fprintf('WAV zaten var, yeniden üretilmedi (Overwrite=true ile zorla): %s\n', wavFile);
    return
end

fprintf('%d kaynak dosya -> %s\n', numel(sources), wavFile);
for k = 1:numel(sources)
    fprintf('  %d) %s\n', k, sources{k});
end

method = lower(opts.Method);
switch method
    case 'audioread'
        info = convertWithAudioread(sources, wavFile, cfg, info);
    case 'ffmpeg'
        info = convertWithFfmpeg(sources, wavFile, cfg, info);
    case 'auto'
        try
            info = convertWithAudioread(sources, wavFile, cfg, info);
        catch err
            fprintf('audioread başarısız (%s). ffmpeg deneniyor...\n', err.message);
            info = convertWithFfmpeg(sources, wavFile, cfg, info);
        end
    otherwise
        error('convertVideoToWav:method', 'Bilinmeyen yöntem: %s', opts.Method);
end

writeSourceMap(wavFile, sources, info.durations_s);
fprintf('Tamam: %s  (%.1f dk, %d Hz, %d kanal, %s)\n', wavFile, ...
    sum(info.durations_s) / 60, info.fs, info.channels, info.method);
end

function info = convertWithAudioread(sources, wavFile, cfg, info)
parts = cell(numel(sources), 1);
durs = zeros(numel(sources), 1);
fs = [];
nCh = [];
for k = 1:numel(sources)
    [y, fsk] = audioread(sources{k});
    if isempty(fs)
        fs = fsk;
        nCh = size(y, 2);
    elseif fsk ~= fs || size(y, 2) ~= nCh
        error('convertVideoToWav:mismatch', ...
            'Bölümlerin örnekleme hızı/kanal sayısı farklı: %s', sources{k});
    end
    parts{k} = single(y);
    durs(k) = size(y, 1) / fsk;
end
x = vertcat(parts{:});
x = max(-1, min(1, x));
audiowrite(wavFile, x, fs, 'BitsPerSample', cfg.io.bitsPerSample);
info.durations_s = durs;
info.fs = fs;
info.channels = nCh;
info.method = 'audioread';
end

function info = convertWithFfmpeg(sources, wavFile, cfg, info)
ff = cfg.io.ffmpeg;
[st, ~] = system(sprintf('"%s" -version', ff));
if st ~= 0
    error('convertVideoToWav:ffmpeg', ...
        ['ffmpeg bulunamadı (%s). https://ffmpeg.org adresinden indirip PATH''e ' ...
         'ekleyin ya da cfg.io.ffmpeg alanına tam yolunu yazın.'], ff);
end
switch cfg.io.bitsPerSample
    case 16
        codec = 'pcm_s16le';
    case 32
        codec = 'pcm_s32le';
    otherwise
        codec = 'pcm_s24le';
end
if numel(sources) == 1
    inArgs = sprintf('-i "%s"', sources{1});
else
    listFile = [tempname() '.txt'];
    fid = fopen(listFile, 'w');
    for k = 1:numel(sources)
        fprintf(fid, 'file ''%s''\n', strrep(sources{k}, '\', '/'));
    end
    fclose(fid);
    inArgs = sprintf('-f concat -safe 0 -i "%s"', listFile);
end
cmd = sprintf('"%s" -y -hide_banner -loglevel error %s -vn -map 0:a:0 -c:a %s "%s"', ...
    ff, inArgs, codec, wavFile);
[st, out] = system(cmd);
if st ~= 0
    error('convertVideoToWav:ffmpegFail', 'ffmpeg hatası:\n%s', out);
end
ai = audioinfo(wavFile);
info.fs = ai.SampleRate;
info.channels = ai.NumChannels;
info.method = 'ffmpeg';
durs = nan(numel(sources), 1);
for k = 1:numel(sources)
    durs(k) = probeDuration(sources{k}, ff);
end
if any(isnan(durs))
    % Bölüm süreleri okunamadıysa tek kaynak gibi davran.
    warning('convertVideoToWav:durations', ...
        'Bölüm süreleri okunamadı; source_offset_s birleştirilmiş dosyaya göre verilecek.');
    durs = ai.Duration;
    info.sources = {wavFile};
end
info.durations_s = durs;
end

function d = probeDuration(file, ff)
d = NaN;
try
    ai = audioinfo(file);
    d = ai.Duration;
    return
catch
end
probe = regexprep(ff, 'ffmpeg(\.exe)?$', 'ffprobe$1');
cmd = sprintf(['"%s" -v error -select_streams a:0 -show_entries stream=duration ' ...
               '-of default=nw=1:nk=1 "%s"'], probe, file);
[st, out] = system(cmd);
if st == 0
    d = str2double(strtrim(out));
end
end
