function [x, fs, truth] = makeSyntheticRecording(varargin)
%MAKESYNTHETICRECORDING Bilinen etiketli sentetik kokpit kaydı üretir (test için).
%
%   [x, fs, truth] = makeSyntheticRecording()
%   [x, fs, truth] = makeSyntheticRecording('Fs', 48000, 'Channels', 2, 'Seed', 1)
%
%   İçerik (hot mic interkom benzetimi):
%     - kabin gürültüsü: pembe-benzeri geniş bant gürültü + motor harmonikleri
%     - pilot_speech: sentetik ünlüler (formant) + 4-7 kHz sürtünmeli sesler
%     - radio_rx: aynı tür konuşma, 300-3000 Hz ile sınırlı + telsiz hışırtısı
%     - silence: interkom kapalı (çok düşük seviye)
%   truth: struct dizisi (start_s, end_s, label)
%
%   Gerçek kaydın yerini tutmaz; yalnızca hattın uçtan uca çalıştığını ve
%   kuralların temel ayrımı yapabildiğini doğrular.

defaults = struct('Fs', 48000, 'Channels', 2, 'Seed', 1);
opts = parseOptions(defaults, varargin{:});
fs = opts.Fs;
if exist('rng', 'file') || exist('rng', 'builtin')
    rng(opts.Seed);
else
    rand('state', opts.Seed); %#ok<RAND>
    randn('state', opts.Seed); %#ok<RAND>
end

plan = {
    0.0,  3.0, 'silence'
    3.0,  8.0, 'pilot_mic_noise'
    8.0, 12.0, 'pilot_speech'
   12.0, 16.0, 'pilot_mic_noise'
   16.0, 20.0, 'radio_rx'
   20.0, 25.0, 'pilot_mic_noise'
   25.0, 28.0, 'pilot_speech'
   28.0, 33.0, 'pilot_mic_noise'
   33.0, 36.0, 'radio_rx'
   36.0, 40.0, 'pilot_mic_noise'
};
total_s = plan{end, 2};
n = round(total_s * fs);
t = (0:n - 1)' / fs;

% Kabin gürültüsü (hot mic: interkom açık olduğu sürece hep var)
cabin = shapeNoise(randn(n, 1), fs, @(f) 1 ./ max(f, 50) .^ 0.5);
for h = 1:6
    cabin = cabin + 0.3 / h * rms(cabin) * sin(2 * pi * 95 * h * t + rand * 2 * pi);
end
cabin = setRms(cabin, -38);

x = cabin;
truth = struct('start_s', cell(size(plan, 1), 1), 'end_s', [], 'label', []);
for k = 1:size(plan, 1)
    i0 = round(plan{k, 1} * fs) + 1;
    i1 = round(plan{k, 2} * fs);
    m = i1 - i0 + 1;
    switch plan{k, 3}
        case 'silence'
            x(i0:i1) = 1e-5 * randn(m, 1);
        case 'pilot_speech'
            s = synthSpeech(m, fs);
            x(i0:i1) = x(i0:i1) + setRms(s, -20);
        case 'radio_rx'
            s = synthSpeech(m, fs);
            s = shapeNoise(s, fs, @(f) double(f >= 300 & f <= 3000));
            hiss = shapeNoise(randn(m, 1), fs, @(f) double(f >= 300 & f <= 3000));
            x(i0:i1) = x(i0:i1) + setRms(s, -22) + setRms(hiss, -42);
    end
    truth(k).start_s = plan{k, 1};
    truth(k).end_s = plan{k, 2};
    truth(k).label = plan{k, 3};
end

x = max(-1, min(1, x));
if opts.Channels > 1
    x = repmat(x, 1, opts.Channels);
end
end

function s = synthSpeech(n, fs)
% Formant süzgeçli ses telleri darbesi + yüksek frekanslı sürtünmeli patlamalar.
t = (0:n - 1)' / fs;
f0 = 120 + 25 * sin(2 * pi * 0.7 * t);
ph = cumsum(f0 / fs);
voiced = [0; diff(floor(ph))] > 0;
voiced = double(voiced);
formants = [700 90; 1150 110; 2600 160; 3300 200];
for k = 1:size(formants, 1)
    r = exp(-pi * formants(k, 2) / fs);
    th = 2 * pi * formants(k, 1) / fs;
    voiced = filter(1 - r, [1, -2 * r * cos(th), r ^ 2], voiced);
end
voiced = voiced / (rms(voiced) + eps);
fric = shapeNoise(randn(n, 1), fs, @(f) double(f >= 3500 & f <= 7500));
fric = fric / (rms(fric) + eps);

envV = zeros(n, 1);
envF = zeros(n, 1);
pos = 1;
while pos < n
    vd = round((0.12 + 0.13 * rand) * fs);
    idx = pos:min(n, pos + vd - 1);
    envV(idx) = hannWin(numel(idx));
    pos = pos + vd;
    if rand < 0.6 && pos < n
        fd = round((0.06 + 0.06 * rand) * fs);
        idx = pos:min(n, pos + fd - 1);
        envF(idx) = hannWin(numel(idx));
        pos = pos + fd;
    end
    pos = pos + round((0.03 + 0.05 * rand) * fs);
end
s = voiced .* envV + 0.8 * fric .* envF;
end

function y = shapeNoise(x, fs, gainFn)
% FFT alanında genlik şekillendirme (toolbox gerektirmez).
n = numel(x);
X = fft(x);
f = (0:n - 1)' * fs / n;
f = min(f, fs - f);
y = real(ifft(X .* gainFn(f)));
end

function y = setRms(y, target_dB)
y = y / (rms(y) + eps) * 10 ^ (target_dB / 20);
end

function r = rms(v)
r = sqrt(mean(v .^ 2));
end

function w = hannWin(m)
if m <= 1
    w = ones(m, 1);
    return
end
w = 0.5 - 0.5 * cos(2 * pi * (0:m - 1)' / (m - 1));
end
