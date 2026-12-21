function [file, offset_s] = mapToSource(t_s, map)
%MAPTOSOURCE WAV zamanını kaynak dosya ve o dosyadaki zamana çevirir.
%
%   [file, offset] = mapToSource(800, readSourceMap(wav))
%   % file = '...GH020123.MP4', offset = 87.7  (ikinci bölümün 87.7. saniyesi)

k = find(map.start_s <= t_s, 1, 'last');
if isempty(k)
    k = 1;
end
file = map.file{k};
offset_s = t_s - map.start_s(k);
end
