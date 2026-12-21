function nWritten = extractSegmentAudio(audioFile, t0, t1, outFile, bits, fade_s)
%EXTRACTSEGMENTAUDIO Orijinal dosyadan [t0, t1] aralığını kesip WAV yazar.
%
%   n = extractSegmentAudio('kayit.wav', 12.5, 18.2, 'out.wav', 24, 0.01)
%
%   - Örnekleme hızı ve kanal sayısı korunur; yeniden örnekleme yapılmaz.
%   - Uçlara fade_s uzunluğunda yarım-kosinüs giriş/çıkış uygulanır
%     (kesim tıkını önler). 0 verilirse uygulanmaz.
%   - Aralık dosya sınırına kırpılır. Yazılan örnek sayısı döner.

if nargin < 5 || isempty(bits)
    bits = 24;
end
if nargin < 6 || isempty(fade_s)
    fade_s = 0;
end
info = audioinfo(audioFile);
fs = info.SampleRate;
s0 = max(1, floor(t0 * fs) + 1);
s1 = min(info.TotalSamples, floor(t1 * fs));
if s1 < s0
    error('extractSegmentAudio:range', 'Geçersiz aralık: %.3f - %.3f s', t0, t1);
end
y = audioread(audioFile, [s0 s1]);
n = size(y, 1);
nf = min(floor(n / 2), round(fade_s * fs));
if nf > 0
    r = 0.5 - 0.5 * cos(pi * (0:nf - 1)' / nf);
    y(1:nf, :) = y(1:nf, :) .* r;
    y(end - nf + 1:end, :) = y(end - nf + 1:end, :) .* flipud(r);
end
folder = fileparts(outFile);
if ~isempty(folder) && ~exist(folder, 'dir')
    mkdir(folder);
end
audiowrite(outFile, y, fs, 'BitsPerSample', bits);
nWritten = n;
end
