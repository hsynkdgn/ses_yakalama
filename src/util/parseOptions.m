function opts = parseOptions(defaults, varargin)
%PARSEOPTIONS İsim-değer çiftlerini varsayılanların üstüne yazar.
%
%   opts = parseOptions(struct('Config', [], 'Overwrite', false), varargin{:})
%
%   İsimler büyük/küçük harf duyarsızdır. Bilinmeyen isim hata verir.
%   MATLAB ve Octave'da aynı çalışır.

opts = defaults;
if mod(numel(varargin), 2) ~= 0
    error('parseOptions:pairs', 'Seçenekler isim-değer çifti olmalı.');
end
names = fieldnames(defaults);
for k = 1:2:numel(varargin)
    key = varargin{k};
    if ~ischar(key)
        key = char(key);
    end
    hit = find(strcmpi(names, key), 1);
    if isempty(hit)
        error('parseOptions:unknown', 'Bilinmeyen seçenek: %s. Geçerli: %s', ...
            key, strjoin(names', ', '));
    end
    opts.(names{hit}) = varargin{k + 1};
end
end
