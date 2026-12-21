function ok = smokeTestCore()
%SMOKETESTCORE Çekirdek hattın duman testi (MATLAB ve GNU Octave'da çalışır).
%
%   smokeTestCore
%
%   table/xlsx kullanmayan her şeyi test eder: sentetik kayıt -> WAV ->
%   bloklu okuma -> tespit -> etiket doğruluğu -> kesim -> GoPro bölüm
%   bulma -> kaynak haritası -> zaman dönüşümleri -> approve çözümleme.
%   Octave: octave --no-gui --eval "addpath('tests'); smokeTestCore"
%   Tablo içeren uçtan uca testler için MATLAB'da: runtests('tests')

here = fileparts(mfilename('fullpath'));
addpath(fileparts(here));
setupProject();
cfg = defaultConfig();
tmp = tempname();
mkdir(tmp);
cleaner = onCleanup(@() rmdirSafe(tmp));
nFail = 0;

%% 1) Sentetik kayıt, WAV'a yaz, bloklu oku
[x, fs, truth] = makeSyntheticRecording();
wav = fullfile(tmp, 'synth.wav');
audiowrite(wav, x, fs, 'BitsPerSample', 24);
cfgBlk = cfg;
cfgBlk.analysis.blockLength_s = 7;   % blok birleştirmeyi zorla
[xa, fsA] = loadAnalysisSignal(wav, cfgBlk);
expectLen = ceil(size(x, 1) * fsA / fs);
nFail = nFail + check(abs(numel(xa) - expectLen) <= 1, ...
    sprintf('bloklu okuma uzunluğu %d (beklenen %d)', numel(xa), expectLen));

%% 2) Tespit ve etiket doğruluğu
[segs, F] = detectSegments(xa, fsA, cfg);
fprintf('\n%-4s %-16s %-16s %9s %9s %6s %8s\n', 'id', 'label', 'best_guess', 'start', 'end', 'conf', 'hf_lift');
for k = 1:numel(segs)
    fprintf('%-4d %-16s %-16s %9.2f %9.2f %6.2f %8.1f\n', k, segs(k).label, segs(k).best_guess, ...
        segs(k).start_s, segs(k).end_s, segs(k).confidence, segs(k).hf_lift_dB);
end
fprintf('\n');
frameLab = labelPerFrame(segs, F);
for k = 1:numel(truth)
    t0 = truth(k).start_s + 0.3;
    t1 = truth(k).end_s - 0.3;
    m = F.t >= t0 & F.t <= t1;
    cover = mean(strcmp(frameLab(m), truth(k).label));
    nFail = nFail + check(cover >= 0.8, sprintf('%5.1f-%5.1f s %-16s kapsama %%%3.0f', ...
        truth(k).start_s, truth(k).end_s, truth(k).label, 100 * cover));
end

%% 3) Kesim: süre ve örnekleme hızı korunuyor mu
seg = segs(find(strcmp({segs.label}, 'pilot_speech'), 1));
outWav = fullfile(tmp, 'cut', 'seg.wav');
n = extractSegmentAudio(wav, seg.start_s, seg.end_s, outWav, 24, 0.01);
ai = audioinfo(outWav);
nFail = nFail + check(ai.SampleRate == fs && ai.NumChannels == size(x, 2), 'kesim fs/kanal korundu');
nFail = nFail + check(abs(n / fs - (seg.end_s - seg.start_s)) < 2 / fs, 'kesim süresi doğru');

%% 4) GoPro bölüm bulma
gp = fullfile(tmp, 'gopro');
mkdir(gp);
names = {'GH030123.MP4', 'GH010123.MP4', 'GH020123.MP4', 'GH010124.MP4', 'GL010123.LRV'};
for k = 1:numel(names)
    fid = fopen(fullfile(gp, names{k}), 'w');
    fclose(fid);
end
ch = findGoProChapters(fullfile(gp, 'GH020123.MP4'));
[~, b1] = fileparts(ch{1});
[~, b3] = fileparts(ch{end});
nFail = nFail + check(numel(ch) == 3 && strcmp(b1, 'GH010123') && strcmp(b3, 'GH030123'), ...
    'GoPro bölümleri sıralı bulundu');
old = fullfile(tmp, 'old');
mkdir(old);
for nm = {'GOPR0042.MP4', 'GP010042.MP4', 'GP020042.MP4'}
    fid = fopen(fullfile(old, nm{1}), 'w');
    fclose(fid);
end
ch = findGoProChapters(fullfile(old, 'GP010042.MP4'));
[~, b1] = fileparts(ch{1});
nFail = nFail + check(numel(ch) == 3 && strcmp(b1, 'GOPR0042'), 'eski GoPro adlandırması');
ch = findGoProChapters(fullfile(tmp, 'baska_isim.mp4'));
nFail = nFail + check(numel(ch) == 1, 'GoPro olmayan ad tek dosya döner');

%% 5) Kaynak haritası
mapWav = fullfile(tmp, 'GH010123_full.wav');
writeSourceMap(mapWav, {'C:\a\GH010123.MP4', 'C:\a\GH020123.MP4'}, [700.5 650]);
map = readSourceMap(mapWav);
[f, off] = mapToSource(750.5, map);
nFail = nFail + check(strcmp(f, 'C:\a\GH020123.MP4') && abs(off - 50) < 1e-6, 'kaynak eşlemesi');

%% 6) Zaman dönüşümleri ve approve
nFail = nFail + check(strcmp(sec2hms(3725.25), '01:02:05.250'), 'sec2hms');
nFail = nFail + check(strcmp(sec2hms(59.9999), '00:00:59.999'), 'sec2hms yuvarlama');
nFail = nFail + check(abs(hms2sec('01:02:05.25') - 3725.25) < 1e-9, 'hms2sec');
nFail = nFail + check(abs(hms2sec('12,5') - 12.5) < 1e-9, 'hms2sec ondalık virgül');
a = parseApprove({'E'; 'h'; ''; 'evet'; 'x'; '0'; 'Hayır'});
nFail = nFail + check(isequaln(a, [1; 0; NaN; 1; 1; 0; 0]), 'parseApprove');

ok = nFail == 0;
if ok
    fprintf('\nDUMAN TESTİ BAŞARILI\n');
else
    error('smokeTestCore:fail', '%d kontrol başarısız', nFail);
end
end

function lab = labelPerFrame(segs, F)
lab = repmat({''}, F.nFrames, 1);
for k = 1:numel(segs)
    lab(segs(k).startFrame:segs(k).endFrame) = {segs(k).label};
end
end

function bad = check(cond, msg)
if cond
    fprintf('  OK    %s\n', msg);
    bad = 0;
else
    fprintf('  HATA  %s\n', msg);
    bad = 1;
end
end

function rmdirSafe(d)
if exist(d, 'dir')
    rmdir(d, 's');
end
end
