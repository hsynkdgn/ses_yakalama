function mapFile = writeSourceMap(wavFile, sourceFiles, durations_s)
%WRITESOURCEMAP Birleştirilmiş WAV'ın hangi kaynak dosyalardan geldiğini yazar.
%
%   writeSourceMap('data/wav/GH010123_full.wav', {'GH010123.MP4','GH020123.MP4'}, [712.3 705.1])
%
%   '<wav adı>_sources.csv' dosyası yazılır. Sütunlar:
%   source_file, start_s, duration_s  (start_s = WAV içindeki başlangıç)
%   analyzeRecording bu dosyayı okuyup her segmentin videodaki yerini verir.

[folder, base] = fileparts(wavFile);
mapFile = fullfile(folder, [base '_sources.csv']);
fid = fopen(mapFile, 'w');
if fid < 0
    error('writeSourceMap:open', 'Yazılamadı: %s', mapFile);
end
cleaner = onCleanup(@() fclose(fid));
fprintf(fid, 'source_file,start_s,duration_s\n');
t0 = 0;
for k = 1:numel(sourceFiles)
    fprintf(fid, '"%s",%.6f,%.6f\n', sourceFiles{k}, t0, durations_s(k));
    t0 = t0 + durations_s(k);
end
end
